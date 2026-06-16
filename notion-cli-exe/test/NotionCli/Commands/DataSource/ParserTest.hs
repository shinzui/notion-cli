module NotionCli.Commands.DataSource.ParserTest (tests) where

import Data.List (isInfixOf)
import NotionCli.Commands.DataSource.Parser (parseFilterExprString)
import NotionCli.Commands.DataSource.Types (FilterExpr (..), FilterOp (..))
import Test.Tasty
import Test.Tasty.HUnit

tests :: TestTree
tests =
    testGroup
        "NotionCli.Commands.DataSource.Parser"
        [ unknownOperatorTests
        , validOperatorTests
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
                Right _ -> assertFailure "expected a Left for operator 'equals'"
        , testCase "'is_not_empty' is rejected and the error suggests not_empty" $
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
                @?= Right FilterExpr{property = "Chapter", operator = OpEq, value = Just "Austin TX"}
        , testCase "not_empty without value" $
            parseFilterExprString "Chapter:not_empty"
                @?= Right FilterExpr{property = "Chapter", operator = OpNotEmpty, value = Nothing}
        ]
