module NotionCli.Url
  ( looksLikeNotionUrl,
    extractIdFromUrl,
    normalizeUUID,
  )
where

import Data.Text qualified as Text
import NotionCli.Prelude

-- | Validate a compact or 8-4-4-4-12 UUID and return lowercase hyphenated text.
normalizeUUID :: Text -> Either Text Text
normalizeUUID raw
  | Text.length raw == 32 && Text.all isHexChar raw = Right (hyphenate raw)
  | map Text.length groups == [8, 4, 4, 4, 12]
      && all (Text.all isHexChar) groups =
      Right (Text.toLower raw)
  | otherwise = Left "Expected a UUID with 32 hexadecimal digits or the 8-4-4-4-12 form."
  where
    groups = Text.splitOn "-" raw
    hyphenate t =
      Text.toLower $
        Text.intercalate
          "-"
          [ Text.take 8 t,
            Text.take 4 (Text.drop 8 t),
            Text.take 4 (Text.drop 12 t),
            Text.take 4 (Text.drop 16 t),
            Text.drop 20 t
          ]

-- | Does this string look like a Notion URL?
--
-- Recognises @notion.so@, @app.notion.com@ and @*.notion.site@ hosts.
looksLikeNotionUrl :: Text -> Bool
looksLikeNotionUrl t =
  any (`Text.isPrefixOf` t) notionPrefixes
    || isNotionSiteUrl t

-- | Known Notion application URL prefixes.
notionPrefixes :: [Text]
notionPrefixes =
  [ "https://www.notion.so/",
    "https://notion.so/",
    "https://app.notion.com/"
  ]

-- | Detect @https://<workspace>.notion.site/@ URLs (published pages).
isNotionSiteUrl :: Text -> Bool
isNotionSiteUrl t =
  "https://" `Text.isPrefixOf` t
    && ".notion.site/" `Text.isInfixOf` t

-- | Extract a 32-hex-character Notion resource ID from a share URL.
--
-- Handles all standard Notion URL formats:
--
-- * @https://www.notion.so/<workspace>/<Title-Slug>-<32-hex-id>?query=params@
-- * @https://www.notion.so/<workspace>/<32-hex-id>@
-- * @https://www.notion.so/<32-hex-id>@
-- * @https://notion.so/...@ (without www)
-- * @https://app.notion.com/p/<workspace>/<slug>-<32-hex-id>@
-- * @https://<workspace>.notion.site/<slug>-<32-hex-id>@
-- * Database view URLs with @?v=<view-id>@
-- * Block links with @#<block-id>@ fragment
--
-- Returns 'Nothing' when the URL does not contain a valid 32-hex ID.
extractIdFromUrl :: Text -> Maybe Text
extractIdFromUrl url =
  let -- 1. Strip fragment (#block-id)
      withoutFragment = Text.takeWhile (/= '#') url
      -- 2. Strip query parameters
      withoutQuery = Text.takeWhile (/= '?') withoutFragment
      -- 3. Strip trailing slash
      stripped = Text.dropWhileEnd (== '/') withoutQuery
      -- 4. Take the last path segment
      lastSegment = snd $ Text.breakOnEnd "/" stripped
      -- 5. Extract last 32 characters
      candidate = Text.takeEnd 32 lastSegment
   in if Text.length candidate == 32 && Text.all isHexChar candidate
        then Just candidate
        else Nothing

isHexChar :: Char -> Bool
isHexChar c = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')
