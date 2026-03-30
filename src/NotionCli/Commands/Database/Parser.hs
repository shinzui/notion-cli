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
        <$> optional (Text.pack <$> strArgument (metavar "DATABASE_ID_OR_ALIAS" <> help "A Notion database ID, alias, or share URL (uses FZF if not provided)"))
        <*> outputFormatParser

databaseListDSParser :: Parser DatabaseListDSOpts
databaseListDSParser =
    DatabaseListDSOpts
        <$> optional (Text.pack <$> strArgument (metavar "DATABASE_ID_OR_ALIAS" <> help "A Notion database ID, alias, or share URL (uses FZF if not provided)"))

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON")
        <|> pure Human
