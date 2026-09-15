module NotionCli.Commands.Search.PrintTest
  ( tests,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Common (ObjectType (..), Parent (..), UUID (..))
import Notion.V1.DataSources qualified as DataSources
import Notion.V1.Pages qualified as Pages
import Notion.V1.Users (UserReference (..))
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Search.Print (searchResultInfo, searchResultLine, searchResultToJson)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertEqual, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Search.Print"
    [ testGroup "human output" (map lineCase fixtures),
      testGroup "JSON output" (map jsonCase fixtures),
      testCase "partial typed results remain selectable" $ do
        fmap (\(_, resourceType, _) -> resourceType) (searchResultInfo partialPage)
          @?= Just PageResource
        fmap (\(_, resourceType, _) -> resourceType) (searchResultInfo partialDataSource)
          @?= Just DataSourceResource,
      testCase "unknown results are not selectable" $
        searchResultInfo unknownResult @?= Nothing
    ]
  where
    lineCase (name, result, marker, _) =
      testCase name $ assertBool ("missing marker " <> Text.unpack marker) (marker `Text.isInfixOf` searchResultLine result)
    jsonCase (name, result, _, expected) =
      testCase name $ assertEqual "JSON result" expected (searchResultToJson result)

fixtures :: [(String, DataSources.PageOrDataSource, Text.Text, Aeson.Value)]
fixtures =
  [ ("full page", fullPage, "[page]", Aeson.object ["type" .= ("page" :: Text.Text), "id" .= ("page-full" :: Text.Text), "title" .= ("(untitled)" :: Text.Text), "url" .= ("https://notion.test/page" :: Text.Text)]),
    ("partial page", partialPage, "(partial)", Aeson.object ["type" .= ("page" :: Text.Text), "id" .= ("page-partial" :: Text.Text), "partial" .= True]),
    ("full data source", fullDataSource, "[datasource]", Aeson.object ["type" .= ("data_source" :: Text.Text), "id" .= ("ds-full" :: Text.Text), "title" .= ("(untitled)" :: Text.Text), "url" .= ("https://notion.test/ds" :: Text.Text)]),
    ("partial data source", partialDataSource, "(partial)", Aeson.object ["type" .= ("data_source" :: Text.Text), "id" .= ("ds-partial" :: Text.Text), "properties" .= Aeson.object [], "partial" .= True]),
    ("unknown", unknownResult, "[unknown]", unknownJson)
  ]

fullPage :: DataSources.PageOrDataSource
fullPage =
  DataSources.PageResult
    Pages.PageObject
      { Pages.id = UUID "page-full",
        Pages.createdTime = 1,
        Pages.lastEditedTime = 2,
        Pages.createdBy = user,
        Pages.lastEditedBy = user,
        Pages.cover = Nothing,
        Pages.icon = Nothing,
        Pages.parent = WorkspaceParent True,
        Pages.inTrash = False,
        Pages.isLocked = Nothing,
        Pages.isArchived = Nothing,
        Pages.properties = Map.empty,
        Pages.url = "https://notion.test/page",
        Pages.publicUrl = Nothing,
        Pages.object = Page
      }

partialPage :: DataSources.PageOrDataSource
partialPage = DataSources.PartialPageResult (Pages.PartialPageObject (UUID "page-partial"))

fullDataSource :: DataSources.PageOrDataSource
fullDataSource =
  DataSources.DataSourceResult
    DataSources.DataSourceObject
      { DataSources.id = UUID "ds-full",
        DataSources.createdTime = 1,
        DataSources.lastEditedTime = 2,
        DataSources.createdBy = user,
        DataSources.lastEditedBy = user,
        DataSources.title = Vector.empty,
        DataSources.description = Vector.empty,
        DataSources.properties = Map.empty,
        DataSources.url = "https://notion.test/ds",
        DataSources.parent = WorkspaceParent True,
        DataSources.databaseParent = Nothing,
        DataSources.isInline = Nothing,
        DataSources.databaseType = Nothing,
        DataSources.inTrash = Nothing,
        DataSources.publicUrl = Nothing,
        DataSources.icon = Nothing,
        DataSources.cover = Nothing,
        DataSources.object = DataSource
      }

partialDataSource :: DataSources.PageOrDataSource
partialDataSource =
  DataSources.PartialDataSourceResult
    DataSources.PartialDataSourceObject
      { DataSources.id = UUID "ds-partial",
        DataSources.properties = Map.empty
      }

unknownResult :: DataSources.PageOrDataSource
unknownResult = DataSources.UnknownResult unknownJson

unknownJson :: Aeson.Value
unknownJson = Aeson.object ["object" .= ("future_object" :: Text.Text), "opaque" .= (42 :: Int)]

user :: UserReference
user = UserReference {id = UUID "user", object = "user"}
