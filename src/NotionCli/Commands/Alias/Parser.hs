module NotionCli.Commands.Alias.Parser (
    aliasCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Alias.Types (AliasCommand (..), AliasGetOpts (..), AliasRemoveOpts (..), AliasSetOpts (..), ResourceRef (..))
import Options.Applicative

aliasCommandParser :: Parser AliasCommand
aliasCommandParser =
    subparser
        ( command "set" (info (AliasSet <$> aliasSetParser <**> helper) (progDesc "Create or update an alias"))
            <> command "get" (info (AliasGet <$> aliasGetParser <**> helper) (progDesc "Show an alias"))
            <> command "list" (info (pure AliasList <**> helper) (progDesc "List all aliases for the current workspace"))
            <> command "remove" (info (AliasRemove <$> aliasRemoveParser <**> helper) (progDesc "Remove an alias"))
            <> command "status" (info (pure AliasStatus <**> helper) (progDesc "Show alias database status and current configuration"))
        )

aliasSetParser :: Parser AliasSetOpts
aliasSetParser =
    AliasSetOpts
        <$> (Text.pack <$> strArgument (metavar "KEY" <> help "The alias key (a short, memorable name)"))
        <*> resourceRefParser
        <*> optional (Text.pack <$> strOption (long "description" <> short 'd' <> metavar "DESC" <> help "A description for this alias"))

resourceRefParser :: Parser ResourceRef
resourceRefParser =
    (PageRef . Text.pack <$> strOption (long "page" <> metavar "PAGE_ID" <> help "The Notion page ID to alias"))
        <|> (DbRef . Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID" <> help "The Notion database ID to alias"))
        <|> (DsRef . Text.pack <$> strOption (long "data-source" <> metavar "DATA_SOURCE_ID" <> help "The Notion data source ID to alias"))

aliasGetParser :: Parser AliasGetOpts
aliasGetParser =
    AliasGetOpts
        <$> (Text.pack <$> strArgument (metavar "KEY" <> help "The alias key to look up"))

aliasRemoveParser :: Parser AliasRemoveOpts
aliasRemoveParser =
    AliasRemoveOpts
        <$> (Text.pack <$> strArgument (metavar "KEY" <> help "The alias key to remove"))
