module NotionCli.Commands.Comment.Handler
  ( handleCommentCommand,
  )
where

import Data.Foldable (foldMap')
import Data.Text (Text)
import Data.Text.IO qualified as Text.IO
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Blocks (BlockObject (..))
import Notion.V1.Common (Parent (..), UUID (..))
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Comment.Print (printComments, printCommentsJson, printCreatedComment, printCreatedCommentJson, printDiscussionComments)
import NotionCli.Commands.Comment.Request (buildCommentRequest)
import NotionCli.Commands.Comment.Types (CommentAddOpts (..), CommentCommand (..), CommentListOpts (..))
import NotionCli.Config.Types (ResolvedConfig (..), selectCommentDisplayAs)
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import NotionCli.Pagination (fetchAll)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

handleCommentCommand :: (Text -> IO Text) -> FzfConfig -> ResolvedConfig -> Methods -> CommentCommand -> IO ()
handleCommentCommand resolveUser fzfConfig config methods = \case
  CommentList CommentListOpts {pageId = mPageId, blockId = mBlockId, jsonOutput} -> do
    let ResolvedConfig {dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
    let commentsFor target = fetchAll (\cursor -> listComments methods (Just target) cursor (Just 100))
        childComments target = do
          blocks <- fetchAll (\cursor -> listBlockChildren methods target (Just 100) cursor)
          nested <- Vector.forM blocks $ \BlockObject {id = bid, hasChildren, type_} -> do
            comments <- commentsFor bid
            descendants <-
              if hasChildren && type_ /= "child_page" && type_ /= "child_database"
                then childComments bid
                else pure Vector.empty
            pure (comments <> descendants)
          pure (foldMap' Prelude.id nested)
    comments <- case mBlockId of
      Just bid -> commentsFor (UUID bid)
      Nothing -> do
        pageComments <- commentsFor (UUID resolvedId)
        inlineComments <- childComments (UUID resolvedId)
        pure (pageComments <> inlineComments)
    if jsonOutput
      then printCommentsJson comments
      else case mBlockId of
        Just _ -> printComments resolveUser comments
        Nothing -> printDiscussionComments resolveUser comments
  CommentAdd CommentAddOpts {pageId = mPageId, blockId = mBlockId, discussionId = mDiscussionId, commentText = mText, useStdin, markdownInput, displayAs, jsonOutput} -> do
    let ResolvedConfig {dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
    body <-
      if useStdin
        then Text.IO.getContents
        else case mText of
          Just t -> pure t
          Nothing -> do
            hPutStrLn stderr "Error: No comment text provided. Pass text as an argument or use --stdin."
            exitFailure
    let parent = case mBlockId of
          Just bid -> BlockParent {blockId = UUID bid}
          Nothing -> PageParent {pageId = UUID resolvedId}
        payload = buildCommentRequest parent mDiscussionId markdownInput body (selectCommentDisplayAs displayAs (commentDisplayAs config))
    comment <- createComment methods payload
    if jsonOutput
      then printCreatedCommentJson comment
      else printCreatedComment comment
