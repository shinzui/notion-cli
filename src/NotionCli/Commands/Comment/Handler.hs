module NotionCli.Commands.Comment.Handler (
    handleCommentCommand,
) where

import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import NotionCli.Commands.Comment.Print (printComments, printCommentsJson)
import NotionCli.Commands.Comment.Types (CommentCommand (..), CommentListOpts (..))
import NotionCli.Pagination (fetchAll)

handleCommentCommand :: Methods -> CommentCommand -> IO ()
handleCommentCommand methods = \case
    CommentList CommentListOpts{pageId, jsonOutput} -> do
        let uuid = UUID pageId
        comments <- fetchAll (\cursor -> listComments methods (Just uuid) cursor (Just 100))
        if jsonOutput
            then printCommentsJson comments
            else printComments comments
