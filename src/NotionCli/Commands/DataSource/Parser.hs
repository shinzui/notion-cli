module NotionCli.Commands.DataSource.Parser (
    dataSourceCommandParser,
) where

import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import NotionCli.Commands.DataSource.Types (DSGetOpts (..), DSQueryOpts (..), DSSearchOpts (..), DSViewsOpts (..), DataSourceCommand (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import Options.Applicative

dataSourceCommandParser :: Parser DataSourceCommand
dataSourceCommandParser =
    subparser
        ( command "get" (info (DSGet <$> dsGetParser <**> helper) (progDesc "Get data source metadata and schema"))
            <> command "query" (info (DSQuery <$> dsQueryParser <**> helper) (progDesc "Query pages in a data source"))
            <> command "views" (info (DSViews <$> dsViewsParser <**> helper) (progDesc "List views on a data source"))
            <> command "search" (info (DSSearch <$> dsSearchParser <**> helper) (progDesc "Search for data sources by name"))
        )

dsGetParser :: Parser DSGetOpts
dsGetParser =
    DSGetOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> outputFormatParser

dsQueryParser :: Parser DSQueryOpts
dsQueryParser =
    DSQueryOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> outputFormatParser
        <*> optional (Text.pack <$> strOption (long "filter-status" <> metavar "VALUE" <> help "Filter by Status property value"))
        <*> filterSelectParser

filterSelectParser :: Parser (Map.Map Text.Text Text.Text)
filterSelectParser =
    Map.fromList <$> many (option parseKeyValue (long "filter" <> metavar "PROPERTY=VALUE" <> help "Filter by select property (repeatable)"))
  where
    parseKeyValue :: ReadM (Text.Text, Text.Text)
    parseKeyValue = eitherReader $ \s ->
        case break (== '=') s of
            (_, []) -> Left "Expected PROPERTY=VALUE format"
            (k, _ : v) -> Right (Text.pack k, Text.pack v)

dsViewsParser :: Parser DSViewsOpts
dsViewsParser =
    DSViewsOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
        <*> switch (long "json" <> help "Output raw JSON")

dsSearchParser :: Parser DSSearchOpts
dsSearchParser =
    DSSearchOpts
        <$> (Text.pack <$> strArgument (metavar "QUERY" <> help "Search query text"))
        <*> switch (long "json" <> help "Output raw JSON")

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON")
        <|> pure Human
