module NotionCli.Commands.User.Print (
    printUsers,
    printUsersJson,
    printUser,
    printUserJson,
) where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.Users (BotUser (..), PersonUser (..), UserObject (..), UserType (..))
import NotionCli.Pretty (bold, dim)

printUsers :: Vector UserObject -> IO ()
printUsers users
    | Vector.null users = Text.putStrLn "(no users found)"
    | otherwise = Vector.forM_ users printUserLine

printUserLine :: UserObject -> IO ()
printUserLine UserObject{id = UUID uid, name, type_, person, bot} =
    let tag = case type_ of
            Person -> "[person]"
            Bot -> "[bot]   "
        userName = fromMaybe "(unnamed)" name
        detail = case (type_, person, bot) of
            (Person, Just PersonUser{email}, _) -> email
            (Bot, _, Just BotUser{workspaceName = Just ws}) -> ws
            _ -> ""
     in Text.putStrLn $ dim tag <> "  " <> bold userName <> "  " <> detail <> "  " <> dim uid

printUsersJson :: Vector UserObject -> IO ()
printUsersJson users =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Vector.map userToJson users

printUser :: UserObject -> IO ()
printUser UserObject{id = UUID uid, name, type_, person, bot} = do
    Text.putStrLn $ bold "Name:  " <> fromMaybe "(unnamed)" name
    Text.putStrLn $ bold "Type:  " <> typeLabel type_
    case (type_, person, bot) of
        (Person, Just PersonUser{email}, _) ->
            Text.putStrLn $ bold "Email: " <> email
        (Bot, _, Just BotUser{workspaceName = Just ws}) ->
            Text.putStrLn $ bold "Workspace: " <> ws
        _ -> pure ()
    Text.putStrLn $ bold "ID:    " <> uid

printUserJson :: UserObject -> IO ()
printUserJson user =
    LBS.putStrLn $ Aeson.Pretty.encodePretty $ userToJson user

typeLabel :: UserType -> Text
typeLabel Person = "person"
typeLabel Bot = "bot"

userToJson :: UserObject -> Aeson.Value
userToJson UserObject{id = UUID uid, name, type_, person, bot} =
    let base =
            [ "id" .= uid
            , "name" .= name
            , "type" .= typeLabel type_
            ]
        extra = case (type_, person, bot) of
            (Person, Just PersonUser{email}, _) -> ["email" .= email]
            (Bot, _, Just BotUser{workspaceName}) -> ["workspace_name" .= workspaceName]
            _ -> []
     in Aeson.object (base <> extra)
