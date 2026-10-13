module NotionCli.Commands.Page.ParserTest
  ( tests,
  )
where

import NotionCli.Commands.Page.Parser (pageCommandParser)
import NotionCli.Commands.Page.Types (OutputFormat (..), PageCommand (..), PageDeleteOpts (..), PageGetOpts (..))
import Options.Applicative (defaultPrefs, execParserPure, getParseResult, info)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Page.Parser"
    [ testCase "delete accepts an explicit target" $
        case getParseResult (execParserPure defaultPrefs (info pageCommandParser mempty) ["delete", "weekly"]) of
          Nothing -> assertFailure "delete should parse"
          Just (PageDelete PageDeleteOpts {pageId, yes}) -> (pageId, yes) @?= ("weekly", False)
          Just other -> assertFailure (show other),
      testCase "delete accepts --yes with a target" $
        case getParseResult (execParserPure defaultPrefs (info pageCommandParser mempty) ["delete", "weekly", "--yes"]) of
          Nothing -> assertFailure "delete --yes should parse"
          Just (PageDelete PageDeleteOpts {pageId, yes}) -> (pageId, yes) @?= ("weekly", True)
          Just other -> assertFailure (show other),
      testCase "delete requires an explicit target" $
        case getParseResult (execParserPure defaultPrefs (info pageCommandParser mempty) ["delete", "--yes"]) of
          Nothing -> pure ()
          Just _ -> assertFailure "delete must require a target",
      getCase "no flags is human output" [] Human False,
      getCase "--json alone keeps the page JSON view" ["--json"] Json False,
      getCase "--markdown alone is markdown text" ["--markdown"] Markdown False,
      getCase "--markdown --json is markdown as JSON" ["--markdown", "--json"] MarkdownJson False,
      getCase "--json --markdown is markdown as JSON" ["--json", "--markdown"] MarkdownJson False,
      getCase "--markdown --strict sets strict" ["--markdown", "--strict"] Markdown True,
      getCase "--strict --markdown --json sets strict" ["--strict", "--markdown", "--json"] MarkdownJson True
    ]

getCase :: String -> [String] -> OutputFormat -> Bool -> TestTree
getCase name flags expectedFormat expectedStrict =
  testCase name $
    case getParseResult (execParserPure defaultPrefs (info pageCommandParser mempty) ("get" : "p" : flags)) of
      Just (PageGet PageGetOpts {outputFormat, strict}) -> do
        outputFormat @?= expectedFormat
        strict @?= expectedStrict
      Just other -> assertFailure ("expected PageGet, got " <> show other)
      Nothing -> assertFailure ("failed to parse " <> show flags)
