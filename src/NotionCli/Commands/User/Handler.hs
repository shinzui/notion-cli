module NotionCli.Commands.User.Handler (
    handleUserCommand,
) where

import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import NotionCli.Commands.User.Print (printUser, printUserJson, printUsers, printUsersJson)
import NotionCli.Commands.User.Types (UserCommand (..), UserGetOpts (..), UserListOpts (..), UserMeOpts (..))
import NotionCli.Pagination (fetchAll)

handleUserCommand :: Methods -> UserCommand -> IO ()
handleUserCommand methods = \case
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
