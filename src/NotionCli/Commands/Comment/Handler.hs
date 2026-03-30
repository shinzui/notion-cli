module NotionCli.Commands.Comment.Handler (
    handleCommentCommand,
) where

import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Comment.Print (printComments, printCommentsJson)
import NotionCli.Commands.Comment.Types (CommentCommand (..), CommentListOpts (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import NotionCli.Pagination (fetchAll)

handleCommentCommand :: FzfConfig -> ResolvedConfig -> Methods -> CommentCommand -> IO ()
handleCommentCommand fzfConfig config methods = \case
    CommentList CommentListOpts{pageId = mPageId, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
        let uuid = UUID resolvedId
        comments <- fetchAll (\cursor -> listComments methods (Just uuid) cursor (Just 100))
        if jsonOutput
            then printCommentsJson comments
            else printComments comments
