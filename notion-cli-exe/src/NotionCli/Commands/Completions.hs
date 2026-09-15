module NotionCli.Commands.Completions
  ( CompletionsCommand,
    completionsCommandParser,
    handleCompletionsCommand,
  )
where

import NotionCli.Commands.Completions.Handler (handleCompletionsCommand)
import NotionCli.Commands.Completions.Parser (completionsCommandParser)
import NotionCli.Commands.Completions.Types (CompletionsCommand)
