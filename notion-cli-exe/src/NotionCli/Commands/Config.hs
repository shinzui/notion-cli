module NotionCli.Commands.Config
  ( ConfigCommand,
    configCommandParser,
    handleConfigCommand,
  )
where

import NotionCli.Commands.Config.Handler (handleConfigCommand)
import NotionCli.Commands.Config.Parser (configCommandParser)
import NotionCli.Commands.Config.Types (ConfigCommand)
