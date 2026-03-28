module NotionCli.Commands.Page.Parser (
    pageCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Page.Types (PageCommand (..), PageCreateOpts (..), PageGetOpts (..))
import Options.Applicative

pageCommandParser :: Parser PageCommand
pageCommandParser =
    subparser
        ( command "get" (info (PageGet <$> pageGetParser <**> helper) (progDesc "Get a page and its content"))
            <> command "create" (info (PageCreate <$> pageCreateParser <**> helper) (progDesc "Create a new page in a database"))
        )

pageGetParser :: Parser PageGetOpts
pageGetParser =
    PageGetOpts
        <$> (Text.pack <$> strArgument (metavar "PAGE_ID" <> help "The Notion page ID"))
        <*> switch (long "json" <> help "Output raw JSON instead of formatted text")

pageCreateParser :: Parser PageCreateOpts
pageCreateParser =
    PageCreateOpts
        <$> (Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID" <> help "The target Notion database ID"))
        <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "The title for the new page"))
