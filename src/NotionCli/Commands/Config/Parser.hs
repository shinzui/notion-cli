module NotionCli.Commands.Config.Parser (
    configCommandParser,
) where

import NotionCli.Commands.Config.Types
import Options.Applicative

configCommandParser :: Parser ConfigCommand
configCommandParser =
    subparser
        ( command "show" (info (pure ConfigShow <**> helper) (progDesc "Show resolved configuration"))
            <> command "aliases" (info (pure ConfigAliases <**> helper) (progDesc "List configured command aliases"))
        )
