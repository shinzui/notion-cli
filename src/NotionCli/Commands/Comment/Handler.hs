module NotionCli.Commands.Comment.Handler (
    handleCommentCommand,
) where

import Data.Text (Text)
import Data.Text.IO qualified as Text.IO
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Comments qualified as Comments
import Notion.V1.Common (Parent (..), UUID (..))
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Comment.Print (printComments, printCommentsJson, printCreatedComment, printCreatedCommentJson)
import NotionCli.Commands.Comment.Types (CommentAddOpts (..), CommentCommand (..), CommentListOpts (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import NotionCli.Pagination (fetchAll)
import NotionCli.RichText (mkPlainRichText)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

handleCommentCommand :: (Text -> IO Text) -> FzfConfig -> ResolvedConfig -> Methods -> CommentCommand -> IO ()
handleCommentCommand resolveUser fzfConfig config methods = \case
    CommentList CommentListOpts{pageId = mPageId, blockId = mBlockId, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
        let targetId = case mBlockId of
                Just bid -> UUID bid
                Nothing -> UUID resolvedId
        comments <- fetchAll (\cursor -> listComments methods (Just targetId) cursor (Just 100))
        if jsonOutput
            then printCommentsJson comments
            else printComments resolveUser comments
    CommentAdd CommentAddOpts{pageId = mPageId, blockId = mBlockId, discussionId = mDiscussionId, commentText = mText, useStdin, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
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
                Just bid -> BlockParent{blockId = UUID bid}
                Nothing -> PageParent{pageId = UUID resolvedId}
            payload =
                Comments.CreateComment
                    { parent = parent
                    , richText = Vector.singleton (mkPlainRichText body)
                    , discussionId = fmap UUID mDiscussionId
                    }
        comment <- createComment methods payload
        if jsonOutput
            then printCreatedCommentJson comment
            else printCreatedComment comment
