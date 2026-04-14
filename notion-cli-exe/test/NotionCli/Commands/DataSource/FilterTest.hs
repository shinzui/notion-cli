module NotionCli.Commands.DataSource.FilterTest (tests) where

import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Vector qualified as Vector
import Notion.V1.Filter (
    CheckboxCondition (..),
    DateCondition (..),
    Filter (..),
    MultiSelectCondition (..),
    NumberCondition (..),
    PropertyCondition (..),
    SelectCondition (..),
    StatusCondition (..),
    TextCondition (..),
    UniqueIdCondition (..),
 )
import Notion.V1.Properties (NumberFormat (..), PropertySchema (..))
import NotionCli.Commands.DataSource.Filter (buildFilters)
import NotionCli.Commands.DataSource.Types (FilterExpr (..), FilterOp (..))
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "NotionCli.Commands.DataSource.Filter"
        [ buildFiltersTests
        ]

-- A mock schema for testing
mockSchema :: Map.Map Text PropertySchema
mockSchema =
    Map.fromList
        [ ("Name", TitleSchema{schemaId = "title", schemaName = "Name"})
        , ("Description", RichTextSchema{schemaId = "desc", schemaName = "Description"})
        , ("Score", NumberSchema{schemaId = "score", schemaName = "Score", numberFormat = NumberPlain})
        , ("Priority", SelectSchema{schemaId = "pri", schemaName = "Priority", selectOptions = Vector.empty})
        , ("Tags", MultiSelectSchema{schemaId = "tags", schemaName = "Tags", multiSelectOptions = Vector.empty})
        , ("Status", StatusSchema{schemaId = "status", schemaName = "Status", statusOptions = Vector.empty, statusGroups = Vector.empty})
        , ("Due", DateSchema{schemaId = "due", schemaName = "Due"})
        , ("Active", CheckboxSchema{schemaId = "active", schemaName = "Active"})
        , ("TaskId", UniqueIdSchema{schemaId = "uid", schemaName = "TaskId", uniqueIdPrefix = Just "TASK"})
        ]

buildFiltersTests :: TestTree
buildFiltersTests =
    testGroup
        "buildFilters"
        [ testGroup
            "text properties"
            [ testCase "title equals" $ do
                let exprs = [FilterExpr{property = "Name", operator = OpEq, value = Just "Hello"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Name" (TitleCondition (TextEquals "Hello"))]
            , testCase "rich_text contains" $ do
                let exprs = [FilterExpr{property = "Description", operator = OpContains, value = Just "foo"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Description" (RichTextCondition (TextContains "foo"))]
            , testCase "text starts_with" $ do
                let exprs = [FilterExpr{property = "Name", operator = OpStartsWith, value = Just "A"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Name" (TitleCondition (TextStartsWith "A"))]
            , testCase "text empty" $ do
                let exprs = [FilterExpr{property = "Name", operator = OpEmpty, value = Nothing}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Name" (TitleCondition TextIsEmpty)]
            ]
        , testGroup
            "number properties"
            [ testCase "number greater than" $ do
                let exprs = [FilterExpr{property = "Score", operator = OpGt, value = Just "80"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Score" (NumberCondition (NumGreaterThan 80))]
            , testCase "number equals" $ do
                let exprs = [FilterExpr{property = "Score", operator = OpEq, value = Just "42.5"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Score" (NumberCondition (NumEquals 42.5))]
            , testCase "number invalid value" $ do
                let exprs = [FilterExpr{property = "Score", operator = OpGt, value = Just "abc"}]
                    result = buildFilters mockSchema exprs
                assertBool "should be Left" (isLeft result)
            ]
        , testGroup
            "select properties"
            [ testCase "select equals" $ do
                let exprs = [FilterExpr{property = "Priority", operator = OpEq, value = Just "High"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Priority" (SelectCondition (SelectEquals "High"))]
            , testCase "select not equals" $ do
                let exprs = [FilterExpr{property = "Priority", operator = OpNeq, value = Just "Low"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Priority" (SelectCondition (SelectDoesNotEqual "Low"))]
            ]
        , testGroup
            "multi_select properties"
            [ testCase "multi_select contains" $ do
                let exprs = [FilterExpr{property = "Tags", operator = OpContains, value = Just "urgent"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Tags" (MultiSelectCondition (MultiSelectContains "urgent"))]
            ]
        , testGroup
            "status properties"
            [ testCase "status equals" $ do
                let exprs = [FilterExpr{property = "Status", operator = OpEq, value = Just "Done"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Status" (StatusCondition (StatusEquals "Done"))]
            ]
        , testGroup
            "date properties"
            [ testCase "date before" $ do
                let exprs = [FilterExpr{property = "Due", operator = OpBefore, value = Just "2026-04-01"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Due" (DateCondition (DateBefore "2026-04-01"))]
            , testCase "date past_week (no value)" $ do
                let exprs = [FilterExpr{property = "Due", operator = OpPastWeek, value = Nothing}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Due" (DateCondition DatePastWeek)]
            ]
        , testGroup
            "checkbox properties"
            [ testCase "checkbox equals true" $ do
                let exprs = [FilterExpr{property = "Active", operator = OpEq, value = Just "true"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Active" (CheckboxCondition (CheckboxEquals True))]
            , testCase "checkbox equals false" $ do
                let exprs = [FilterExpr{property = "Active", operator = OpEq, value = Just "false"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "Active" (CheckboxCondition (CheckboxEquals False))]
            , testCase "checkbox invalid value" $ do
                let exprs = [FilterExpr{property = "Active", operator = OpEq, value = Just "maybe"}]
                    result = buildFilters mockSchema exprs
                assertBool "should be Left" (isLeft result)
            ]
        , testGroup
            "unique_id properties"
            [ testCase "unique_id equals" $ do
                let exprs = [FilterExpr{property = "TaskId", operator = OpEq, value = Just "42"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "TaskId" (UniqueIdCondition (UniqueIdEquals 42))]
            , testCase "unique_id greater than" $ do
                let exprs = [FilterExpr{property = "TaskId", operator = OpGt, value = Just "100"}]
                buildFilters mockSchema exprs @?= Right [PropertyFilter "TaskId" (UniqueIdCondition (UniqueIdGreaterThan 100))]
            ]
        , testGroup
            "error cases"
            [ testCase "unknown property" $ do
                let exprs = [FilterExpr{property = "Nonexistent", operator = OpEq, value = Just "x"}]
                    result = buildFilters mockSchema exprs
                assertBool "should be Left for unknown property" (isLeft result)
            , testCase "invalid operator for property type" $ do
                let exprs = [FilterExpr{property = "Active", operator = OpContains, value = Just "x"}]
                    result = buildFilters mockSchema exprs
                assertBool "should be Left for invalid operator" (isLeft result)
            , testCase "value-requiring operator without value" $ do
                let exprs = [FilterExpr{property = "Name", operator = OpEq, value = Nothing}]
                    result = buildFilters mockSchema exprs
                assertBool "should be Left when value missing" (isLeft result)
            , testCase "no-value operator with unexpected value" $ do
                let exprs = [FilterExpr{property = "Name", operator = OpEmpty, value = Just "oops"}]
                    result = buildFilters mockSchema exprs
                assertBool "should be Left when extra value given" (isLeft result)
            ]
        , testGroup
            "multiple filters"
            [ testCase "multiple exprs produce multiple filters" $ do
                let exprs =
                        [ FilterExpr{property = "Status", operator = OpEq, value = Just "Done"}
                        , FilterExpr{property = "Priority", operator = OpEq, value = Just "High"}
                        ]
                buildFilters mockSchema exprs
                    @?= Right
                        [ PropertyFilter "Status" (StatusCondition (StatusEquals "Done"))
                        , PropertyFilter "Priority" (SelectCondition (SelectEquals "High"))
                        ]
            , testCase "empty exprs produce empty list" $ do
                buildFilters mockSchema [] @?= Right []
            ]
        ]

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft (Right _) = False
