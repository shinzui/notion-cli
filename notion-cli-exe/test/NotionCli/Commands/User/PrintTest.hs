module NotionCli.Commands.User.PrintTest (tests) where

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Notion.V1.Common (ObjectType (..), UUID (..))
import Notion.V1.Users (BotUser (..), PersonUser (..), UserObject (..), UserOwner (..), UserType (..))
import NotionCli.Commands.User.Print (ownerUserId, userToJson)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "User.Print"
    [ testCase "user owner is nested and bot fields stay intact" $ do
        userToJson (botObject (Just (UserOwner "user" (UUID "human"))))
          @?= Aeson.object (base <> [("owner", Aeson.object [("type", Aeson.String "user"), ("user", Aeson.object [("id", Aeson.String "human")])])])
        ownerUserId (botValue (Just (UserOwner "user" (UUID "human")))) @?= Just "human",
      testCase "workspace owner variant is preserved" $ do
        userToJson (botObject (Just (WorkspaceOwner "workspace" True)))
          @?= Aeson.object (base <> [("owner", Aeson.object [("type", Aeson.String "workspace"), ("workspace", Aeson.Bool True)])])
        ownerUserId (botValue (Just (WorkspaceOwner "workspace" True))) @?= Nothing,
      testCase "unknown owner stays verbatim" $ do
        let raw = Aeson.object [("type", Aeson.String "future"), ("opaque", Aeson.Bool True)]
        userToJson (botObject (Just (UnknownOwner "future" raw))) @?= Aeson.object (base <> [("owner", raw)]),
      testCase "missing owner keeps previous JSON shape" $ do
        userToJson (botObject Nothing) @?= Aeson.object base
        ownerUserId (botValue Nothing) @?= Nothing,
      testCase "person JSON remains unchanged" $
        userToJson personObject @?= Aeson.object [("id", Aeson.String "person"), ("name", Aeson.String "Person"), ("type", Aeson.String "person"), ("email", Aeson.String "person@example.com")],
      testCase "decode real owner envelope then output only modeled owner ID" $
        case Aeson.fromJSON rawBot of
          Aeson.Error err -> fail err
          Aeson.Success user -> case userToJson user of
            Aeson.Object values -> KeyMap.lookup "owner" values @?= Just (Aeson.object [("type", Aeson.String "user"), ("user", Aeson.object [("id", Aeson.String "human")])])
            _ -> fail "expected object"
    ]
  where
    base = [("id", Aeson.String "bot"), ("name", Aeson.String "Bot"), ("type", Aeson.String "bot"), ("workspace_name", Aeson.String "Workspace")]
    rawBot = Aeson.object [("object", Aeson.String "user"), ("id", Aeson.String "bot"), ("type", Aeson.String "bot"), ("bot", Aeson.object [("owner", Aeson.object [("type", Aeson.String "user"), ("user", Aeson.object [("id", Aeson.String "human"), ("name", Aeson.String "Private")])])])]

botValue :: Maybe UserOwner -> BotUser
botValue owner = BotUser owner (Just "Workspace") Nothing Nothing

botObject :: Maybe UserOwner -> UserObject
botObject owner = UserObject (UUID "bot") (Just "Bot") Nothing Bot Nothing (Just (botValue owner)) User

personObject :: UserObject
personObject = UserObject (UUID "person") (Just "Person") Nothing Person (Just (PersonUser (Just "person@example.com"))) Nothing User
