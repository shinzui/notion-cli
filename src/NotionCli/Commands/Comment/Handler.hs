module NotionCli.Commands.Comment.Handler (
    handleCommentCommand,
) where

import Data.String (fromString)
import Data.Text qualified as Text
import Notion.V1 (Methods (..))
import NotionCli.Commands.Comment.Print (printComments, printCommentsJson)
import NotionCli.Commands.Comment.Types (CommentCommand (..), CommentListOpts (..))
import NotionCli.Pagination (fetchAll)

handleCommentCommand :: Methods -> CommentCommand -> IO ()
handleCommentCommand methods = \case
    CommentList CommentListOpts{pageId, jsonOutput} -> do
        let uuid = fromString (Text.unpack pageId)
        comments <- fetchAll (\cursor -> listComments methods (Just uuid) cursor (Just 100))
        if jsonOutput
            then printCommentsJson comments
            else printComments comments
