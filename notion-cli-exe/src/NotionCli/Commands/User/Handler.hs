module NotionCli.Commands.User.Handler (
    handleUserCommand,
) where

import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import NotionCli.Commands.User.Print (printUser, printUserJson, printUsers, printUsersJson)
import NotionCli.Commands.User.Types (UserCacheCommand (..), UserCommand (..), UserGetOpts (..), UserListOpts (..), UserMeOpts (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Pagination (fetchAll)
import NotionCli.UserCache (clearCache, populateCache, withUserCache)

handleUserCommand :: ResolvedConfig -> Methods -> UserCommand -> IO ()
handleUserCommand config methods = \case
    UserList UserListOpts{jsonOutput} -> do
        users <- fetchAll (\cursor -> listUsers methods (Just 100) cursor)
        if jsonOutput
            then printUsersJson users
            else printUsers users
    UserGet UserGetOpts{userId, jsonOutput} -> do
        user <- retrieveUser methods (UUID userId)
        if jsonOutput
            then printUserJson user
            else printUser user
    UserMe UserMeOpts{jsonOutput} -> do
        user <- retrieveMyUser methods
        if jsonOutput
            then printUserJson user
            else printUser user
    UserCache cacheCmd -> handleCacheCommand config methods cacheCmd

handleCacheCommand :: ResolvedConfig -> Methods -> UserCacheCommand -> IO ()
handleCacheCommand ResolvedConfig{dataDir, workspaceName = ws} methods = \case
    CacheRefresh jsonOutput -> do
        users <- fetchAll (\cursor -> listUsers methods (Just 100) cursor)
        count <- withUserCache dataDir $ \conn -> populateCache conn ws users
        if jsonOutput
            then
                LBS.putStrLn $
                    Aeson.Pretty.encodePretty $
                        Aeson.object
                            [ ("workspace", Aeson.toJSON ws)
                            , ("cached_count", Aeson.toJSON count)
                            ]
            else Text.putStrLn $ "Cached " <> Text.pack (show count) <> " users for workspace '" <> ws <> "'."
    CacheClear jsonOutput -> do
        withUserCache dataDir $ \conn -> clearCache conn ws
        if jsonOutput
            then
                LBS.putStrLn $
                    Aeson.Pretty.encodePretty $
                        Aeson.object
                            [ ("workspace", Aeson.toJSON ws)
                            , ("cleared", Aeson.Bool True)
                            ]
            else Text.putStrLn $ "Cleared user cache for workspace '" <> ws <> "'."
