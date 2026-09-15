-- | Decides what @ntn page get --markdown@ writes and how it exits.
--
-- Notion's markdown endpoint can return less than the whole page: it sets
-- @truncated@ when the page is too large and lists @unknown_block_ids@ for
-- blocks it could not render. This module turns a 'PageMarkdown' response
-- into the exact stdout bytes, stderr warnings and exit code, so the
-- handler only performs the result and the rules stay unit-testable.
module NotionCli.Commands.Page.MarkdownReport
  ( MarkdownMode (..),
    MarkdownReport (..),
    isIncomplete,
    incompleteWarnings,
    markdownJson,
    buildMarkdownReport,
    incompleteExitCode,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty (encodePretty)
import Data.ByteString.Lazy qualified as LBS
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Encoding qualified as TextEncoding
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.Pages (PageMarkdown (..))
import System.Exit (ExitCode (..))

-- | How the markdown response should be written to stdout.
data MarkdownMode = MarkdownText | MarkdownAsJson
  deriving stock (Show, Eq)

-- | Everything the handler must do with a markdown response.
data MarkdownReport = MarkdownReport
  { stdoutBytes :: !LBS.ByteString,
    stderrLines :: ![Text],
    exitCode :: !ExitCode
  }
  deriving stock (Show, Eq)

-- | True when Notion left something out of the markdown.
isIncomplete :: PageMarkdown -> Bool
isIncomplete PageMarkdown {truncated, unknownBlockIds} =
  truncated || not (Vector.null unknownBlockIds)

-- | The @warning:@ lines describing an incomplete response; empty when complete.
incompleteWarnings :: PageMarkdown -> [Text]
incompleteWarnings PageMarkdown {id = UUID pageIdText, truncated, unknownBlockIds} =
  truncationLines <> unknownLines
  where
    truncationLines =
      [ "warning: Notion truncated the markdown for page " <> pageIdText <> "; the output is incomplete."
      | truncated
      ]
    unknownLines
      | Vector.null unknownBlockIds = []
      | otherwise =
          ( "warning: Notion could not render "
              <> Text.pack (show (Vector.length unknownBlockIds))
              <> " block(s) on page "
              <> pageIdText
              <> "; their content is missing from the output:"
          )
            : map (\(UUID blockId) -> "warning:   unknown block " <> blockId) (Vector.toList unknownBlockIds)

-- | The @--markdown --json@ object. Keys are spelled out here rather than
-- taken from the library's generic 'Aeson.ToJSON' so they stay stable.
markdownJson :: PageMarkdown -> Aeson.Value
markdownJson PageMarkdown {id = UUID pageIdText, markdown, truncated, unknownBlockIds} =
  Aeson.object
    [ "id" .= pageIdText,
      "markdown" .= markdown,
      "truncated" .= truncated,
      "unknown_block_ids" .= fmap (\(UUID t) -> t) unknownBlockIds
    ]

-- | Exit status for @--strict@ when the markdown is incomplete. Status 1
-- stays reserved for ordinary failures.
incompleteExitCode :: ExitCode
incompleteExitCode = ExitFailure 3

-- | Build the output for a markdown response. The 'Bool' is @--strict@.
buildMarkdownReport :: MarkdownMode -> Bool -> PageMarkdown -> MarkdownReport
buildMarkdownReport mode strict pm@PageMarkdown {markdown} =
  MarkdownReport
    { stdoutBytes = case mode of
        MarkdownText -> LBS.fromStrict (TextEncoding.encodeUtf8 markdown)
        MarkdownAsJson -> encodePretty (markdownJson pm) <> "\n",
      stderrLines = incompleteWarnings pm,
      exitCode = if strict && isIncomplete pm then incompleteExitCode else ExitSuccess
    }
