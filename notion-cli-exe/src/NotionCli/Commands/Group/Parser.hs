module NotionCli.Commands.Group.Parser (
    groupCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Group.Types
import Options.Applicative

groupCommandParser :: Parser GroupCommand
groupCommandParser =
    subparser
        ( command "create" (info (GroupCreate <$> groupCreateParser <**> helper) (progDesc "Create a new group"))
            <> command "delete" (info (GroupDelete <$> groupDeleteParser <**> helper) (progDesc "Delete a group and its members"))
            <> command "list" (info (pure GroupList <**> helper) (progDesc "List all groups for the current workspace"))
            <> command "show" (info (GroupShow <$> groupShowParser <**> helper) (progDesc "Show a group and its members"))
            <> command "rename" (info (GroupRename <$> groupRenameParser <**> helper) (progDesc "Rename a group"))
            <> command "add" (info (GroupAdd <$> groupAddParser <**> helper) (progDesc "Add a page, database, or data source to a group"))
            <> command "remove" (info (GroupRemove <$> groupRemoveParser <**> helper) (progDesc "Remove a member from a group"))
            <> command "refresh" (info (GroupRefresh <$> groupRefreshParser <**> helper) (progDesc "Refresh cached titles for a group's members"))
        )

groupCreateParser :: Parser GroupCreateOpts
groupCreateParser =
    GroupCreateOpts
        <$> (Text.pack <$> strArgument (metavar "NAME" <> help "The group name (a short, memorable identifier)"))
        <*> optional
            ( Text.pack
                <$> strOption
                    (long "description" <> short 'd' <> metavar "DESC" <> help "A description for this group")
            )

groupDeleteParser :: Parser GroupDeleteOpts
groupDeleteParser =
    GroupDeleteOpts
        <$> (Text.pack <$> strArgument (metavar "NAME" <> help "The group name to delete"))

groupShowParser :: Parser GroupShowOpts
groupShowParser =
    GroupShowOpts
        <$> (Text.pack <$> strArgument (metavar "NAME" <> help "The group name to show"))

groupRenameParser :: Parser GroupRenameOpts
groupRenameParser =
    GroupRenameOpts
        <$> (Text.pack <$> strArgument (metavar "OLD_NAME" <> help "The current group name"))
        <*> (Text.pack <$> strArgument (metavar "NEW_NAME" <> help "The new group name"))

groupAddParser :: Parser GroupAddOpts
groupAddParser =
    GroupAddOpts
        <$> (Text.pack <$> strArgument (metavar "NAME" <> help "The group to add to"))
        <*> resourceRefParser
        <*> switch (long "no-validate" <> help "Skip the Notion API check that confirms the resource exists")

resourceRefParser :: Parser GroupResourceRef
resourceRefParser =
    (GroupPageRef . Text.pack <$> strOption (long "page" <> metavar "ID_OR_ALIAS" <> help "A Notion page ID, share URL, or alias key"))
        <|> (GroupDatabaseRef . Text.pack <$> strOption (long "database" <> metavar "ID_OR_ALIAS" <> help "A Notion database ID, share URL, or alias key"))
        <|> (GroupDataSourceRef . Text.pack <$> strOption (long "data-source" <> metavar "ID_OR_ALIAS" <> help "A Notion data source ID, share URL, or alias key"))

groupRemoveParser :: Parser GroupRemoveOpts
groupRemoveParser =
    GroupRemoveOpts
        <$> (Text.pack <$> strArgument (metavar "NAME" <> help "The group to remove from"))
        <*> removeTargetParser

removeTargetParser :: Parser RemoveTarget
removeTargetParser =
    (RemoveByPosition <$> option auto (long "at" <> metavar "N" <> help "1-based position of the member to remove"))
        <|> (RemoveByAliasKey . Text.pack <$> strOption (long "alias" <> metavar "KEY" <> help "Alias key of the alias-reference member to remove"))

groupRefreshParser :: Parser GroupRefreshOpts
groupRefreshParser =
    GroupRefreshOpts
        <$> (Text.pack <$> strArgument (metavar "NAME" <> help "The group whose member titles to refresh"))
