module NotionCli.Commands.Page.PropertyParseTest (tests) where

import Data.Vector qualified as Vector
import Notion.V1.Properties (PropertySchema (..), SelectOption (..))
import NotionCli.Commands.Page.PropertyParse (parsePropertyValue)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
  testGroup
    "NotionCli.Commands.Page.PropertyParse"
    [ createMissingOptionsTests
    ]

selectSchema :: PropertySchema
selectSchema = SelectSchema {schemaId = "s", schemaName = "Chapter", schemaDescription = Nothing, selectOptions = Vector.fromList [SelectOption {id = Nothing, name = "Austin TX", color = Nothing, description = Nothing}]}

statusSchema :: PropertySchema
statusSchema = StatusSchema {schemaId = "st", schemaName = "Stage", schemaDescription = Nothing, statusOptions = Vector.fromList [SelectOption {id = Nothing, name = "Todo", color = Nothing, description = Nothing}], statusGroups = Vector.empty}

multiSelectSchema :: PropertySchema
multiSelectSchema = MultiSelectSchema {schemaId = "m", schemaName = "Tags", schemaDescription = Nothing, multiSelectOptions = Vector.fromList [SelectOption {id = Nothing, name = "X", color = Nothing, description = Nothing}]}

createMissingOptionsTests :: TestTree
createMissingOptionsTests =
  testGroup
    "parsePropertyValue --create-missing-options"
    [ testCase "select: known value parses regardless of flag" $ do
        assertBool "False, known -> Right" (isRight (parsePropertyValue False sel "Austin TX"))
        assertBool "True, known -> Right" (isRight (parsePropertyValue True sel "Austin TX")),
      testCase "select: unknown value rejected without flag" $
        assertBool "False, unknown -> Left" (isLeft (parsePropertyValue False sel "San Francisco CA")),
      testCase "select: unknown value accepted with flag" $
        assertBool "True, unknown -> Right" (isRight (parsePropertyValue True sel "San Francisco CA")),
      testCase "status: unknown value rejected without flag, accepted with flag" $ do
        assertBool "False, unknown -> Left" (isLeft (parsePropertyValue False statusSchema "Doing"))
        assertBool "True, unknown -> Right" (isRight (parsePropertyValue True statusSchema "Doing")),
      testCase "multi_select: unknown member rejected without flag, accepted with flag" $ do
        assertBool "False, unknown -> Left" (isLeft (parsePropertyValue False multiSelectSchema "X,Y"))
        assertBool "True, unknown -> Right" (isRight (parsePropertyValue True multiSelectSchema "X,Y"))
    ]
  where
    sel = selectSchema

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft (Right _) = False

isRight :: Either a b -> Bool
isRight = not . isLeft
