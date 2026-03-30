module NotionCli.Commands.Comment.Parser (
    commentCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Comment.Types (CommentCommand (..), CommentListOpts (..))
import Options.Applicative

commentCommandParser :: Parser CommentCommand
commentCommandParser =
    subparser
        (command "list" (info (CommentList <$> commentListParser <**> helper) (progDesc "List comments on a page")))

commentListParser :: Parser CommentListOpts
commentListParser =
    CommentListOpts
        <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "A Notion page ID, alias, or share URL (uses FZF if not provided)"))
        <*> switch (long "json" <> help "Output raw JSON instead of formatted text")
