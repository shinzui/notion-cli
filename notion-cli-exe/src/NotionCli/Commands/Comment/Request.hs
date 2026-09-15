module NotionCli.Commands.Comment.Request
  ( buildCommentRequest,
  )
where

import Data.Text (Text)
import Data.Vector qualified as Vector
import Notion.V1.Comments qualified as Comments
import Notion.V1.Common (Parent, UUID (..))
import NotionCli.RichText (mkPlainRichText)

buildCommentRequest :: Parent -> Maybe Text -> Bool -> Text -> Comments.CreateComment
buildCommentRequest parent mDiscussionId markdown body =
  let content =
        if markdown
          then Comments.CommentMarkdown body
          else Comments.CommentRichText (Vector.singleton (mkPlainRichText body))
   in case mDiscussionId of
        Just discussionId -> Comments.mkReplyComment (UUID discussionId) content
        Nothing -> Comments.mkCreateComment parent content
