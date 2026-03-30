module NotionCli.Commands.Page.Print (
    printPage,
    printPageJson,
) where

import Data.Aeson (Value (..))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Blocks (BlockObject (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.PropertyValue (PropertyValue (..))
import Notion.V1.RichText (RichText (..))
import NotionCli.Pretty (bold, dim)

printPage :: PageObject -> Vector BlockObject -> IO ()
printPage PageObject{properties, url} blocks = do
    Text.putStrLn $ bold (extractTitle properties)
    Text.putStrLn $ dim url
    Text.putStrLn ""
    Vector.forM_ blocks $ \block -> do
        let rendered = renderBlock block
        if Text.null rendered
            then pure ()
            else Text.putStrLn rendered

printPageJson :: PageObject -> Vector BlockObject -> IO ()
printPageJson page blocks =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Aeson.object
                [ ("page", Aeson.toJSON page)
                , ("blocks", Aeson.toJSON blocks)
                ]

-- | Extract the page title from properties.
extractTitle :: Map.Map Text PropertyValue -> Text
extractTitle props =
    case filter isTitleProp (Map.elems props) of
        (TitleValue _ richTexts : _) ->
            let title = richTextsToPlainText richTexts
             in if Text.null title then "(untitled)" else title
        _ -> "(untitled)"
  where
    isTitleProp (TitleValue _ _) = True
    isTitleProp _ = False

-- | Concatenate plain text from a vector of RichText values.
richTextsToPlainText :: Vector RichText -> Text
richTextsToPlainText = Text.concat . Vector.toList . fmap plainText

renderBlock :: BlockObject -> Text
renderBlock BlockObject{type_, content} = case type_ of
    "paragraph" -> extractBlockText content
    "heading_1" -> "\n" <> bold (extractBlockText content)
    "heading_2" -> "\n" <> bold (extractBlockText content)
    "heading_3" -> "\n" <> bold (extractBlockText content)
    "bulleted_list_item" -> "  * " <> extractBlockText content
    "numbered_list_item" -> "  1. " <> extractBlockText content
    "to_do" -> "  " <> todoCheckbox content <> " " <> extractBlockText content
    "code" -> renderCodeBlock content
    "quote" -> "  > " <> extractBlockText content
    "callout" -> renderCallout content
    "divider" -> "────────────────────────"
    "image" -> "[Image: " <> extractImageUrl content <> "]"
    other -> "[" <> other <> " block]"

extractBlockText :: Value -> Text
extractBlockText (Object obj) = case KeyMap.lookup "rich_text" obj of
    Just richTextArray -> extractRichTextArray richTextArray
    _ -> ""
extractBlockText _ = ""

extractRichTextArray :: Value -> Text
extractRichTextArray (Array arr) =
    Text.concat $ Vector.toList $ Vector.mapMaybe getPlainText arr
extractRichTextArray _ = ""

getPlainText :: Value -> Maybe Text
getPlainText (Object obj) = case KeyMap.lookup "plain_text" obj of
    Just (String t) -> Just t
    _ -> Nothing
getPlainText _ = Nothing

todoCheckbox :: Value -> Text
todoCheckbox (Object obj) = case KeyMap.lookup "checked" obj of
    Just (Aeson.Bool True) -> "[x]"
    _ -> "[ ]"
todoCheckbox _ = "[ ]"

renderCodeBlock :: Value -> Text
renderCodeBlock (Object obj) =
    let lang = case KeyMap.lookup "language" obj of
            Just (String l) -> " (" <> l <> ")"
            _ -> ""
        code = extractBlockText (Object obj)
        indented = Text.unlines $ map ("    " <>) (Text.lines code)
     in "  Code" <> lang <> ":\n" <> indented
renderCodeBlock _ = ""

renderCallout :: Value -> Text
renderCallout (Object obj) =
    let icon = case KeyMap.lookup "icon" obj of
            Just (Object iconObj) -> case KeyMap.lookup "emoji" iconObj of
                Just (String emoji) -> emoji <> " "
                _ -> ""
            _ -> ""
     in icon <> extractBlockText (Object obj)
renderCallout _ = ""

extractImageUrl :: Value -> Text
extractImageUrl (Object obj) =
    case KeyMap.lookup "file" obj of
        Just (Object fileObj) -> case KeyMap.lookup "url" fileObj of
            Just (String u) -> u
            _ -> "?"
        _ -> case KeyMap.lookup "external" obj of
            Just (Object extObj) -> case KeyMap.lookup "url" extObj of
                Just (String u) -> u
                _ -> "?"
            _ -> "?"
extractImageUrl _ = "?"
