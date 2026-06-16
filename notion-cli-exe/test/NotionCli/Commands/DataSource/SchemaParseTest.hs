module NotionCli.Commands.DataSource.SchemaParseTest (tests) where

import Data.Text qualified as Text
import Notion.V1.Properties (SelectColor (..), SelectOption (..))
import NotionCli.Commands.DataSource.SchemaParse (parseSelectColor, parseSelectOption)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "NotionCli.Commands.DataSource.SchemaParse"
        [ parseSelectOptionTests
        , parseSelectColorTests
        ]

parseSelectOptionTests :: TestTree
parseSelectOptionTests =
    testGroup
        "parseSelectOption"
        [ testCase "plain name, no color" $
            parseSelectOption "Austin TX"
                @?= Right SelectOption{id = Nothing, name = "Austin TX", color = Nothing}
        , testCase "name with recognized color suffix" $
            parseSelectOption "Austin TX:blue"
                @?= Right SelectOption{id = Nothing, name = "Austin TX", color = Just Blue}
        , testCase "trailing token that is not a color stays part of the name" $
            parseSelectOption "Priority: High"
                @?= Right SelectOption{id = Nothing, name = "Priority: High", color = Nothing}
        , testCase "comma in name is rejected with the Notion-restriction message" $
            case parseSelectOption "Marin County, CA" of
                Left err -> assertBool ("error should mention commas: " <> Text.unpack err) (Text.isInfixOf "commas" err)
                Right _ -> assertFailure "expected a Left for a comma-containing option name"
        , testCase "comma is still rejected even with a color suffix" $
            assertBool "should be Left" (isLeft (parseSelectOption "Marin County, CA:red"))
        , testCase "empty name is rejected" $
            assertBool "should be Left" (isLeft (parseSelectOption ""))
        ]

parseSelectColorTests :: TestTree
parseSelectColorTests =
    testGroup
        "parseSelectColor"
        [ testCase "known color" $ parseSelectColor "green" @?= Just Green
        , testCase "grey alias maps to gray" $ parseSelectColor "grey" @?= Just Gray
        , testCase "unknown token" $ parseSelectColor "chartreuse" @?= Nothing
        ]

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft (Right _) = False
