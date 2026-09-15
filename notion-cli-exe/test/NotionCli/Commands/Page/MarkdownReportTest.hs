module NotionCli.Commands.Page.MarkdownReportTest
  ( tests,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Text (Text)
import Data.Text.Encoding qualified as TextEncoding
import Data.Vector qualified as Vector
import Notion.V1.Common (ObjectType (..), UUID (..))
import Notion.V1.Pages (PageMarkdown (..))
import NotionCli.Commands.Page.MarkdownReport
import System.Exit (ExitCode (..))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "Page.MarkdownReport"
    [ testCase "complete response, text mode" $
        buildMarkdownReport MarkdownText False complete
          @?= MarkdownReport {stdoutBytes = markdownBytes, stderrLines = [], exitCode = ExitSuccess},
      testCase "complete response, strict exits 0 without warnings" $ do
        let report = buildMarkdownReport MarkdownText True complete
        stderrLines report @?= []
        exitCode report @?= ExitSuccess,
      testCase "truncated response warns and strict exits 3" $ do
        let pm = fixture True []
            loose = buildMarkdownReport MarkdownText False pm
        stderrLines loose @?= [truncationLine]
        stdoutBytes loose @?= markdownBytes
        exitCode loose @?= ExitSuccess
        exitCode (buildMarkdownReport MarkdownText True pm) @?= ExitFailure 3,
      testCase "unknown blocks warn per block and strict exits 3" $ do
        let pm = fixture False ["b-1", "b-2"]
            loose = buildMarkdownReport MarkdownText False pm
        stderrLines loose
          @?= [ "warning: Notion could not render 2 block(s) on page page-1; their content is missing from the output:",
                "warning:   unknown block b-1",
                "warning:   unknown block b-2"
              ]
        stdoutBytes loose @?= markdownBytes
        exitCode loose @?= ExitSuccess
        exitCode (buildMarkdownReport MarkdownText True pm) @?= ExitFailure 3,
      testCase "truncated and unknown blocks: truncation line first" $ do
        let report = buildMarkdownReport MarkdownText True (fixture True ["b-1"])
        stderrLines report
          @?= [ truncationLine,
                "warning: Notion could not render 1 block(s) on page page-1; their content is missing from the output:",
                "warning:   unknown block b-1"
              ]
        exitCode report @?= ExitFailure 3,
      testCase "JSON mode prints id, markdown, truncated and unknown_block_ids" $ do
        let report = buildMarkdownReport MarkdownAsJson False (fixture True ["b-1"])
        Aeson.decode (stdoutBytes report)
          @?= Just (expectedJson True ["b-1"])
        stderrLines report @?= incompleteWarnings (fixture True ["b-1"])
        length (stderrLines report) @?= 3
        exitCode report @?= ExitSuccess,
      testCase "JSON mode keeps an empty unknown_block_ids for a complete response" $ do
        let report = buildMarkdownReport MarkdownAsJson True complete
        Aeson.decode (stdoutBytes report) @?= Just (expectedJson False [])
        stderrLines report @?= []
        exitCode report @?= ExitSuccess,
      testCase "JSON mode, strict and incomplete: exits 3 with full output" $ do
        let report = buildMarkdownReport MarkdownAsJson True (fixture False ["b-1"])
        Aeson.decode (stdoutBytes report) @?= Just (expectedJson False ["b-1"])
        exitCode report @?= ExitFailure 3
    ]

sampleMarkdown :: Text
sampleMarkdown = "# Title\n\nこんにちは\n"

markdownBytes :: LBS.ByteString
markdownBytes = LBS.fromStrict (TextEncoding.encodeUtf8 sampleMarkdown)

truncationLine :: Text
truncationLine = "warning: Notion truncated the markdown for page page-1; the output is incomplete."

complete :: PageMarkdown
complete = fixture False []

fixture :: Bool -> [Text] -> PageMarkdown
fixture isTruncated unknown =
  PageMarkdown
    { object = PageMarkdownObjectType,
      id = UUID "page-1",
      markdown = sampleMarkdown,
      truncated = isTruncated,
      unknownBlockIds = Vector.fromList (map UUID unknown)
    }

expectedJson :: Bool -> [Text] -> Aeson.Value
expectedJson isTruncated unknown =
  Aeson.object
    [ "id" .= ("page-1" :: Text),
      "markdown" .= sampleMarkdown,
      "truncated" .= isTruncated,
      "unknown_block_ids" .= unknown
    ]
