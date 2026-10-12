module NotionCli.Commands.Block.Handler
  ( handleBlockCommand,
  )
where

import Control.Monad (unless)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text.IO
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.BlockContent (blockContentType)
import Notion.V1.Blocks (AppendBlockChildren (..), BlockObject (..), Position (..))
import Notion.V1.Blocks qualified as Blocks
import Notion.V1.Common (UUID (..))
import Notion.V1.ListOf (ListOf (..))
import NotionCli.Commands.Block.Print (printBlock, printBlockChildren, printBlockChildrenJson, printBlockJson, printCreatedBlocks, printCreatedBlocksJson, printDeletedBlock, printDeletedBlockJson)
import NotionCli.Commands.Block.Request (buildBlockContent, buildBlockContentWithUpload, updateBlockContent, validateMarkdownType)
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
  BlockGet BlockGetOpts {blockId, jsonOutput} -> do
    block <- retrieveBlock methods (UUID blockId)
    if jsonOutput
      then printBlockJson block
      else printBlock block
  BlockChildren BlockChildrenOpts {parentId, jsonOutput} -> do
    blocks <- fetchAll (\cursor -> listBlockChildren methods (UUID parentId) Nothing cursor)
    if jsonOutput
      then printBlockChildrenJson blocks
      else printBlockChildren blocks
  BlockAdd BlockAddOpts {parentId, blockType, contentText, useStdin, markdownInput, afterBlockId, insertAtStart, checked, language, urlSource, captionText, fileName = mFileName, filePath = mFilePath, jsonOutput} -> do
    body <- resolveContent useStdin contentText
    either (\err -> hPutStrLn stderr ("Error: " <> Text.unpack err) >> exitFailure) pure (validateMarkdownType markdownInput blockType)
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
        case buildBlockContent markdownInput blockType body language checked urlSource captionText mFileName of
          Left err -> do
            hPutStrLn stderr $ "Error: " <> Text.unpack err
            exitFailure
          Right bc -> pure bc
    let position = case (afterBlockId, insertAtStart) of
          (Just aid, _) -> Just (AfterBlock (UUID aid))
          (_, True) -> Just Start
          _ -> Nothing
        request = AppendBlockChildren {children = Vector.singleton blockContent, position}
    List {results} <- appendBlockChildren methods (UUID parentId) request
    if jsonOutput
      then printCreatedBlocksJson results
      else printCreatedBlocks results
  BlockUpdate BlockUpdateOpts {blockId, contentText, useStdin, markdownInput, setChecked, jsonOutput} -> do
    body <- resolveContent useStdin contentText
    currentBlock <- retrieveBlock methods (UUID blockId)
    case updateBlockContent markdownInput (content currentBlock) body setChecked of
      Left err -> do
        hPutStrLn stderr $ "Error: " <> Text.unpack err
        exitFailure
      Right updatedContent -> do
        case Blocks.blockUpdateFromContent updatedContent of
          Nothing -> do
            hPutStrLn stderr $ "Error: Cannot update block type '" <> Text.unpack (blockContentType updatedContent) <> "'."
            exitFailure
          Just updateContent -> do
            updated <- updateBlock methods (UUID blockId) (Blocks.mkBlockUpdate updateContent)
            if jsonOutput
              then printBlockJson updated
              else printBlock updated
  BlockDelete BlockDeleteOpts {blockId, jsonOutput} -> do
    deleted <- deleteBlock methods (UUID blockId)
    if jsonOutput
      then printDeletedBlockJson deleted
      else printDeletedBlock deleted
  BlockMove BlockMoveOpts {blockId, toParentId, afterBlockId, jsonOutput} -> do
    source <- retrieveBlock methods (UUID blockId)
    let position = case afterBlockId of
          Just aid -> Just (AfterBlock (UUID aid))
          Nothing -> Nothing
        request = AppendBlockChildren {children = Vector.singleton (content source), position}
    List {results} <- appendBlockChildren methods (UUID toParentId) request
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
