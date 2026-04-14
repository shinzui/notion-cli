module NotionCli.Commands.Help.Types (
    HelpTopic (..),
    HelpCommand (..),
) where

import NotionCli.Prelude

data HelpTopic = HelpTopic
    { topicName :: !Text
    , topicDescription :: !Text
    , topicContent :: !Text
    }
    deriving stock (Show)

data HelpCommand
    = ListTopics
    | ShowTopic !Text
    deriving stock (Show)
