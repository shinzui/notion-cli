module NotionCli.Group.Db (
    withGroupDb,
    dbFilePath,
    createGroup,
    CreateResult (..),
    deleteGroup,
    renameGroup,
    RenameGroupResult (..),
    listGroups,
    getGroup,
    addMember,
    AddMemberResult (..),
    removeMember,
    removeMemberByAlias,
    listMembers,
    countMembers,
    cacheResourceName,
    lookupResourceName,
    forgetResourceName,
) where

import Data.Maybe (mapMaybe)
import Data.Text qualified as Text
import Database.SQLite.Simple
import NotionCli.Group.Types
import NotionCli.Prelude
import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))

dbFilePath :: FilePath -> FilePath
dbFilePath dir = dir </> "groups.db"

withGroupDb :: FilePath -> (Connection -> IO a) -> IO a
withGroupDb dir action = do
    let dbPath = dbFilePath dir
    createDirectoryIfMissing True dir
    withConnection dbPath $ \conn -> do
        execute_ conn "PRAGMA journal_mode=WAL"
        execute_ conn "PRAGMA foreign_keys = ON"
        existingVersion <- queryUserVersion conn
        case existingVersion of
            0 -> do
                tablesExist <- checkGroupMembersTable conn
                when tablesExist $ runMigrationV0toV1 conn
                setUserVersion conn 1
            1 -> pure ()
            n ->
                error
                    ( "groups.db is at schema version "
                        <> show n
                        <> "; this ntn binary understands up to 1"
                    )
        execute_
            conn
            "CREATE TABLE IF NOT EXISTS groups (\
            \name TEXT NOT NULL, \
            \workspace TEXT NOT NULL, \
            \description TEXT, \
            \created_at TEXT NOT NULL DEFAULT (datetime('now')), \
            \PRIMARY KEY (workspace, name))"
        execute_
            conn
            "CREATE TABLE IF NOT EXISTS group_members (\
            \workspace TEXT NOT NULL, \
            \group_name TEXT NOT NULL, \
            \position INTEGER NOT NULL, \
            \resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database', 'data-source')), \
            \member_kind TEXT NOT NULL CHECK(member_kind IN ('id', 'alias')), \
            \member_ref TEXT NOT NULL, \
            \added_at TEXT NOT NULL DEFAULT (datetime('now')), \
            \PRIMARY KEY (workspace, group_name, position), \
            \FOREIGN KEY (workspace, group_name) REFERENCES groups(workspace, name) ON DELETE CASCADE)"
        execute_
            conn
            "CREATE TABLE IF NOT EXISTS resource_names (\
            \workspace TEXT NOT NULL, \
            \resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database', 'data-source')), \
            \resource_id TEXT NOT NULL, \
            \name TEXT NOT NULL, \
            \cached_at TEXT NOT NULL DEFAULT (datetime('now')), \
            \PRIMARY KEY (workspace, resource_type, resource_id))"
        action conn

queryUserVersion :: Connection -> IO Int
queryUserVersion conn = do
    rows <- query_ conn "PRAGMA user_version" :: IO [Only Int]
    case rows of
        (Only v : _) -> pure v
        [] -> pure 0

setUserVersion :: Connection -> Int -> IO ()
setUserVersion conn v =
    -- PRAGMA does not support parameter binding.
    execute_ conn (Query (Text.pack ("PRAGMA user_version = " <> show v)))

checkGroupMembersTable :: Connection -> IO Bool
checkGroupMembersTable conn = do
    rows <-
        query_
            conn
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name='group_members'" ::
            IO [Only Int]
    pure (not (null rows))

runMigrationV0toV1 :: Connection -> IO ()
runMigrationV0toV1 conn = withTransaction conn $ do
    execute_
        conn
        "CREATE TABLE group_members_new (\
        \workspace TEXT NOT NULL, \
        \group_name TEXT NOT NULL, \
        \position INTEGER NOT NULL, \
        \resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database', 'data-source')), \
        \member_kind TEXT NOT NULL CHECK(member_kind IN ('id', 'alias')), \
        \member_ref TEXT NOT NULL, \
        \added_at TEXT NOT NULL DEFAULT (datetime('now')), \
        \PRIMARY KEY (workspace, group_name, position), \
        \FOREIGN KEY (workspace, group_name) REFERENCES groups(workspace, name) ON DELETE CASCADE)"
    execute_
        conn
        "INSERT INTO group_members_new \
        \(workspace, group_name, position, resource_type, member_kind, member_ref, added_at) \
        \SELECT workspace, group_name, position, resource_type, member_kind, member_ref, added_at \
        \FROM group_members"
    execute_ conn "DROP TABLE group_members"
    execute_ conn "ALTER TABLE group_members_new RENAME TO group_members"
    execute_
        conn
        "CREATE TABLE resource_names_new (\
        \workspace TEXT NOT NULL, \
        \resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database', 'data-source')), \
        \resource_id TEXT NOT NULL, \
        \name TEXT NOT NULL, \
        \cached_at TEXT NOT NULL DEFAULT (datetime('now')), \
        \PRIMARY KEY (workspace, resource_type, resource_id))"
    execute_
        conn
        "INSERT INTO resource_names_new \
        \(workspace, resource_type, resource_id, name, cached_at) \
        \SELECT workspace, resource_type, resource_id, name, cached_at \
        \FROM resource_names"
    execute_ conn "DROP TABLE resource_names"
    execute_ conn "ALTER TABLE resource_names_new RENAME TO resource_names"

data CreateResult = CreateOk | CreateAlreadyExists
    deriving stock (Show, Eq)

createGroup :: Connection -> Text -> Text -> Maybe Text -> IO CreateResult
createGroup conn workspace name desc = do
    existing <- getGroup conn workspace name
    case existing of
        Just _ -> pure CreateAlreadyExists
        Nothing -> do
            execute
                conn
                "INSERT INTO groups (name, workspace, description) VALUES (?, ?, ?)"
                (name, workspace, desc)
            pure CreateOk

-- | Delete a group (cascades to its members). Returns 'True' if a row was deleted.
deleteGroup :: Connection -> Text -> Text -> IO Bool
deleteGroup conn workspace name = do
    execute conn "DELETE FROM groups WHERE workspace = ? AND name = ?" (workspace, name)
    n <- changes conn
    pure (n > 0)

data RenameGroupResult = RenameGroupOk | RenameGroupOldMissing | RenameGroupNewExists
    deriving stock (Show, Eq)

renameGroup :: Connection -> Text -> Text -> Text -> IO RenameGroupResult
renameGroup conn workspace oldName newName =
    withTransaction conn $ do
        mOld <- getGroup conn workspace oldName
        case mOld of
            Nothing -> pure RenameGroupOldMissing
            Just _ -> do
                mNew <- getGroup conn workspace newName
                case mNew of
                    Just _ -> pure RenameGroupNewExists
                    Nothing -> do
                        execute
                            conn
                            "UPDATE group_members SET group_name = ? WHERE workspace = ? AND group_name = ?"
                            (newName, workspace, oldName)
                        execute
                            conn
                            "UPDATE groups SET name = ? WHERE workspace = ? AND name = ?"
                            (newName, workspace, oldName)
                        pure RenameGroupOk

listGroups :: Connection -> Text -> IO [Group]
listGroups conn workspace = do
    rows <-
        query
            conn
            "SELECT name, workspace, description, created_at FROM groups WHERE workspace = ? ORDER BY name"
            (Only workspace)
    pure (map rowToGroup rows)

getGroup :: Connection -> Text -> Text -> IO (Maybe Group)
getGroup conn workspace name = do
    rows <-
        query
            conn
            "SELECT name, workspace, description, created_at FROM groups WHERE workspace = ? AND name = ?"
            (workspace, name)
    case rows of
        [] -> pure Nothing
        (r : _) -> pure (Just (rowToGroup r))

data AddMemberResult = AddOk !Int | AddGroupMissing | AddDuplicateMember
    deriving stock (Show, Eq)

addMember ::
    Connection ->
    Text ->
    Text ->
    GroupMemberResourceType ->
    MemberKind ->
    IO AddMemberResult
addMember conn workspace name resType kind =
    withTransaction conn $ do
        mGroup <- getGroup conn workspace name
        case mGroup of
            Nothing -> pure AddGroupMissing
            Just _ -> do
                let (kindText, refText) = case kind of
                        DirectId i -> ("id" :: Text, i)
                        AliasRef k -> ("alias" :: Text, k)
                dupRows <-
                    query
                        conn
                        "SELECT 1 FROM group_members \
                        \WHERE workspace = ? AND group_name = ? AND resource_type = ? \
                        \AND member_kind = ? AND member_ref = ?"
                        (workspace, name, memberResourceTypeToText resType, kindText, refText) ::
                        IO [Only Int]
                case dupRows of
                    (_ : _) -> pure AddDuplicateMember
                    [] -> do
                        [Only (mMax :: Maybe Int)] <-
                            query
                                conn
                                "SELECT MAX(position) FROM group_members WHERE workspace = ? AND group_name = ?"
                                (workspace, name)
                        let nextPos = maybe 1 (+ 1) mMax
                        execute
                            conn
                            "INSERT INTO group_members \
                            \(workspace, group_name, position, resource_type, member_kind, member_ref) \
                            \VALUES (?, ?, ?, ?, ?, ?)"
                            ( workspace
                            , name
                            , nextPos
                            , memberResourceTypeToText resType
                            , kindText
                            , refText
                            )
                        pure (AddOk nextPos)

{- | Remove a member at the given 1-based position. Returns 'True' if a row was deleted.
Does not renumber remaining rows.
-}
removeMember :: Connection -> Text -> Text -> Int -> IO Bool
removeMember conn workspace name pos = do
    execute
        conn
        "DELETE FROM group_members WHERE workspace = ? AND group_name = ? AND position = ?"
        (workspace, name, pos)
    n <- changes conn
    pure (n > 0)

-- | Remove the alias-reference member for the given alias key. Returns 'True' if a row was deleted.
removeMemberByAlias :: Connection -> Text -> Text -> Text -> IO Bool
removeMemberByAlias conn workspace name aliasKey = do
    execute
        conn
        "DELETE FROM group_members \
        \WHERE workspace = ? AND group_name = ? AND member_kind = 'alias' AND member_ref = ?"
        (workspace, name, aliasKey)
    n <- changes conn
    pure (n > 0)

listMembers :: Connection -> Text -> Text -> IO [GroupMember]
listMembers conn workspace name = do
    rows <-
        query
            conn
            "SELECT group_name, position, resource_type, member_kind, member_ref, added_at \
            \FROM group_members WHERE workspace = ? AND group_name = ? ORDER BY position"
            (workspace, name)
    pure (mapMaybe rowToMember rows)

countMembers :: Connection -> Text -> Text -> IO Int
countMembers conn workspace name = do
    [Only n] <-
        query
            conn
            "SELECT COUNT(*) FROM group_members WHERE workspace = ? AND group_name = ?"
            (workspace, name)
    pure n

cacheResourceName ::
    Connection -> Text -> GroupMemberResourceType -> Text -> Text -> IO ()
cacheResourceName conn workspace resType resId resName =
    execute
        conn
        "INSERT OR REPLACE INTO resource_names \
        \(workspace, resource_type, resource_id, name, cached_at) \
        \VALUES (?, ?, ?, ?, datetime('now'))"
        (workspace, memberResourceTypeToText resType, resId, resName)

lookupResourceName ::
    Connection -> Text -> GroupMemberResourceType -> Text -> IO (Maybe Text)
lookupResourceName conn workspace resType resId = do
    rows <-
        query
            conn
            "SELECT name FROM resource_names \
            \WHERE workspace = ? AND resource_type = ? AND resource_id = ?"
            (workspace, memberResourceTypeToText resType, resId)
    case rows of
        [] -> pure Nothing
        (Only n : _) -> pure (Just n)

forgetResourceName ::
    Connection -> Text -> GroupMemberResourceType -> Text -> IO ()
forgetResourceName conn workspace resType resId =
    execute
        conn
        "DELETE FROM resource_names \
        \WHERE workspace = ? AND resource_type = ? AND resource_id = ?"
        (workspace, memberResourceTypeToText resType, resId)

rowToGroup :: (Text, Text, Maybe Text, Text) -> Group
rowToGroup (n, ws, d, ca) =
    Group{name = n, workspace = ws, description = d, createdAt = ca}

rowToMember :: (Text, Int, Text, Text, Text, Text) -> Maybe GroupMember
rowToMember (gn, pos, rt, mk, mr, at) = do
    rType <- memberResourceTypeFromText rt
    mKind <- case mk of
        "id" -> Just (DirectId mr)
        "alias" -> Just (AliasRef mr)
        _ -> Nothing
    Just
        GroupMember
            { groupName = gn
            , position = pos
            , resourceType = rType
            , kind = mKind
            , addedAt = at
            }
