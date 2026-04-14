module NotionCli.Commands.Help.Parser (
    helpCommandParser,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Help.Handler (helpTopics)
import NotionCli.Commands.Help.Types (HelpCommand (..), HelpTopic (..))
import Options.Applicative

helpCommandParser :: Parser HelpCommand
helpCommandParser =
    showTopicParser <|> pure ListTopics

showTopicParser :: Parser HelpCommand
showTopicParser =
    ShowTopic . Text.pack
        <$> strArgument
            ( metavar "TOPIC"
                <> help ("Help topic: " <> Text.unpack topicList)
            )
  where
    topicList = Text.intercalate ", " (map topicName helpTopics)
