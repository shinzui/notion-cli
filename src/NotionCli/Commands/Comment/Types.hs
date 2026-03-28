module NotionCli.Commands.Comment.Types (
    CommentCommand (..),
    CommentListOpts (..),
) where

import NotionCli.Prelude

data CommentCommand
    = CommentList !CommentListOpts
    deriving stock (Show)

data CommentListOpts = CommentListOpts
    { pageId :: !Text
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)
