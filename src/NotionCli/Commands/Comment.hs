module NotionCli.Commands.Comment (
    CommentCommand,
    commentCommandParser,
    handleCommentCommand,
) where

import NotionCli.Commands.Comment.Handler (handleCommentCommand)
import NotionCli.Commands.Comment.Parser (commentCommandParser)
import NotionCli.Commands.Comment.Types (CommentCommand)
