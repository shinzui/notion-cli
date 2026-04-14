module NotionCli.Commands.Agent.Types (
    AgentCommand (..),
    AssistOpts (..),
) where

data AssistOpts = AssistOpts
    { debug :: !Bool
    }
    deriving stock (Show)

data AgentCommand
    = AgentAssist !AssistOpts
    deriving stock (Show)
