module NotionCli.Commands.Alias
  ( AliasCommand,
    aliasCommandParser,
    handleAliasCommand,
  )
where

import NotionCli.Commands.Alias.Handler (handleAliasCommand)
import NotionCli.Commands.Alias.Parser (aliasCommandParser)
import NotionCli.Commands.Alias.Types (AliasCommand)
