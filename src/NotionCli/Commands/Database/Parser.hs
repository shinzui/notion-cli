module NotionCli.Commands.Database.Parser (
    databaseCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Database.Types (DatabaseCommand (..), DatabaseGetOpts (..), DatabaseListDSOpts (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import Options.Applicative

databaseCommandParser :: Parser DatabaseCommand
databaseCommandParser =
    subparser
        ( command "get" (info (DatabaseGet <$> databaseGetParser <**> helper) (progDesc "Get database metadata"))
            <> command "datasources" (info (DatabaseListDataSources <$> databaseListDSParser <**> helper) (progDesc "List data sources in a database"))
        )

databaseGetParser :: Parser DatabaseGetOpts
databaseGetParser =
    DatabaseGetOpts
        <$> (Text.pack <$> strArgument (metavar "DATABASE_ID_OR_ALIAS" <> help "The Notion database ID or alias"))
        <*> outputFormatParser

databaseListDSParser :: Parser DatabaseListDSOpts
databaseListDSParser =
    DatabaseListDSOpts
        <$> (Text.pack <$> strArgument (metavar "DATABASE_ID_OR_ALIAS" <> help "The Notion database ID or alias"))

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON")
        <|> pure Human
