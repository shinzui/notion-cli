module NotionCli.Commands.Block.Handler (
    handleBlockCommand,
) where

import Control.Monad (unless)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text.IO
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.BlockContent (BlockContent (..), CodeLanguage (..), FileSource (..), blockContentType, bookmarkBlock, bulletedListItemBlock, calloutBlock, codeBlock, dividerBlock, equationBlock, headingBlock, mkRichText, numberedListItemBlock, quoteBlock, textBlock, toDoBlock, toggleBlock)
import Notion.V1.Blocks (AppendBlockChildren (..), BlockObject (..), Position (..))
import Notion.V1.Blocks qualified as Blocks
import Notion.V1.Common (ExternalFile (..), UUID (..))
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.RichText (RichText)
import NotionCli.Commands.Block.Print (printBlock, printBlockChildren, printBlockChildrenJson, printBlockJson, printCreatedBlocks, printCreatedBlocksJson, printDeletedBlock, printDeletedBlockJson)
import NotionCli.Commands.Block.Types (BlockAddOpts (..), BlockChildrenOpts (..), BlockCommand (..), BlockDeleteOpts (..), BlockGetOpts (..), BlockMoveOpts (..), BlockUpdateOpts (..))
import NotionCli.Config.Types (ResolvedConfig)
import NotionCli.FileUpload (uploadFile)
import NotionCli.Fzf (FzfConfig)
import NotionCli.MimeType (inferMimeType)
import NotionCli.Pagination (fetchAll)
import System.Directory (doesFileExist)
import System.Exit (exitFailure)
import System.FilePath (takeFileName)
import System.IO (hPutStrLn, stderr)

handleBlockCommand :: FzfConfig -> ResolvedConfig -> Methods -> BlockCommand -> IO ()
handleBlockCommand _fzfConfig _config methods = \case
    BlockGet BlockGetOpts{blockId, jsonOutput} -> do
        block <- retrieveBlock methods (UUID blockId)
        if jsonOutput
            then printBlockJson block
            else printBlock block
    BlockChildren BlockChildrenOpts{parentId, jsonOutput} -> do
        blocks <- fetchAll (\cursor -> listBlockChildren methods (UUID parentId) Nothing cursor)
        if jsonOutput
            then printBlockChildrenJson blocks
            else printBlockChildren blocks
    BlockAdd BlockAddOpts{parentId, blockType, contentText, useStdin, afterBlockId, insertAtStart, checked, language, urlSource, captionText, fileName = mFileName, filePath = mFilePath, jsonOutput} -> do
        body <- resolveContent useStdin contentText
        blockContent <- case (mFilePath, urlSource) of
            (Just path, Nothing) -> do
                exists <- doesFileExist path
                unless exists $ do
                    hPutStrLn stderr $ "Error: File not found: " <> path
                    exitFailure
                let fName = Text.pack (takeFileName path)
                    contentType = inferMimeType path
                uploadId <- uploadFile methods path fName contentType
                case buildBlockContentWithUpload blockType uploadId captionText mFileName of
                    Left err -> do
                        hPutStrLn stderr $ "Error: " <> Text.unpack err
                        exitFailure
                    Right bc -> pure bc
            _ ->
                case buildBlockContent blockType body language checked urlSource captionText mFileName of
                    Left err -> do
                        hPutStrLn stderr $ "Error: " <> Text.unpack err
                        exitFailure
                    Right bc -> pure bc
        let position = case (afterBlockId, insertAtStart) of
                (Just aid, _) -> Just (AfterBlock (UUID aid))
                (_, True) -> Just Start
                _ -> Nothing
            request = AppendBlockChildren{children = Vector.singleton blockContent, position}
        List{results} <- appendBlockChildren methods (UUID parentId) request
        if jsonOutput
            then printCreatedBlocksJson results
            else printCreatedBlocks results
    BlockUpdate BlockUpdateOpts{blockId, contentText, useStdin, setChecked, jsonOutput} -> do
        body <- resolveContent useStdin contentText
        currentBlock <- retrieveBlock methods (UUID blockId)
        case updateBlockContent (content currentBlock) body setChecked of
            Left err -> do
                hPutStrLn stderr $ "Error: " <> Text.unpack err
                exitFailure
            Right updatedContent -> do
                updated <- updateBlock methods (UUID blockId) (Blocks.BlockUpdate updatedContent)
                if jsonOutput
                    then printBlockJson updated
                    else printBlock updated
    BlockDelete BlockDeleteOpts{blockId, jsonOutput} -> do
        deleted <- deleteBlock methods (UUID blockId)
        if jsonOutput
            then printDeletedBlockJson deleted
            else printDeletedBlock deleted
    BlockMove BlockMoveOpts{blockId, toParentId, afterBlockId, jsonOutput} -> do
        source <- retrieveBlock methods (UUID blockId)
        let position = case afterBlockId of
                Just aid -> Just (AfterBlock (UUID aid))
                Nothing -> Nothing
            request = AppendBlockChildren{children = Vector.singleton (content source), position}
        List{results} <- appendBlockChildren methods (UUID toParentId) request
        if jsonOutput
            then printCreatedBlocksJson results
            else do
                printCreatedBlocks results
                Text.IO.putStrLn "Note: The moved block has a new ID. The original block will be deleted."
        _ <- deleteBlock methods (UUID blockId)
        if jsonOutput
            then pure ()
            else Text.IO.putStrLn $ "Deleted original block: " <> blockId

-- | Resolve content text from stdin or the provided argument.
resolveContent :: Bool -> Maybe Text -> IO (Maybe Text)
resolveContent True _ = Just <$> Text.IO.getContents
resolveContent False t = pure t

-- | Build a BlockContent from a type name and options.
buildBlockContent :: Text -> Maybe Text -> Maybe Text -> Bool -> Maybe Text -> Maybe Text -> Maybe Text -> Either Text BlockContent
buildBlockContent typeName mBody mLang isChecked mUrl mCaption mFileName = case typeName of
    "paragraph" -> requireText mBody >>= Right . textBlock
    "heading1" -> requireText mBody >>= Right . headingBlock 1 . mkRichText
    "heading2" -> requireText mBody >>= Right . headingBlock 2 . mkRichText
    "heading3" -> requireText mBody >>= Right . headingBlock 3 . mkRichText
    "bulleted_list_item" -> requireText mBody >>= Right . bulletedListItemBlock . mkRichText
    "numbered_list_item" -> requireText mBody >>= Right . numberedListItemBlock . mkRichText
    "to_do" -> do
        t <- requireText mBody
        Right $ toDoBlock (mkRichText t) isChecked
    "toggle" -> requireText mBody >>= Right . toggleBlock . mkRichText
    "quote" -> requireText mBody >>= Right . quoteBlock . mkRichText
    "callout" -> do
        t <- requireText mBody
        Right $ calloutBlock (mkRichText t) Nothing
    "code" -> do
        t <- requireText mBody
        lang <- case mLang of
            Just l -> case parseLanguage l of
                Just cl -> Right cl
                Nothing -> Left $ "Unknown language: " <> l <> ". Use a language name like 'javascript', 'python', 'haskell', etc."
            Nothing -> Right PlainText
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
        Right $ AudioBlock (ExternalSource (ExternalFile u))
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
    "audio" -> Right $ AudioBlock (FileUploadSource uploadId)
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
updateBlockContent :: BlockContent -> Maybe Text -> Maybe Bool -> Either Text BlockContent
updateBlockContent current mBody mChecked = case current of
    ParagraphBlock{color, paragraphIcon, children} -> do
        rt <- requireNewRichText mBody
        Right $ ParagraphBlock{richText = rt, color, paragraphIcon, children}
    Heading1Block{color, isToggleable, children} -> do
        rt <- requireNewRichText mBody
        Right $ Heading1Block{richText = rt, color, isToggleable, children}
    Heading2Block{color, isToggleable, children} -> do
        rt <- requireNewRichText mBody
        Right $ Heading2Block{richText = rt, color, isToggleable, children}
    Heading3Block{color, isToggleable, children} -> do
        rt <- requireNewRichText mBody
        Right $ Heading3Block{richText = rt, color, isToggleable, children}
    BulletedListItemBlock{color, children} -> do
        rt <- requireNewRichText mBody
        Right $ BulletedListItemBlock{richText = rt, color, children}
    NumberedListItemBlock{color, listFormat, listStartIndex, children} -> do
        rt <- requireNewRichText mBody
        Right $ NumberedListItemBlock{richText = rt, color, listFormat, listStartIndex, children}
    ToDoBlock{richText = oldRt, color, checked = oldChecked, children} -> do
        let rt = case mBody of
                Just t | not (Text.null t) -> mkRichText t
                _ -> oldRt
            checkedVal = case mChecked of
                Just c -> c
                Nothing -> oldChecked
        Right $ ToDoBlock{richText = rt, color, checked = checkedVal, children}
    ToggleBlock{color, children} -> do
        rt <- requireNewRichText mBody
        Right $ ToggleBlock{richText = rt, color, children}
    QuoteBlock{color, children} -> do
        rt <- requireNewRichText mBody
        Right $ QuoteBlock{richText = rt, color, children}
    CalloutBlock{color, calloutIcon, children} -> do
        rt <- requireNewRichText mBody
        Right $ CalloutBlock{richText = rt, color, calloutIcon, children}
    CodeBlock{caption, language} -> do
        rt <- requireNewRichText mBody
        Right $ CodeBlock{richText = rt, caption, language}
    _ ->
        Left $ "Cannot update block type '" <> blockContentType current <> "'. Only text-bearing block types can be updated."

-- | Get new rich text, or fail if no text provided.
requireNewRichText :: Maybe Text -> Either Text (Vector RichText)
requireNewRichText (Just t) | not (Text.null t) = Right (mkRichText t)
requireNewRichText _ = Left "Content text is required to update this block type. Pass text as an argument or use --stdin."

-- | Parse a language name into a CodeLanguage.
parseLanguage :: Text -> Maybe CodeLanguage
parseLanguage = \case
    "abap" -> Just Abap
    "arduino" -> Just Arduino
    "bash" -> Just Bash
    "basic" -> Just Basic
    "c" -> Just C
    "clojure" -> Just Clojure
    "coffeescript" -> Just CoffeeScript
    "c++" -> Just Cpp
    "cpp" -> Just Cpp
    "c#" -> Just CSharp
    "csharp" -> Just CSharp
    "css" -> Just Css
    "dart" -> Just Dart
    "diff" -> Just Diff
    "docker" -> Just Docker
    "elixir" -> Just Elixir
    "elm" -> Just Elm
    "erlang" -> Just Erlang
    "flow" -> Just Flow
    "fortran" -> Just Fortran
    "f#" -> Just FSharp
    "fsharp" -> Just FSharp
    "gherkin" -> Just Gherkin
    "glsl" -> Just Glsl
    "go" -> Just Go
    "graphql" -> Just GraphQL
    "groovy" -> Just Groovy
    "haskell" -> Just Haskell
    "html" -> Just Html
    "java" -> Just Java
    "javascript" -> Just JavaScript
    "js" -> Just JavaScript
    "json" -> Just Json
    "julia" -> Just Julia
    "kotlin" -> Just Kotlin
    "latex" -> Just LaTeX
    "less" -> Just Less
    "lisp" -> Just Lisp
    "livescript" -> Just LiveScript
    "lua" -> Just Lua
    "makefile" -> Just Makefile
    "markdown" -> Just Markdown
    "markup" -> Just Markup
    "matlab" -> Just Matlab
    "mermaid" -> Just Mermaid
    "nix" -> Just Nix
    "objective-c" -> Just ObjectiveC
    "ocaml" -> Just OCaml
    "pascal" -> Just Pascal
    "perl" -> Just Perl
    "php" -> Just Php
    "plain text" -> Just PlainText
    "plaintext" -> Just PlainText
    "powershell" -> Just PowerShell
    "prolog" -> Just Prolog
    "protobuf" -> Just Protobuf
    "python" -> Just Python
    "r" -> Just R
    "reason" -> Just Reason
    "ruby" -> Just Ruby
    "rust" -> Just Rust
    "sass" -> Just Sass
    "scala" -> Just Scala
    "scheme" -> Just Scheme
    "scss" -> Just Scss
    "shell" -> Just Shell
    "sql" -> Just Sql
    "swift" -> Just Swift
    "typescript" -> Just TypeScript
    "ts" -> Just TypeScript
    "vb.net" -> Just VbNet
    "verilog" -> Just Verilog
    "vhdl" -> Just Vhdl
    "visual basic" -> Just VisualBasic
    "webassembly" -> Just WebAssembly
    "wasm" -> Just WebAssembly
    "xml" -> Just Xml
    "yaml" -> Just Yaml
    _ -> Nothing
