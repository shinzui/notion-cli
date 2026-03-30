module NotionCli.Commands.Page.Parser (
    pageCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Page.Types (OutputFormat (..), PageCommand (..), PageCreateOpts (..), PageGetOpts (..), ParentRef (..))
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
        <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "The Notion page ID or alias (uses FZF if not provided)"))
        <*> outputFormatParser

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON instead of formatted text")
        <|> flag' Markdown (long "markdown" <> help "Output page content as markdown")
        <|> pure Human

pageCreateParser :: Parser PageCreateOpts
pageCreateParser =
    PageCreateOpts
        <$> parentRefParser
        <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "The title for the new page"))
        <*> optional (strOption (long "markdown" <> metavar "FILE" <> help "Path to a markdown file for the page body"))
        <*> optional (Text.pack <$> strOption (long "alias" <> metavar "KEY" <> help "Create an alias for the new page with this key"))
        <*> switch (long "auto-alias" <> help "Automatically create an alias derived from the page title")

parentRefParser :: Parser ParentRef
parentRefParser =
    (DatabaseRef . Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID_OR_ALIAS" <> help "The target Notion database ID or alias"))
        <|> (DataSourceRef . Text.pack <$> strOption (long "data-source" <> metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "The target Notion data source ID or alias"))
        <|> (PageRef . Text.pack <$> strOption (long "page" <> metavar "PAGE_ID_OR_ALIAS" <> help "The target Notion page ID or alias (creates a child page)"))
