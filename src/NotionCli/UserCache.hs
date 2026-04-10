module NotionCli.UserCache (
    withUserCache,
    lookupUserName,
    populateCache,
    clearCache,
    cacheIsPopulated,
) where

import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Database.SQLite.Simple
import Notion.V1.Common (UUID (..))
import Notion.V1.Users (UserObject (..))
import NotionCli.Prelude
import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))

-- | Open the user-name cache database, initialize the schema, and run the callback.
withUserCache :: FilePath -> (Connection -> IO a) -> IO a
withUserCache dir action = do
    let dbPath = dir </> "users.db"
    createDirectoryIfMissing True dir
    withConnection dbPath $ \conn -> do
        execute_ conn "PRAGMA journal_mode=WAL"
        execute_
            conn
            "CREATE TABLE IF NOT EXISTS user_names (\
            \user_id TEXT NOT NULL, \
            \workspace TEXT NOT NULL, \
            \name TEXT NOT NULL, \
            \updated_at TEXT NOT NULL DEFAULT (datetime('now')), \
            \PRIMARY KEY (user_id, workspace))"
        action conn

-- | Look up a user's display name by workspace and user ID.
lookupUserName :: Connection -> Text -> Text -> IO (Maybe Text)
lookupUserName conn workspace userId = do
    rows <-
        query
            conn
            "SELECT name FROM user_names WHERE workspace = ? AND user_id = ?"
            (workspace, userId)
    case rows of
        [] -> pure Nothing
        (Only n : _) -> pure (Just n)

-- | Insert or replace all users for a workspace. Returns the number of users cached.
populateCache :: Connection -> Text -> Vector UserObject -> IO Int
populateCache conn workspace users = do
    withTransaction conn $ do
        execute conn "DELETE FROM user_names WHERE workspace = ?" (Only workspace)
        Vector.forM_ users $ \UserObject{id = UUID uid, name = mName} -> do
            let displayName = fromMaybe "(unnamed)" mName
            execute
                conn
                "INSERT INTO user_names (user_id, workspace, name) VALUES (?, ?, ?)"
                (uid, workspace, displayName)
    pure (Vector.length users)

-- | Delete all cached user names for a workspace.
clearCache :: Connection -> Text -> IO ()
clearCache conn workspace =
    execute conn "DELETE FROM user_names WHERE workspace = ?" (Only workspace)

-- | Check whether any user names are cached for a workspace.
cacheIsPopulated :: Connection -> Text -> IO Bool
cacheIsPopulated conn workspace = do
    [Only n] <- query conn "SELECT COUNT(*) FROM user_names WHERE workspace = ?" (Only workspace) :: IO [Only Int]
    pure (n > 0)
