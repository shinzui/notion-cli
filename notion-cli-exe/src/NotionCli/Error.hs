module NotionCli.Error
  ( formatNotionError,
  )
where

import Data.Text (Text)
import Notion.V1.Error (NotionError (..), apiErrorCodeText)

formatNotionError :: NotionError -> Text
formatNotionError NotionError {code, message, requestId} =
  "ntn: "
    <> apiErrorCodeText code
    <> ": "
    <> message
    <> maybe "" (\rid -> " (request id: " <> rid <> ")") requestId
