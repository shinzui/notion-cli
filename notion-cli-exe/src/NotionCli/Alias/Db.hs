module NotionCli.Alias.Db (
    withAliasDb,
    dbFilePath,
    setAlias,
    getAlias,
    listAliases,
    removeAlias,
    countAliases,
    renameAlias,
    RenameResult (..),
) where

import Database.SQLite.Simple
import NotionCli.Alias.Types
import NotionCli.Prelude
import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))

-- | Compute the database file path from a data directory.
dbFilePath :: FilePath -> FilePath
dbFilePath dir = dir </> "aliases.db"

-- | Open the alias database, initialize the schema, and run the callback.
withAliasDb :: FilePath -> (Connection -> IO a) -> IO a
withAliasDb dir action = do
    let dbPath = dbFilePath dir
    createDirectoryIfMissing True dir
    withConnection dbPath $ \conn -> do
        execute_ conn "PRAGMA journal_mode=WAL"
        execute_
            conn
            "CREATE TABLE IF NOT EXISTS aliases (\
            \key TEXT NOT NULL, \
            \workspace TEXT NOT NULL, \
            \resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database', 'data-source')), \
            \resource_id TEXT NOT NULL, \
            \description TEXT, \
            \created_at TEXT NOT NULL DEFAULT (datetime('now')), \
            \PRIMARY KEY (key, workspace))"
        action conn

-- | Insert or update an alias.
setAlias :: Connection -> Text -> Text -> ResourceType -> Text -> Maybe Text -> IO ()
setAlias conn workspace key resType resId desc =
    execute
        conn
        "INSERT OR REPLACE INTO aliases (key, workspace, resource_type, resource_id, description) VALUES (?, ?, ?, ?, ?)"
        (key, workspace, resourceTypeToText resType, resId, desc)

-- | Look up an alias by workspace and key.
getAlias :: Connection -> Text -> Text -> IO (Maybe Alias)
getAlias conn workspace key = do
    rows <-
        query
            conn
            "SELECT key, workspace, resource_type, resource_id, description, created_at FROM aliases WHERE workspace = ? AND key = ?"
            (workspace, key)
    case rows of
        [] -> pure Nothing
        (r : _) -> pure $ Just (rowToAlias r)

-- | List all aliases for a workspace, ordered by key.
listAliases :: Connection -> Text -> IO [Alias]
listAliases conn workspace = do
    rows <-
        query
            conn
            "SELECT key, workspace, resource_type, resource_id, description, created_at FROM aliases WHERE workspace = ? ORDER BY key"
            (Only workspace)
    pure $ map rowToAlias rows

-- | Remove an alias. Returns 'True' if a row was deleted.
removeAlias :: Connection -> Text -> Text -> IO Bool
removeAlias conn workspace key = do
    execute conn "DELETE FROM aliases WHERE workspace = ? AND key = ?" (workspace, key)
    changes conn >>= \n -> pure (n > 0)

-- | Count aliases for a workspace.
countAliases :: Connection -> Text -> IO Int
countAliases conn workspace = do
    [Only n] <- query conn "SELECT COUNT(*) FROM aliases WHERE workspace = ?" (Only workspace)
    pure n

-- | Result of a rename operation.
data RenameResult = RenameOk | RenameOldNotFound | RenameNewExists
    deriving stock (Show, Eq)

-- | Rename an alias atomically within a transaction.
renameAlias :: Connection -> Text -> Text -> Text -> IO RenameResult
renameAlias conn workspace oldKey newKey =
    withTransaction conn $ do
        mOld <- getAlias conn workspace oldKey
        case mOld of
            Nothing -> pure RenameOldNotFound
            Just Alias{resourceType, resourceId, description} -> do
                mExisting <- getAlias conn workspace newKey
                case mExisting of
                    Just _ -> pure RenameNewExists
                    Nothing -> do
                        execute conn "DELETE FROM aliases WHERE workspace = ? AND key = ?" (workspace, oldKey)
                        setAlias conn workspace newKey resourceType resourceId description
                        pure RenameOk

rowToAlias :: (Text, Text, Text, Text, Maybe Text, Text) -> Alias
rowToAlias (k, ws, rt, rid, desc, ca) =
    Alias
        { key = k
        , workspace = ws
        , resourceType = fromMaybe PageResource (resourceTypeFromText rt)
        , resourceId = rid
        , description = desc
        , createdAt = ca
        }
