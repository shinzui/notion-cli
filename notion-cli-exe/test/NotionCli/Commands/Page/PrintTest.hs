module NotionCli.Commands.Page.PrintTest (tests) where

import Data.Aeson (Value (..), (.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Vector qualified as Vector
import Notion.V1.Common (ObjectType (..), Parent (..), UUID (..))
import Notion.V1.Pages (PageObject (..), mkCreatePage, mkUpdatePage)
import Notion.V1.PropertyValue (PropertyValue, propertyValueResponseJSON)
import Notion.V1.Users (UserReference (..))
import NotionCli.Commands.Page.Print (pageJson, pagePropsJson)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup "Page.Print" $
    [ testCase ("relation completeness " <> show more) $ do
        let raw = relation more
        case Aeson.fromJSON raw of
          Aeson.Error err -> assertFailure err
          Aeson.Success pv -> do
            let props = Map.singleton "Related" pv
            pagePropsJson props @?= Aeson.object ["Related" .= raw]
            field "properties" (field "page" (pageJson (fixture props) Vector.empty))
              @?= Aeson.object ["Related" .= raw]
            -- Mutations must not reuse the response encoder.
            Aeson.toJSON pv @?= Aeson.object ["relation" .= ([] :: [Value])]
            field "properties" (Aeson.toJSON (mkCreatePage (WorkspaceParent True) props))
              @?= Aeson.object ["Related" .= Aeson.object ["relation" .= ([] :: [Value])]]
            field "properties" (Aeson.toJSON (mkUpdatePage props))
              @?= Aeson.object ["Related" .= Aeson.object ["relation" .= ([] :: [Value])]]
    | more <- [Just True, Just False, Nothing]
    ]
      <> [ testCase ("response payload " <> show raw) $
             case Aeson.fromJSON raw of
               Aeson.Error err -> assertFailure err
               Aeson.Success pv -> propertyValueResponseJSON pv @?= raw
         | raw <-
             [ Aeson.object ["id" .= ("n" :: Text), "type" .= ("number" :: Text), "number" .= Null],
               Aeson.object ["id" .= ("s" :: Text), "type" .= ("select" :: Text), "select" .= Null],
               Aeson.object ["id" .= ("f" :: Text), "type" .= ("formula" :: Text), "formula" .= Aeson.object ["type" .= ("string" :: Text), "string" .= ("computed" :: Text)]],
               Aeson.object ["id" .= ("u%3A" :: Text), "type" .= ("future_type" :: Text), "future_type" .= Aeson.object ["opaque" .= True]],
               Aeson.object ["id" .= ("r" :: Text), "type" .= ("rollup" :: Text), "rollup" .= Aeson.object ["type" .= ("array" :: Text), "function" .= ("show_original" :: Text), "array" .= [Aeson.object ["type" .= ("number" :: Text), "number" .= Null]]]]
             ]
         ]
      <> [ testCase "get keeps the page/blocks wrapper" $
             case pageJson (fixture Map.empty) Vector.empty of
               Object o -> do
                 KeyMap.size o @?= 2
                 field "id" (field "page" (Object o)) @?= Aeson.String "page"
                 field "blocks" (Object o) @?= Aeson.toJSON ([] :: [Value])
               _ -> assertFailure "expected object"
         ]

relation :: Maybe Bool -> Value
relation more =
  Aeson.object $
    ["id" .= ("rel%3A" :: Text), "type" .= ("relation" :: Text), "relation" .= ([] :: [Value])]
      <> maybe [] (\b -> ["has_more" .= b]) more

field :: Aeson.Key -> Value -> Value
field key (Object o) = maybe Null (\value -> value) (KeyMap.lookup key o)
field _ _ = Null

fixture :: Map.Map Text PropertyValue -> PageObject
fixture props =
  PageObject
    { id = UUID "page",
      createdTime = 0,
      lastEditedTime = 0,
      createdBy = user,
      lastEditedBy = user,
      cover = Nothing,
      icon = Nothing,
      parent = WorkspaceParent True,
      inTrash = False,
      isLocked = Nothing,
      isArchived = Nothing,
      properties = props,
      url = "https://notion.test/page",
      publicUrl = Nothing,
      object = Page
    }
  where
    user = UserReference (UUID "user") "user"
