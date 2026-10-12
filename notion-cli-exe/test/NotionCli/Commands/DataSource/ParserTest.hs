module NotionCli.Commands.DataSource.ParserTest (tests) where

import Data.List (isInfixOf)
import NotionCli.Commands.DataSource.FilterJson (validateFilterJsonOptions)
import NotionCli.Commands.DataSource.Parser (dataSourceCommandParser, parseFilterExprString)
import NotionCli.Commands.DataSource.Types (DSAddPropOpts (..), DataSourceCommand (..), FilterExpr (..), FilterOp (..))
import Options.Applicative (ParserResult (..), defaultPrefs, execParserPure, info)
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
  testGroup
    "NotionCli.Commands.DataSource.Parser"
    [ testCase "query accepts a filter JSON file" $
        case execParserPure defaultPrefs (info dataSourceCommandParser mempty) ["query", "source", "--filter-json", "filter.json", "--json", "--limit", "2", "--sort", "Name:asc"] of
          Success (DSQuery _) -> pure ()
          result -> assertFailure ("expected JSON filter query to parse: " <> show result),
      testGroup
        "JSON filter flag conflicts"
        [ testCase (show flags) $
            case execParserPure defaultPrefs (info dataSourceCommandParser mempty) (["query", "source", "--filter-json", "-"] <> flags) of
              Success (DSQuery opts) -> case validateFilterJsonOptions opts of
                Left _ -> pure ()
                Right () -> assertFailure "expected incompatible flags"
              result -> assertFailure (show result)
        | flags <- [["--where", "A:eq:true"], ["--filter", "P=X"], ["--filter-status", "Proposed"], ["--filter-logic", "and"], ["--filter-logic", "or"]]
        ],
      unknownOperatorTests,
      validOperatorTests,
      testCase "add-prop accepts a quoted reverse name" $
        case execParserPure defaultPrefs (info dataSourceCommandParser mempty) ["add-prop", "left", "--name", "Area", "--type", "relation", "--related-ds", "right", "--dual", "Related Commitments"] of
          Success (DSAddProp opts) -> dualName opts @?= Just "Related Commitments"
          result -> assertFailure ("expected add-prop to parse: " <> show result),
      testCase "add-prop defaults to no reverse name" $
        case execParserPure defaultPrefs (info dataSourceCommandParser mempty) ["add-prop", "left", "--name", "Area", "--type", "relation", "--related-ds", "right"] of
          Success (DSAddProp opts) -> dualName opts @?= Nothing
          result -> assertFailure ("expected add-prop to parse: " <> show result),
      testCase "--dual requires a value" $
        case execParserPure defaultPrefs (info dataSourceCommandParser mempty) ["add-prop", "left", "--name", "Area", "--type", "relation", "--related-ds", "right", "--dual"] of
          Failure _ -> pure ()
          result -> assertFailure ("expected a missing-value error: " <> show result)
    ]

unknownOperatorTests :: TestTree
unknownOperatorTests =
  testGroup
    "unknown operator errors list valid operators"
    [ testCase "'equals' is rejected and the error suggests 'eq'" $
        case parseFilterExprString "Chapter:equals:Austin TX" of
          Left err -> do
            assertBool "names the bad operator" ("Unknown filter operator 'equals'" `isInfixOf` err)
            assertBool "lists valid operators" ("Valid operators:" `isInfixOf` err)
            assertBool "includes the eq token" (", eq," `isInfixOf` (", " <> err <> ","))
          Right _ -> assertFailure "expected a Left for operator 'equals'",
      testCase "'is_not_empty' is rejected and the error suggests not_empty" $
        case parseFilterExprString "Chapter:is_not_empty" of
          Left err -> assertBool "includes not_empty" ("not_empty" `isInfixOf` err)
          Right _ -> assertFailure "expected a Left for operator 'is_not_empty'"
    ]

validOperatorTests :: TestTree
validOperatorTests =
  testGroup
    "valid operators still parse"
    [ testCase "eq with value" $
        parseFilterExprString "Chapter:eq:Austin TX"
          @?= Right FilterExpr {property = "Chapter", operator = OpEq, value = Just "Austin TX"},
      testCase "not_empty without value" $
        parseFilterExprString "Chapter:not_empty"
          @?= Right FilterExpr {property = "Chapter", operator = OpNotEmpty, value = Nothing}
    ]
