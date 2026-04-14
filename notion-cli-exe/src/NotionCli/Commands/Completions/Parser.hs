module NotionCli.Commands.Completions.Parser (
    completionsCommandParser,
) where

import NotionCli.Commands.Completions.Types (CompletionsCommand (..))
import Options.Applicative

completionsCommandParser :: Parser CompletionsCommand
completionsCommandParser =
    subparser
        ( command "bash" (info (pure CompletionsBash <**> helper) (progDesc "Generate Bash completion script"))
            <> command "zsh" (info (pure CompletionsZsh <**> helper) (progDesc "Generate Zsh completion script"))
            <> command "fish" (info (pure CompletionsFish <**> helper) (progDesc "Generate Fish completion script"))
        )
