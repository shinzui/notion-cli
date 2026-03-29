module NotionCli.Commands.Config.Types (
    ConfigCommand (..),
) where

data ConfigCommand = ConfigShow | ConfigAliases
    deriving stock (Show)
