module NotionCli.Alias.Db (
    withAliasDb,
    setAlias,
    getAlias,
    listAliases,
    removeAlias,
) where

import Database.SQLite.Simple
import NotionCli.Alias.Types
import NotionCli.Prelude
import System.Directory (XdgDirectory (..), createDirectoryIfMissing, getXdgDirectory)
import System.Environment (lookupEnv)
import System.FilePath ((</>))

{- | Get the path to the aliases database file.

Checks @NOTION_CLI_DATA@ environment variable first, then falls back
to the XDG data directory (@~\/.local\/share\/notion-cli\/@).
-}
getDbPath :: IO FilePath
getDbPath = do
    mEnvPath <- lookupEnv "NOTION_CLI_DATA"
    dataDir <- case mEnvPath of
        Just envPath -> pure envPath
        Nothing -> getXdgDirectory XdgData "notion-cli"
    createDirectoryIfMissing True dataDir
    pure $ dataDir </> "aliases.db"

-- | Open the alias database, initialize the schema, and run the callback.
withAliasDb :: (Connection -> IO a) -> IO a
withAliasDb action = do
    dbPath <- getDbPath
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
