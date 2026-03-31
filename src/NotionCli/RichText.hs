module NotionCli.RichText (
    extractPlainText,
    extractTitle,
    mkPlainRichText,
) where

import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.RichText (RichText (..), RichTextContent (..), TextContent (..), defaultAnnotations)

-- | Extract plain text from a vector of RichText segments.
extractPlainText :: Vector RichText -> Text
extractPlainText = Text.concat . Vector.toList . fmap plainText

-- | Extract a title from a vector of RichText, returning "(untitled)" if empty.
extractTitle :: Vector RichText -> Text
extractTitle rts
    | Vector.null rts = "(untitled)"
    | otherwise =
        let t = extractPlainText rts
         in if Text.null t then "(untitled)" else t

mkPlainRichText :: Text -> RichText
mkPlainRichText t =
    RichText
        { plainText = t
        , href = Nothing
        , annotations = defaultAnnotations
        , type_ = "text"
        , content = TextContentWrapper TextContent{content = t, link = Nothing}
        }
