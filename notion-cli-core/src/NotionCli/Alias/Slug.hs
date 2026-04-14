module NotionCli.Alias.Slug (
    toSlug,
) where

import Data.Char (isAlphaNum, toLower)
import Data.Text (Text)
import Data.Text qualified as Text

{- | Convert a text string to a URL-friendly slug suitable for use as an alias key.
Lowercases, replaces non-alphanumeric characters with hyphens,
collapses consecutive hyphens, and trims leading/trailing hyphens.
-}
toSlug :: Text -> Text
toSlug t =
    let lowered = Text.map toLower t
        replaced = Text.map (\c -> if isAlphaNum c || c == '-' then c else '-') lowered
        collapsed = collapseHyphens replaced
        trimmed = Text.dropWhile (== '-') $ Text.dropWhileEnd (== '-') collapsed
     in if Text.null trimmed then "untitled" else trimmed

collapseHyphens :: Text -> Text
collapseHyphens = Text.intercalate "-" . filter (not . Text.null) . Text.splitOn "-"
