module NotionCli.Commands.DataSource.SchemaParseTest (tests) where

import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Properties (SelectColor (..), SelectOption (..))
import NotionCli.Commands.DataSource.SchemaParse (parseSelectColor, parseSelectColorE, parseSelectOption, removeOptionByName, updateOptionByName)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "NotionCli.Commands.DataSource.SchemaParse"
        [ parseSelectOptionTests
        , parseSelectColorTests
        , parseSelectColorETests
        , updateOptionByNameTests
        , removeOptionByNameTests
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

parseSelectColorETests :: TestTree
parseSelectColorETests =
    testGroup
        "parseSelectColorE"
        [ testCase "known color is Right" $ parseSelectColorE "blue" @?= Right Blue
        , testCase "unknown color is Left mentioning the token" $
            case parseSelectColorE "chartreuse" of
                Left err -> assertBool ("error should mention the token: " <> Text.unpack err) (Text.isInfixOf "chartreuse" err)
                Right _ -> assertFailure "expected a Left for an unknown color"
        ]

-- | Two options carrying real ids, as they arrive from a fetched schema.
sampleOptions :: Vector SelectOption
sampleOptions =
    Vector.fromList
        [ SelectOption{id = Just "opt-1", name = "Austin TX", color = Just Blue}
        , SelectOption{id = Just "opt-2", name = "Marin", color = Just Red}
        ]

updateOptionByNameTests :: TestTree
updateOptionByNameTests =
    testGroup
        "updateOptionByName"
        [ testCase "rename preserves the option's id and color and its position" $
            fmap Vector.toList (updateOptionByName "Austin TX" (\o -> o{name = "Austin, Texas"}) sampleOptions)
                @?= Right
                    [ SelectOption{id = Just "opt-1", name = "Austin, Texas", color = Just Blue}
                    , SelectOption{id = Just "opt-2", name = "Marin", color = Just Red}
                    ]
        , testCase "recolor changes only the color, keeping id and name" $
            fmap Vector.toList (updateOptionByName "Marin" (\o -> o{color = Just Green}) sampleOptions)
                @?= Right
                    [ SelectOption{id = Just "opt-1", name = "Austin TX", color = Just Blue}
                    , SelectOption{id = Just "opt-2", name = "Marin", color = Just Green}
                    ]
        , testCase "unknown option name yields Left listing available options" $
            case updateOptionByName "Nope" (\o -> o{name = "x"}) sampleOptions of
                Left err ->
                    assertBool ("error should list available options: " <> Text.unpack err) $
                        Text.isInfixOf "Austin TX" err && Text.isInfixOf "Marin" err
                Right _ -> assertFailure "expected a Left for a missing option"
        ]

removeOptionByNameTests :: TestTree
removeOptionByNameTests =
    testGroup
        "removeOptionByName"
        [ testCase "drops the named option, keeping the rest" $
            fmap Vector.toList (removeOptionByName ["Austin TX"] sampleOptions)
                @?= Right [SelectOption{id = Just "opt-2", name = "Marin", color = Just Red}]
        , testCase "an absent requested name yields Left naming the missing name" $
            case removeOptionByName ["Austin TX", "Nope"] sampleOptions of
                Left err -> assertBool ("error should name the missing option: " <> Text.unpack err) (Text.isInfixOf "Nope" err)
                Right _ -> assertFailure "expected a Left when a requested name is absent"
        ]

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft (Right _) = False
