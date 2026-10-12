module NotionCli.Commands.Block.Request (buildBlockContent, buildBlockContentWithUpload, updateBlockContent, validateMarkdownType) where

import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent (..), CodeLanguage (..), FileSource (..), blockContentType, bookmarkBlock, bulletedListItemBlock, calloutBlock, codeBlock, dividerBlock, equationBlock, headingBlock, mkRichText, numberedListItemBlock, paragraphBlock, quoteBlock, toDoBlock, toggleBlock)
import Notion.V1.Common (ExternalFile (..), UUID (..))
import Notion.V1.RichText (RichText)
import NotionCli.CodeLanguage (parseCodeLanguage)
import NotionCli.Markdown.ToBlocks (markdownToRichText)

validateMarkdownType :: Bool -> Text -> Either Text ()
validateMarkdownType False _ = Right ()
validateMarkdownType True typeName
  | typeName `elem` ["paragraph", "heading1", "heading2", "heading3", "heading_1", "heading_2", "heading_3", "bulleted_list_item", "numbered_list_item", "to_do", "toggle", "quote", "callout"] = Right ()
  | otherwise = Left ("--markdown is not supported for block type '" <> typeName <> "'. Use it only for inline block text.")

richTextBuilder :: Bool -> Text -> Either Text (Vector RichText)
richTextBuilder True = markdownToRichText
richTextBuilder False = Right . mkRichText

-- | Build a BlockContent from a type name and options.
buildBlockContent :: Bool -> Text -> Maybe Text -> Maybe Text -> Bool -> Maybe Text -> Maybe Text -> Maybe Text -> Either Text BlockContent
buildBlockContent markdownInput typeName mBody mLang isChecked mUrl mCaption mFileName = do
  validateMarkdownType markdownInput typeName
  build
  where
    build = case typeName of
      "paragraph" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . paragraphBlock
      "heading1" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . headingBlock 1
      "heading2" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . headingBlock 2
      "heading3" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . headingBlock 3
      "bulleted_list_item" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . bulletedListItemBlock
      "numbered_list_item" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . numberedListItemBlock
      "to_do" -> do
        t <- requireText mBody
        rt <- richTextBuilder markdownInput t
        Right $ toDoBlock rt isChecked
      "toggle" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . toggleBlock
      "quote" -> requireText mBody >>= richTextBuilder markdownInput >>= Right . quoteBlock
      "callout" -> do
        t <- requireText mBody
        rt <- richTextBuilder markdownInput t
        Right $ calloutBlock rt Nothing
      "code" -> do
        t <- requireText mBody
        let lang = maybe PlainText parseCodeLanguage mLang
        Right $ codeBlock (mkRichText t) lang
      "divider" -> Right dividerBlock
      "bookmark" -> requireText mBody >>= Right . bookmarkBlock
      "equation" -> requireText mBody >>= Right . equationBlock
      "image" -> do
        u <- requireUrl mUrl
        Right $ ImageBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
      "video" -> do
        u <- requireUrl mUrl
        Right $ VideoBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
      "audio" -> do
        u <- requireUrl mUrl
        Right $ AudioBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
      "file" -> do
        u <- requireUrl mUrl
        Right $ FileBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption) mFileName
      "pdf" -> do
        u <- requireUrl mUrl
        Right $ PdfBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
      _ ->
        Left $
          "Unknown block type: "
            <> typeName
            <> ". Supported types: paragraph, heading1, heading2, heading3, bulleted_list_item, numbered_list_item, to_do, toggle, quote, callout, code, divider, bookmark, equation, image, video, audio, file, pdf"

-- | Build a media BlockContent from an uploaded file's UUID.
buildBlockContentWithUpload :: Text -> UUID -> Maybe Text -> Maybe Text -> Either Text BlockContent
buildBlockContentWithUpload typeName uploadId mCaption mFileName = case typeName of
  "image" -> Right $ ImageBlock (FileUploadSource uploadId) (mkCaption mCaption)
  "video" -> Right $ VideoBlock (FileUploadSource uploadId) (mkCaption mCaption)
  "audio" -> Right $ AudioBlock (FileUploadSource uploadId) (mkCaption mCaption)
  "file" -> Right $ FileBlock (FileUploadSource uploadId) (mkCaption mCaption) mFileName
  "pdf" -> Right $ PdfBlock (FileUploadSource uploadId) (mkCaption mCaption)
  _ -> Left $ "The --file flag is only supported for media block types: image, video, audio, file, pdf"

-- | Require a URL for media blocks.
requireUrl :: Maybe Text -> Either Text Text
requireUrl (Just u) | not (Text.null u) = Right u
requireUrl _ = Left "A --url is required for media block types (image, video, audio, file, pdf)."

-- | Build a caption vector from optional text.
mkCaption :: Maybe Text -> Vector RichText
mkCaption Nothing = Vector.empty
mkCaption (Just t)
  | Text.null t = Vector.empty
  | otherwise = mkRichText t

-- | Require non-empty text content.
requireText :: Maybe Text -> Either Text Text
requireText (Just t) | not (Text.null t) = Right t
requireText _ = Left "Content text is required for this block type. Pass text as an argument or use --stdin."

-- | Update a block's content, preserving its type.
updateBlockContent :: Bool -> BlockContent -> Maybe Text -> Maybe Bool -> Either Text BlockContent
updateBlockContent markdownInput current mBody mChecked = do
  validateMarkdownType markdownInput (blockContentType current)
  update
  where
    update = case current of
      ParagraphBlock {color, paragraphIcon, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ ParagraphBlock {richText = rt, color, paragraphIcon, children}
      Heading1Block {color, isToggleable, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ Heading1Block {richText = rt, color, isToggleable, children}
      Heading2Block {color, isToggleable, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ Heading2Block {richText = rt, color, isToggleable, children}
      Heading3Block {color, isToggleable, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ Heading3Block {richText = rt, color, isToggleable, children}
      BulletedListItemBlock {color, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ BulletedListItemBlock {richText = rt, color, children}
      NumberedListItemBlock {color, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ NumberedListItemBlock {richText = rt, color, listFormat = Nothing, listStartIndex = Nothing, children}
      ToDoBlock {richText = oldRt, color, checked = oldChecked, children} -> do
        rt <- case mBody of
          Just t | not (Text.null t) -> richTextBuilder markdownInput t
          _ -> Right oldRt
        let checkedVal = case mChecked of
              Just c -> c
              Nothing -> oldChecked
        Right $ ToDoBlock {richText = rt, color, checked = checkedVal, children}
      ToggleBlock {color, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ ToggleBlock {richText = rt, color, children}
      QuoteBlock {color, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ QuoteBlock {richText = rt, color, children}
      CalloutBlock {color, calloutIcon, children} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ CalloutBlock {richText = rt, color, calloutIcon, children}
      CodeBlock {caption, language} -> do
        rt <- requireNewRichText (richTextBuilder markdownInput) mBody
        Right $ CodeBlock {richText = rt, caption, language}
      _ ->
        Left $ "Cannot update block type '" <> blockContentType current <> "'. Only text-bearing block types can be updated."

-- | Get new rich text, or fail if no text provided.
requireNewRichText :: (Text -> Either Text (Vector RichText)) -> Maybe Text -> Either Text (Vector RichText)
requireNewRichText builder (Just t) | not (Text.null t) = builder t
requireNewRichText _ _ = Left "Content text is required to update this block type. Pass text as an argument or use --stdin."
