module NotionCli.Commands.Block.Print (
    printBlock,
    printBlockJson,
    printBlockChildren,
    printBlockChildrenJson,
    printCreatedBlocks,
    printCreatedBlocksJson,
    printDeletedBlock,
    printDeletedBlockJson,
) where

import Control.Monad (unless)
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Time.Clock.POSIX (POSIXTime, posixSecondsToUTCTime)
import Data.Time.Format (defaultTimeLocale, formatTime)
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent (..), FileSource (..), blockContentType)
import Notion.V1.Blocks (BlockObject (..))
import Notion.V1.Common (ExternalFile (..), File (..), UUID (..))
import Notion.V1.RichText (RichText (..))
import NotionCli.Pretty (bold, dim)

printBlock :: BlockObject -> IO ()
printBlock BlockObject{id = UUID bid, type_, content, hasChildren, createdTime, lastEditedTime} = do
    Text.putStrLn $ bold type_ <> "  " <> dim bid
    let body = renderBlockContent content
    unless (Text.null body) $ Text.putStrLn $ "  " <> body
    Text.putStrLn $ dim $ "  has_children: " <> if hasChildren then "yes" else "no"
    Text.putStrLn $ dim $ "  created: " <> formatTimestamp createdTime <> "  edited: " <> formatTimestamp lastEditedTime

printBlockJson :: BlockObject -> IO ()
printBlockJson block =
    LBS.putStrLn $ Aeson.Pretty.encodePretty $ Aeson.toJSON block

printBlockChildren :: Vector BlockObject -> IO ()
printBlockChildren blocks
    | Vector.null blocks = Text.putStrLn "No child blocks found."
    | otherwise = Vector.forM_ blocks printChildSummary

printChildSummary :: BlockObject -> IO ()
printChildSummary BlockObject{id = UUID bid, content} = do
    let typeName = blockContentType content
        summary = Text.take 80 (renderBlockContent content)
        line = dim bid <> "  " <> bold typeName <> if Text.null summary then "" else "  " <> summary
    Text.putStrLn line

printBlockChildrenJson :: Vector BlockObject -> IO ()
printBlockChildrenJson blocks =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Aeson.object
                [ ("blocks", Aeson.toJSON blocks)
                ]

printCreatedBlocks :: Vector BlockObject -> IO ()
printCreatedBlocks blocks =
    Vector.forM_ blocks $ \BlockObject{id = UUID bid, content} -> do
        let typeName = blockContentType content
        Text.putStrLn $ "Created " <> typeName <> " block: " <> bid

printCreatedBlocksJson :: Vector BlockObject -> IO ()
printCreatedBlocksJson blocks =
    LBS.putStrLn $ Aeson.Pretty.encodePretty $ Aeson.toJSON blocks

printDeletedBlock :: BlockObject -> IO ()
printDeletedBlock BlockObject{id = UUID bid, content} = do
    let typeName = blockContentType content
    Text.putStrLn $ "Deleted " <> typeName <> " block: " <> bid

printDeletedBlockJson :: BlockObject -> IO ()
printDeletedBlockJson block =
    LBS.putStrLn $ Aeson.Pretty.encodePretty $ Aeson.toJSON block

-- Internal helpers

renderBlockContent :: BlockContent -> Text
renderBlockContent = \case
    ParagraphBlock{richText} -> extractText richText
    Heading1Block{richText} -> extractText richText
    Heading2Block{richText} -> extractText richText
    Heading3Block{richText} -> extractText richText
    BulletedListItemBlock{richText} -> extractText richText
    NumberedListItemBlock{richText} -> extractText richText
    ToDoBlock{richText, checked} -> (if checked then "[x] " else "[ ] ") <> extractText richText
    ToggleBlock{richText} -> extractText richText
    QuoteBlock{richText} -> extractText richText
    CalloutBlock{richText} -> extractText richText
    CodeBlock{richText} -> extractText richText
    EquationBlock{expression} -> expression
    BookmarkBlock{url} -> url
    ImageBlock{imageSource} -> "[image] " <> extractFileSourceUrl imageSource
    VideoBlock{videoSource} -> "[video] " <> extractFileSourceUrl videoSource
    AudioBlock{audioSource} -> "[audio] " <> extractFileSourceUrl audioSource
    FileBlock{fileSource} -> "[file] " <> extractFileSourceUrl fileSource
    PdfBlock{pdfSource} -> "[pdf] " <> extractFileSourceUrl pdfSource
    EmbedBlock{url} -> url
    DividerBlock -> "---"
    ChildPageBlock{title} -> title
    ChildDatabaseBlock{title} -> title
    _ -> ""

extractFileSourceUrl :: FileSource -> Text
extractFileSourceUrl = \case
    ExternalSource ExternalFile{url} -> url
    NotionSource File{url} -> url
    _ -> "?"

extractText :: Vector RichText -> Text
extractText = Text.concat . Vector.toList . fmap plainText

formatTimestamp :: POSIXTime -> Text
formatTimestamp t = Text.pack $ formatTime defaultTimeLocale "%Y-%m-%d %H:%M" (posixSecondsToUTCTime t)
