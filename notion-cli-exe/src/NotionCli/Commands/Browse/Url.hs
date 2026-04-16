module NotionCli.Commands.Browse.Url (
    buildPageUrl,
) where

import Data.Text qualified as Text
import NotionCli.Prelude

buildPageUrl :: Text -> Text
buildPageUrl uuid =
    "notion://www.notion.so/" <> Text.filter (/= '-') uuid
