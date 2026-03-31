module NotionCli.Commands.Page.Links (
    PageLink (..),
    extractLinks,
    printLinks,
    printLinksJson,
) where

import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent (..), FileSource (..), blockContentType)
import Notion.V1.Blocks (BlockObject (..))
import Notion.V1.Common (ExternalFile (..), File (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.PropertyValue (PropertyValue (..))
import Notion.V1.RichText (RichText (..))
import NotionCli.Pretty (bold, dim)

data PageLink = PageLink
    { url :: Text
    , source :: Text
    , anchorText :: Maybe Text
    }
    deriving stock (Show)

extractLinks :: PageObject -> Vector BlockObject -> [PageLink]
extractLinks PageObject{properties} blocks =
    propertyLinks ++ blockLinks
  where
    propertyLinks = concatMap extractPropertyLinks (Map.elems properties)
    blockLinks = concatMap extractBlockLinks (Vector.toList blocks)

extractPropertyLinks :: PropertyValue -> [PageLink]
extractPropertyLinks = \case
    UrlValue _ (Just u) -> [PageLink{url = u, source = "property", anchorText = Nothing}]
    RichTextValue _ rts -> extractRichTextLinks "property" rts
    TitleValue _ rts -> extractRichTextLinks "property" rts
    _ -> []

extractBlockLinks :: BlockObject -> [PageLink]
extractBlockLinks BlockObject{content} =
    let src = blockContentType content
     in case content of
            -- Rich-text-bearing blocks
            ParagraphBlock{richText} -> extractRichTextLinks src richText
            Heading1Block{richText} -> extractRichTextLinks src richText
            Heading2Block{richText} -> extractRichTextLinks src richText
            Heading3Block{richText} -> extractRichTextLinks src richText
            BulletedListItemBlock{richText} -> extractRichTextLinks src richText
            NumberedListItemBlock{richText} -> extractRichTextLinks src richText
            ToDoBlock{richText} -> extractRichTextLinks src richText
            ToggleBlock{richText} -> extractRichTextLinks src richText
            QuoteBlock{richText} -> extractRichTextLinks src richText
            CalloutBlock{richText} -> extractRichTextLinks src richText
            CodeBlock{richText} -> extractRichTextLinks src richText
            -- URL-bearing blocks
            BookmarkBlock{url, caption} ->
                PageLink{url, source = src, anchorText = richTextToAnchor caption}
                    : extractRichTextLinks src caption
            EmbedBlock{url} -> [PageLink{url, source = src, anchorText = Nothing}]
            LinkPreviewBlock{url} -> [PageLink{url, source = src, anchorText = Nothing}]
            -- Media blocks
            ImageBlock{imageSource} -> fileSourceLink src imageSource
            VideoBlock{videoSource} -> fileSourceLink src videoSource
            AudioBlock{audioSource} -> fileSourceLink src audioSource
            FileBlock{fileSource} -> fileSourceLink src fileSource
            PdfBlock{pdfSource} -> fileSourceLink src pdfSource
            -- Table rows
            TableRowBlock{cells} ->
                concatMap (extractRichTextLinks src) (Vector.toList cells)
            -- Non-link-bearing blocks
            _ -> []

extractRichTextLinks :: Text -> Vector RichText -> [PageLink]
extractRichTextLinks source rts =
    [ PageLink{url, source, anchorText = Just (plainText rt)}
    | rt <- Vector.toList rts
    , Just url <- [href rt]
    ]

fileSourceLink :: Text -> FileSource -> [PageLink]
fileSourceLink source = \case
    ExternalSource ExternalFile{url} -> [PageLink{url, source, anchorText = Nothing}]
    NotionSource File{url} -> [PageLink{url, source, anchorText = Nothing}]
    FileUploadSource _ -> []

richTextToAnchor :: Vector RichText -> Maybe Text
richTextToAnchor rts
    | Vector.null rts = Nothing
    | otherwise =
        let t = Text.concat (Vector.toList (fmap plainText rts))
         in if Text.null t then Nothing else Just t

printLinks :: Text -> [PageLink] -> IO ()
printLinks title links = do
    Text.putStrLn $ bold ("Links in \"" <> title <> "\"")
    Text.putStrLn ""
    case dedup links of
        [] -> Text.putStrLn $ dim "No links found."
        deduplicated -> mapM_ printLink deduplicated
  where
    printLink PageLink{url, source} =
        Text.putStrLn $ padRight 16 source <> url

    padRight n t
        | Text.length t >= n = t <> " "
        | otherwise = t <> Text.replicate (n - Text.length t) " "

dedup :: [PageLink] -> [PageLink]
dedup = go Set.empty
  where
    go :: Set Text -> [PageLink] -> [PageLink]
    go _ [] = []
    go seen (link@PageLink{url = u} : rest)
        | Set.member u seen = go seen rest
        | otherwise = link : go (Set.insert u seen) rest

printLinksJson :: [PageLink] -> IO ()
printLinksJson links =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            map toJsonValue links
  where
    toJsonValue PageLink{url, source, anchorText} =
        Aeson.object
            [ ("url", Aeson.toJSON url)
            , ("source", Aeson.toJSON source)
            , ("text", Aeson.toJSON anchorText)
            ]
