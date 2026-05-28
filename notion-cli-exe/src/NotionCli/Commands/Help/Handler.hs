{-# LANGUAGE TemplateHaskell #-}

module NotionCli.Commands.Help.Handler (
    handleHelpCommand,
    helpTopics,
) where

import Data.FileEmbed (embedStringFile)
import Data.List (find)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import NotionCli.Commands.Help.Types (HelpCommand (..), HelpTopic (..))
import NotionCli.Prelude

configTopicContent :: Text
configTopicContent = $(embedStringFile "help/config.md")

pagesTopicContent :: Text
pagesTopicContent = $(embedStringFile "help/pages.md")

agentTopicContent :: Text
agentTopicContent = $(embedStringFile "help/agent.md")

aliasesTopicContent :: Text
aliasesTopicContent = $(embedStringFile "help/aliases.md")

browseTopicContent :: Text
browseTopicContent = $(embedStringFile "help/browse.md")

commandAliasesTopicContent :: Text
commandAliasesTopicContent = $(embedStringFile "help/command-aliases.md")

databasesTopicContent :: Text
databasesTopicContent = $(embedStringFile "help/databases.md")

filteringTopicContent :: Text
filteringTopicContent = $(embedStringFile "help/filtering.md")

fzfTopicContent :: Text
fzfTopicContent = $(embedStringFile "help/fzf.md")

groupsTopicContent :: Text
groupsTopicContent = $(embedStringFile "help/groups.md")

usersTopicContent :: Text
usersTopicContent = $(embedStringFile "help/users.md")

kitTopicContent :: Text
kitTopicContent = $(embedStringFile "help/kit.md")

helpTopics :: [HelpTopic]
helpTopics =
    [ HelpTopic "agent" "AI-assisted Notion workspace operations" agentTopicContent
    , HelpTopic "aliases" "Managing aliases for resource IDs" aliasesTopicContent
    , HelpTopic "browse" "Opening pages in the browser" browseTopicContent
    , HelpTopic "command-aliases" "Config-defined command shortcuts" commandAliasesTopicContent
    , HelpTopic "config" "Configuration reference" configTopicContent
    , HelpTopic "databases" "Working with databases and data sources" databasesTopicContent
    , HelpTopic "filtering" "Advanced filtering and sorting for queries" filteringTopicContent
    , HelpTopic "fzf" "Interactive selection with fzf" fzfTopicContent
    , HelpTopic "groups" "Organizing pages and databases into groups" groupsTopicContent
    , HelpTopic "kit" "Managing Claude Code skills and subagents" kitTopicContent
    , HelpTopic "pages" "Working with Notion pages" pagesTopicContent
    , HelpTopic "users" "Listing and retrieving workspace users" usersTopicContent
    ]

handleHelpCommand :: HelpCommand -> IO ()
handleHelpCommand = \case
    ListTopics -> listTopics
    ShowTopic name -> showTopic name

listTopics :: IO ()
listTopics = do
    Text.putStrLn "HELP TOPICS\n"
    forM_ helpTopics $ \HelpTopic{topicName, topicDescription} ->
        Text.putStrLn $ "  " <> padRight 18 topicName <> topicDescription
    Text.putStrLn "\nUse 'ntn help <topic>' for details."

showTopic :: Text -> IO ()
showTopic name =
    case find (\t -> topicName t == Text.toLower name) helpTopics of
        Just HelpTopic{topicContent} -> Text.putStrLn topicContent
        Nothing -> do
            Text.putStrLn $ "Unknown topic: " <> name
            Text.putStrLn $ "Available: " <> Text.intercalate ", " (map topicName helpTopics)

padRight :: Int -> Text -> Text
padRight n t = t <> Text.replicate (max 0 (n - Text.length t)) " "
