module NotionCli.Commands.Alias.Parser (
    aliasCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Alias.Types (AliasCommand (..), AliasExportOpts (..), AliasGetOpts (..), AliasImportOpts (..), AliasRemoveOpts (..), AliasRenameOpts (..), AliasSetOpts (..), ExportFormat (..), ResourceRef (..), ResourceSource (..))
import Options.Applicative

aliasCommandParser :: Parser AliasCommand
aliasCommandParser =
    subparser
        ( command "set" (info (AliasSet <$> aliasSetParser <**> helper) (progDesc "Create or update an alias"))
            <> command "get" (info (AliasGet <$> aliasGetParser <**> helper) (progDesc "Show an alias"))
            <> command "list" (info (pure AliasList <**> helper) (progDesc "List all aliases for the current workspace"))
            <> command "remove" (info (AliasRemove <$> aliasRemoveParser <**> helper) (progDesc "Remove an alias"))
            <> command "rename" (info (AliasRename <$> aliasRenameParser <**> helper) (progDesc "Rename an alias"))
            <> command "export" (info (AliasExport <$> aliasExportParser <**> helper) (progDesc "Export all aliases for the current workspace"))
            <> command "import" (info (AliasImport <$> aliasImportParser <**> helper) (progDesc "Import aliases from a file"))
            <> command "status" (info (pure AliasStatus <**> helper) (progDesc "Show alias database status and current configuration"))
        )

aliasSetParser :: Parser AliasSetOpts
aliasSetParser =
    AliasSetOpts
        <$> optional (Text.pack <$> strArgument (metavar "KEY" <> help "The alias key (a short, memorable name). Optional with --search (auto-derived from title)"))
        <*> resourceSourceParser
        <*> optional (Text.pack <$> strOption (long "description" <> short 'd' <> metavar "DESC" <> help "A description for this alias"))
        <*> switch (long "no-validate" <> help "Skip the Notion API check that confirms the resource exists")

resourceSourceParser :: Parser ResourceSource
resourceSourceParser =
    (DirectSource <$> resourceRefParser)
        <|> searchSourceParser

resourceRefParser :: Parser ResourceRef
resourceRefParser =
    (PageRef . Text.pack <$> strOption (long "page" <> metavar "PAGE_ID" <> help "A Notion page ID or share URL to alias"))
        <|> (DbRef . Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID" <> help "A Notion database ID or share URL to alias"))
        <|> (DsRef . Text.pack <$> strOption (long "data-source" <> metavar "DATA_SOURCE_ID" <> help "A Notion data source ID or share URL to alias"))

searchSourceParser :: Parser ResourceSource
searchSourceParser =
    SearchSource
        <$> (Text.pack <$> strOption (long "search" <> short 's' <> metavar "QUERY" <> help "Search for a resource by name instead of providing a UUID"))
        <*> optional (option auto (long "pick" <> metavar "N" <> help "Select the Nth result when search returns multiple matches"))

aliasGetParser :: Parser AliasGetOpts
aliasGetParser =
    AliasGetOpts
        <$> optional (Text.pack <$> strArgument (metavar "KEY" <> help "The alias key to look up (uses FZF if not provided)"))

aliasRemoveParser :: Parser AliasRemoveOpts
aliasRemoveParser =
    AliasRemoveOpts
        <$> optional (Text.pack <$> strArgument (metavar "KEY" <> help "The alias key to remove (uses FZF if not provided)"))

aliasRenameParser :: Parser AliasRenameOpts
aliasRenameParser =
    AliasRenameOpts
        <$> (Text.pack <$> strArgument (metavar "OLD_KEY" <> help "The current alias key"))
        <*> (Text.pack <$> strArgument (metavar "NEW_KEY" <> help "The new alias key"))

aliasExportParser :: Parser AliasExportOpts
aliasExportParser =
    AliasExportOpts
        <$> ( flag' TsvFormat (long "tsv" <> help "Export in tab-separated format")
                <|> pure JsonFormat
            )

aliasImportParser :: Parser AliasImportOpts
aliasImportParser =
    AliasImportOpts
        <$> strArgument (metavar "FILE" <> help "File to import (use - for stdin)")
        <*> switch (long "dry-run" <> help "Show what would be imported without writing")
        <*> switch (long "overwrite" <> help "Overwrite existing aliases instead of skipping")
