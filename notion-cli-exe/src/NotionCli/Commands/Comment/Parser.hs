module NotionCli.Commands.Comment.Parser
  ( commentCommandParser,
  )
where

import Data.Text qualified as Text
import NotionCli.Commands.Comment.Types (CommentAddOpts (..), CommentCommand (..), CommentListOpts (..))
import NotionCli.Config.Types (parseCommentDisplayAs)
import Options.Applicative

commentCommandParser :: Parser CommentCommand
commentCommandParser =
  subparser
    ( command "list" (info (CommentList <$> commentListParser <**> helper) (progDesc "List page and nested inline discussions, or only a specific block"))
        <> command "add" (info (CommentAdd <$> commentAddParser <**> helper) (progDesc "Add a comment to a page or block"))
    )

commentListParser :: Parser CommentListOpts
commentListParser =
  CommentListOpts
    <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
    <*> optional (Text.pack <$> strOption (long "block" <> metavar "BLOCK_ID" <> help "List only this block's comments (no traversal)"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

commentAddParser :: Parser CommentAddOpts
commentAddParser =
  CommentAddOpts
    <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
    <*> optional (Text.pack <$> strOption (long "block" <> metavar "BLOCK_ID" <> help "Add comment to a specific block instead of the page"))
    <*> optional (Text.pack <$> strOption (long "discussion" <> metavar "DISCUSSION_ID" <> help "Reply to an existing discussion thread"))
    <*> optional (Text.pack <$> strArgument (metavar "TEXT" <> help "Comment text"))
    <*> switch (long "stdin" <> help "Read comment text from standard input")
    <*> switch (long "markdown" <> help "Interpret the comment body as Notion inline Markdown")
    <*> optional (option (eitherReader (either (Left . Text.unpack) Right . parseCommentDisplayAs . Text.pack)) (long "display-as" <> metavar "user|integration" <> help "Choose the visible comment author label (overrides workspace preference)"))
    <*> switch (long "json" <> help "Output raw JSON instead of formatted text")
