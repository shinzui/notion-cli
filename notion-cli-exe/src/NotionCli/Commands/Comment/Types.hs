module NotionCli.Commands.Comment.Types
  ( CommentCommand (..),
    CommentListOpts (..),
    CommentAddOpts (..),
  )
where

import NotionCli.Prelude

data CommentCommand
  = CommentList !CommentListOpts
  | CommentAdd !CommentAddOpts
  deriving stock (Show)

data CommentListOpts = CommentListOpts
  { pageId :: !(Maybe Text),
    blockId :: !(Maybe Text),
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)

data CommentAddOpts = CommentAddOpts
  { pageId :: !(Maybe Text),
    blockId :: !(Maybe Text),
    discussionId :: !(Maybe Text),
    commentText :: !(Maybe Text),
    useStdin :: !Bool,
    markdownInput :: !Bool,
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)
