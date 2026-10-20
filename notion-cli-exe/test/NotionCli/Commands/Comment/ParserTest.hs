module NotionCli.Commands.Comment.ParserTest (tests) where

import NotionCli.Commands.Comment.Parser (commentCommandParser)
import NotionCli.Commands.Comment.Types (CommentAddOpts (..), CommentCommand (..))
import NotionCli.Config.Types (CommentDisplayAs (..))
import Options.Applicative (defaultPrefs, execParserPure, getParseResult, info)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Comment.Parser"
    [ testGroup
        "display choices"
        [ testCase (show (choice, flags)) $
            case parse (["add", "page"] <> flags <> ["--display-as", choice]) of
              Just (CommentAdd CommentAddOpts {displayAs}) -> displayAs @?= Just expected
              other -> assertFailure (show other)
        | (choice, expected) <- [("user", CommentAsUser), ("integration", CommentAsIntegration)],
          flags <- [["body"], ["body", "--markdown"], ["--stdin"], ["body", "--discussion", "thread"], ["body", "--block", "block"]]
        ],
      testCase "unset choice preserves default" $
        case parse ["add", "page", "body"] of
          Just (CommentAdd CommentAddOpts {displayAs}) -> displayAs @?= Nothing
          other -> assertFailure (show other),
      testCase "reject unsupported choice" $
        case parse ["add", "page", "body", "--display-as", "custom"] of
          Nothing -> pure ()
          other -> assertFailure (show other)
    ]

parse :: [String] -> Maybe CommentCommand
parse = getParseResult . execParserPure defaultPrefs (info commentCommandParser mempty)
