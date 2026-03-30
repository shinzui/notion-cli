module NotionCli.Commands.Comment.Types (
    CommentCommand (..),
    CommentListOpts (..),
) where

import NotionCli.Prelude

data CommentCommand
    = CommentList !CommentListOpts
    deriving stock (Show)

data CommentListOpts = CommentListOpts
    { pageId :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
    deriving stock (Show, Generic)
