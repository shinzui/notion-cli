module NotionCli.Commands.Database
  ( DatabaseCommand,
    databaseCommandParser,
    handleDatabaseCommand,
  )
where

import NotionCli.Commands.Database.Handler (handleDatabaseCommand)
import NotionCli.Commands.Database.Parser (databaseCommandParser)
import NotionCli.Commands.Database.Types (DatabaseCommand)
