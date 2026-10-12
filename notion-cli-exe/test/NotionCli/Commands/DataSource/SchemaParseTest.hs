module NotionCli.Commands.DataSource.SchemaParseTest (tests) where

import Data.Aeson (Value, object, toJSON, (.=))
import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.DataSources qualified as DataSources
import Notion.V1.Properties (PropertySchema (..), PropertyUpdate (..), SelectColor (..), SelectOption (..))
import NotionCli.Commands.DataSource.SchemaParse (applyRelationDual, buildPropertySchema, optionUpdateApplied, parseSelectColor, parseSelectColorE, parseSelectOption, removeOptionByName, updateOptionByName)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
  testGroup
    "NotionCli.Commands.DataSource.SchemaParse"
    [ relationTests,
      parseSelectOptionTests,
      parseSelectColorTests,
      parseSelectColorETests,
      updateOptionByNameTests,
      optionUpdateAppliedTests,
      removeOptionByNameTests
    ]

relationTests :: TestTree
relationTests =
  testGroup
    "relation request construction"
    [ testCase "dual request names the reverse without inventing its ID" $
        fmap updateJson (relation >>= applyRelationDual (Just "Related Commitments"))
          @?= Right (expectedRequest (object ["data_source_id" .= target, "type" .= ("dual_property" :: Text.Text), "dual_property" .= object ["synced_property_name" .= ("Related Commitments" :: Text.Text)]])),
      testCase "one-way request stays unchanged" $
        fmap updateJson (relation >>= applyRelationDual Nothing)
          @?= Right (expectedRequest (object ["data_source_id" .= target, "type" .= ("single_property" :: Text.Text), "single_property" .= object []])),
      testCase "nonblank reverse name is retained exactly" $
        fmap updateJson (relation >>= applyRelationDual (Just " Commitments "))
          @?= Right (expectedRequest (object ["data_source_id" .= target, "type" .= ("dual_property" :: Text.Text), "dual_property" .= object ["synced_property_name" .= (" Commitments " :: Text.Text)]])),
      testCase "empty reverse name is rejected" $
        (relation >>= applyRelationDual (Just "")) @?= Left "--dual requires a nonblank reverse property name",
      testCase "whitespace-only reverse name is rejected" $
        (relation >>= applyRelationDual (Just " \t\n")) @?= Left "--dual requires a nonblank reverse property name",
      testCase "nonrelation dual flag is rejected" $
        (buildPropertySchema "checkbox" Nothing Nothing Nothing Nothing >>= applyRelationDual (Just "Commitments")) @?= Left "--dual is only valid for --type relation",
      testCase "missing relation target is rejected" $
        (buildPropertySchema "relation" Nothing Nothing Nothing Nothing >>= applyRelationDual (Just "Commitments")) @?= Left "Property type 'relation' requires --related-ds DATA_SOURCE_ID",
      testCase "no dual leaves nonrelation schemas unchanged" $ do
        let schema = buildPropertySchema "checkbox" Nothing Nothing Nothing Nothing
        (schema >>= applyRelationDual Nothing) @?= schema
    ]
  where
    target = "11111111-2222-3333-4444-555555555555" :: Text.Text
    relation = buildPropertySchema "relation" Nothing Nothing Nothing (Just target)
    expectedRequest config = object ["properties" .= object ["Area" .= object ["name" .= ("" :: Text.Text), "type" .= ("relation" :: Text.Text), "relation" .= config]]]

updateJson :: PropertySchema -> Value
updateJson schema =
  toJSON
    DataSources.UpdateDataSource
      { title = Nothing,
        icon = Nothing,
        properties = Just (Map.singleton "Area" (SetPropertySchema schema)),
        inTrash = Nothing,
        parent = Nothing
      }

parseSelectOptionTests :: TestTree
parseSelectOptionTests =
  testGroup
    "parseSelectOption"
    [ testCase "plain name, no color" $
        parseSelectOption "Austin TX"
          @?= Right SelectOption {id = Nothing, name = "Austin TX", color = Nothing, description = Nothing},
      testCase "name with recognized color suffix" $
        parseSelectOption "Austin TX:blue"
          @?= Right SelectOption {id = Nothing, name = "Austin TX", color = Just Blue, description = Nothing},
      testCase "trailing token that is not a color stays part of the name" $
        parseSelectOption "Priority: High"
          @?= Right SelectOption {id = Nothing, name = "Priority: High", color = Nothing, description = Nothing},
      testCase "comma in name is rejected with the Notion-restriction message" $
        case parseSelectOption "Marin County, CA" of
          Left err -> assertBool ("error should mention commas: " <> Text.unpack err) (Text.isInfixOf "commas" err)
          Right _ -> assertFailure "expected a Left for a comma-containing option name",
      testCase "comma is still rejected even with a color suffix" $
        assertBool "should be Left" (isLeft (parseSelectOption "Marin County, CA:red")),
      testCase "empty name is rejected" $
        assertBool "should be Left" (isLeft (parseSelectOption ""))
    ]

parseSelectColorTests :: TestTree
parseSelectColorTests =
  testGroup
    "parseSelectColor"
    [ testCase "known color" $ parseSelectColor "green" @?= Just Green,
      testCase "grey alias maps to gray" $ parseSelectColor "grey" @?= Just Gray,
      testCase "unknown token" $ parseSelectColor "chartreuse" @?= Nothing
    ]

parseSelectColorETests :: TestTree
parseSelectColorETests =
  testGroup
    "parseSelectColorE"
    [ testCase "known color is Right" $ parseSelectColorE "blue" @?= Right Blue,
      testCase "unknown color is Left mentioning the token" $
        case parseSelectColorE "chartreuse" of
          Left err -> assertBool ("error should mention the token: " <> Text.unpack err) (Text.isInfixOf "chartreuse" err)
          Right _ -> assertFailure "expected a Left for an unknown color"
    ]

-- | Two options carrying real ids, as they arrive from a fetched schema.
sampleOptions :: Vector SelectOption
sampleOptions =
  Vector.fromList
    [ SelectOption {id = Just "opt-1", name = "Austin TX", color = Just Blue, description = Just "Texas"},
      SelectOption {id = Just "opt-2", name = "Marin", color = Just Red, description = Nothing}
    ]

updateOptionByNameTests :: TestTree
updateOptionByNameTests =
  testGroup
    "updateOptionByName"
    [ testCase "rename preserves the option's id and color and its position" $
        fmap Vector.toList (updateOptionByName "Austin TX" (\o -> o {name = "Austin, Texas"}) sampleOptions)
          @?= Right
            [ SelectOption {id = Just "opt-1", name = "Austin, Texas", color = Just Blue, description = Just "Texas"},
              SelectOption {id = Just "opt-2", name = "Marin", color = Just Red, description = Nothing}
            ],
      testCase "recolor changes only the color, keeping id and name" $
        fmap Vector.toList (updateOptionByName "Marin" (\o -> o {color = Just Green}) sampleOptions)
          @?= Right
            [ SelectOption {id = Just "opt-1", name = "Austin TX", color = Just Blue, description = Just "Texas"},
              SelectOption {id = Just "opt-2", name = "Marin", color = Just Green, description = Nothing}
            ],
      testCase "unknown option name yields Left listing available options" $
        case updateOptionByName "Nope" (\o -> o {name = "x"}) sampleOptions of
          Left err ->
            assertBool ("error should list available options: " <> Text.unpack err) $
              Text.isInfixOf "Austin TX" err && Text.isInfixOf "Marin" err
          Right _ -> assertFailure "expected a Left for a missing option"
    ]

optionUpdateAppliedTests :: TestTree
optionUpdateAppliedTests =
  testGroup
    "optionUpdateApplied"
    [ testCase "accepts the requested name and color on the same option id" $
        optionUpdateApplied
          (Just "opt-1")
          "Austin, Texas"
          (Just Green)
          (Vector.fromList [SelectOption {id = Just "opt-1", name = "Austin, Texas", color = Just Green, description = Nothing}])
          @?= True,
      testCase "rejects a response that kept the old name" $
        optionUpdateApplied (Just "opt-1") "Austin, Texas" Nothing sampleOptions @?= False,
      testCase "rejects the requested value on a different option id" $
        optionUpdateApplied
          (Just "opt-1")
          "Austin, Texas"
          Nothing
          (Vector.fromList [SelectOption {id = Just "opt-2", name = "Austin, Texas", color = Just Blue, description = Nothing}])
          @?= False
    ]

removeOptionByNameTests :: TestTree
removeOptionByNameTests =
  testGroup
    "removeOptionByName"
    [ testCase "drops the named option, keeping the rest" $
        fmap Vector.toList (removeOptionByName ["Austin TX"] sampleOptions)
          @?= Right [SelectOption {id = Just "opt-2", name = "Marin", color = Just Red, description = Nothing}],
      testCase "an absent requested name yields Left naming the missing name" $
        case removeOptionByName ["Austin TX", "Nope"] sampleOptions of
          Left err -> assertBool ("error should name the missing option: " <> Text.unpack err) (Text.isInfixOf "Nope" err)
          Right _ -> assertFailure "expected a Left when a requested name is absent"
    ]

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft (Right _) = False
