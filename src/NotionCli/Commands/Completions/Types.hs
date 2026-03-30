module NotionCli.Commands.Completions.Types (
    CompletionsCommand (..),
) where

data CompletionsCommand
    = CompletionsBash
    | CompletionsZsh
    | CompletionsFish
    deriving stock (Show)
