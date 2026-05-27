module NotionCli.Commands.Agent.Types (
    AgentCommand (..),
    AssistOpts (..),
) where

import Data.Text (Text)

data AssistOpts = AssistOpts
    { debug :: !Bool
    , agentProvider :: !(Maybe Text)
    , agentModel :: !(Maybe Text)
    }
    deriving stock (Show, Eq)

data AgentCommand
    = AgentAssist !AssistOpts
    deriving stock (Show)
