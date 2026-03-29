module NotionCli.Commands.Comment.Handler (
    handleCommentCommand,
) where

import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Comment.Print (printComments, printCommentsJson)
import NotionCli.Commands.Comment.Types (CommentCommand (..), CommentListOpts (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Pagination (fetchAll)

handleCommentCommand :: ResolvedConfig -> Methods -> CommentCommand -> IO ()
handleCommentCommand config methods = \case
    CommentList CommentListOpts{pageId, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) pageId
        let uuid = UUID resolvedId
        comments <- fetchAll (\cursor -> listComments methods (Just uuid) cursor (Just 100))
        if jsonOutput
            then printCommentsJson comments
            else printComments comments
