module NotionCli.Commands.Comment.Request
  ( buildCommentRequest,
  )
where

import Data.Text (Text)
import Data.Vector qualified as Vector
import Notion.V1.Comments qualified as Comments (CommentContent (..), CommentDisplayNameRequest (..), CreateComment (..), mkCreateComment, mkReplyComment)
import Notion.V1.Common (Parent, UUID (..))
import NotionCli.Config.Types (CommentDisplayAs (..))
import NotionCli.RichText (mkPlainRichText)

buildCommentRequest :: Parent -> Maybe Text -> Bool -> Text -> Maybe CommentDisplayAs -> Comments.CreateComment
buildCommentRequest parent mDiscussionId markdown body display =
  let content =
        if markdown
          then Comments.CommentMarkdown body
          else Comments.CommentRichText (Vector.singleton (mkPlainRichText body))
      request = case mDiscussionId of
        Just discussionId -> Comments.mkReplyComment (UUID discussionId) content
        Nothing -> Comments.mkCreateComment parent content
      displayName = fmap (\case CommentAsUser -> Comments.DisplayAsUser; CommentAsIntegration -> Comments.DisplayAsIntegration) display
   in request {Comments.displayName = displayName}
