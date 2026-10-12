module NotionCli.Error
  ( formatNotionError,
    withNotionErrorBoundary,
  )
where

import Control.Exception (catch)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as TextIO
import Notion.V1.Error (NotionError (..), apiErrorCodeText)
import System.Exit (exitFailure)
import System.IO (stderr)

withNotionErrorBoundary :: IO () -> IO ()
withNotionErrorBoundary action =
  action `catch` \(err :: NotionError) -> do
    TextIO.hPutStrLn stderr ("Error: " <> formatNotionError err)
    exitFailure

formatNotionError :: NotionError -> Text
formatNotionError NotionError {code, message, requestId} =
  Text.map singleLine $
    "ntn: "
      <> apiErrorCodeText code
      <> ": "
      <> message
      <> maybe "" (\rid -> " (request id: " <> rid <> ")") requestId
  where
    singleLine '\r' = ' '
    singleLine '\n' = ' '
    singleLine c = c
