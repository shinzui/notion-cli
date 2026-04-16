module NotionCli.Commands.Browse.Url (
    buildNotionUrl,
) where

import Data.Text qualified as Text
import NotionCli.Prelude

-- Build a Notion deep-link for any resource UUID (page or database).
-- Notion routes by ID, so the same URL form works for both.
buildNotionUrl :: Text -> Text
buildNotionUrl uuid =
    "notion://www.notion.so/" <> Text.filter (/= '-') uuid
