module NotionCli.RichText (
    extractPlainText,
    extractTitle,
    extractPageTitleFromProps,
    mkPlainRichText,
) where

import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.PropertyValue (PropertyValue (..))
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

{- | Extract the title text from a page's property map. Returns "(untitled)"
if no title property is present or its value is empty.
-}
extractPageTitleFromProps :: Map Text PropertyValue -> Text
extractPageTitleFromProps props =
    case filter isTitleProp (Map.elems props) of
        (TitleValue _ rts : _) ->
            let t = extractPlainText rts
             in if Text.null t then "(untitled)" else t
        _ -> "(untitled)"
  where
    isTitleProp (TitleValue _ _) = True
    isTitleProp _ = False

mkPlainRichText :: Text -> RichText
mkPlainRichText t =
    RichText
        { plainText = t
        , href = Nothing
        , annotations = defaultAnnotations
        , type_ = "text"
        , content = TextContentWrapper TextContent{content = t, link = Nothing}
        }
