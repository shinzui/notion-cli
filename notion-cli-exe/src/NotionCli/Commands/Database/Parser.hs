module NotionCli.Commands.Database.Parser (
    databaseCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Database.Types (DBPropSpec (..), DatabaseCommand (..), DatabaseCreateOpts (..), DatabaseGetOpts (..), DatabaseListDSOpts (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import Options.Applicative

databaseCommandParser :: Parser DatabaseCommand
databaseCommandParser =
    subparser
        ( command "get" (info (DatabaseGet <$> databaseGetParser <**> helper) (progDesc "Get database metadata"))
            <> command "datasources" (info (DatabaseListDataSources <$> databaseListDSParser <**> helper) (progDesc "List data sources in a database"))
            <> command "create" (info (DatabaseCreate <$> databaseCreateParser <**> helper) (progDesc "Create a database under a parent page"))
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

databaseCreateParser :: Parser DatabaseCreateOpts
databaseCreateParser =
    DatabaseCreateOpts
        <$> (Text.pack <$> strOption (long "page" <> metavar "PAGE_ID_OR_ALIAS" <> help "Parent page under which the database is created"))
        <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "Title for the new database"))
        <*> many (option parsePropSpec (long "prop" <> metavar "NAME:TYPE[:OPT1,OPT2,...]" <> help "Add an initial property (repeatable). Options apply to select/multi_select/status."))
        <*> (Text.pack <$> strOption (long "title-prop" <> metavar "NAME" <> value "Name" <> showDefault <> help "Name of the title (primary) property"))
        <*> optional (Text.pack <$> strOption (long "alias" <> metavar "KEY" <> help "Create a database alias with this key"))
        <*> switch (long "auto-alias" <> help "Automatically create a database alias derived from the title")
        <*> outputFormatParser

-- | Parse @NAME:TYPE[:OPTIONS]@ into a 'DBPropSpec'.
parsePropSpec :: ReadM DBPropSpec
parsePropSpec = eitherReader $ \s ->
    case breakOnFirst ':' s of
        Nothing -> Left "Expected NAME:TYPE or NAME:TYPE:OPT1,OPT2,..."
        Just (name, rest)
            | null name -> Left "Property name cannot be empty"
            | otherwise ->
                case breakOnFirst ':' rest of
                    Nothing ->
                        if null rest
                            then Left "Expected a property type after ':'"
                            else Right DBPropSpec{specName = Text.pack name, specType = Text.pack rest, specOptions = Nothing}
                    Just (ty, opts)
                        | null ty -> Left "Property type cannot be empty"
                        | otherwise -> Right DBPropSpec{specName = Text.pack name, specType = Text.pack ty, specOptions = Just (Text.pack opts)}

-- | Split a string on the first occurrence of a character.
breakOnFirst :: Char -> String -> Maybe (String, String)
breakOnFirst c s =
    case break (== c) s of
        (_, []) -> Nothing
        (before, _ : after) -> Just (before, after)

outputFormatParser :: Parser OutputFormat
outputFormatParser =
    flag' Json (long "json" <> help "Output raw JSON")
        <|> pure Human
