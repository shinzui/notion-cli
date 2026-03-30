module NotionCli.Url (
    looksLikeNotionUrl,
    extractIdFromUrl,
) where

import Data.Text qualified as Text
import NotionCli.Prelude

{- | Does this string look like a Notion URL?

Recognises both @notion.so@ and @*.notion.site@ hosts, with or without @www.@.
-}
looksLikeNotionUrl :: Text -> Bool
looksLikeNotionUrl t =
    any (`Text.isPrefixOf` t) notionPrefixes
        || isNotionSiteUrl t

-- | Known notion.so URL prefixes.
notionPrefixes :: [Text]
notionPrefixes =
    [ "https://www.notion.so/"
    , "https://notion.so/"
    ]

-- | Detect @https://<workspace>.notion.site/@ URLs (published pages).
isNotionSiteUrl :: Text -> Bool
isNotionSiteUrl t =
    "https://" `Text.isPrefixOf` t
        && ".notion.site/" `Text.isInfixOf` t

{- | Extract a 32-hex-character Notion resource ID from a share URL.

Handles all standard Notion URL formats:

* @https://www.notion.so/<workspace>/<Title-Slug>-<32-hex-id>?query=params@
* @https://www.notion.so/<workspace>/<32-hex-id>@
* @https://www.notion.so/<32-hex-id>@
* @https://notion.so/...@ (without www)
* @https://<workspace>.notion.site/<slug>-<32-hex-id>@
* Database view URLs with @?v=<view-id>@
* Block links with @#<block-id>@ fragment

Returns 'Nothing' when the URL does not contain a valid 32-hex ID.
-}
extractIdFromUrl :: Text -> Maybe Text
extractIdFromUrl url =
    let
        -- 1. Strip fragment (#block-id)
        withoutFragment = Text.takeWhile (/= '#') url
        -- 2. Strip query parameters
        withoutQuery = Text.takeWhile (/= '?') withoutFragment
        -- 3. Strip trailing slash
        stripped = Text.dropWhileEnd (== '/') withoutQuery
        -- 4. Take the last path segment
        lastSegment = snd $ Text.breakOnEnd "/" stripped
        -- 5. Extract last 32 characters
        candidate = Text.takeEnd 32 lastSegment
     in
        if Text.length candidate == 32 && Text.all isHexChar candidate
            then Just candidate
            else Nothing

isHexChar :: Char -> Bool
isHexChar c = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')
