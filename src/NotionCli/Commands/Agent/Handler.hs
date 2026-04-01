{-# LANGUAGE TemplateHaskell #-}

module NotionCli.Commands.Agent.Handler (
    handleAgentCommand,
) where

import Data.FileEmbed (embedStringFile)
import Data.List (foldl')
import Data.Text qualified as Text
import Data.Text.IO qualified as TIO
import NotionCli.Commands.Agent.Types (AgentCommand (..), AssistOpts (..))
import NotionCli.Commands.Help.Handler (helpTopics)
import NotionCli.Commands.Help.Types (HelpTopic (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Prelude
import System.Directory (findExecutable)
import System.Exit (ExitCode (..), exitFailure, exitWith)
import System.Process (CreateProcess (..), StdStream (..), createProcess, proc, waitForProcess)

defaultAssistPrompt :: Text
defaultAssistPrompt = $(embedStringFile "src/NotionCli/Commands/Agent/prompts/assist.md")

handleAgentCommand :: ResolvedConfig -> AgentCommand -> IO ()
handleAgentCommand config (AgentAssist opts) = do
    let prompt = buildAssistPrompt config
    if debug opts
        then TIO.putStrLn prompt
        else launchClaude prompt

buildAssistPrompt :: ResolvedConfig -> Text
buildAssistPrompt config =
    substituteVariables
        defaultAssistPrompt
        [ ("{{workspace_name}}", workspaceName config)
        , ("{{base_url}}", baseUrl config)
        , ("{{data_dir}}", Text.pack (dataDir config))
        , ("{{help_topics}}", formatHelpTopics)
        ]

substituteVariables :: Text -> [(Text, Text)] -> Text
substituteVariables template vars =
    foldl' (\t (key, val) -> Text.replace key val t) template vars

formatHelpTopics :: Text
formatHelpTopics =
    Text.intercalate "\n" $
        map
            (\HelpTopic{topicName, topicDescription} -> "- `" <> topicName <> "` — " <> topicDescription)
            helpTopics

launchClaude :: Text -> IO ()
launchClaude prompt = do
    mClaude <- findExecutable "claude"
    case mClaude of
        Nothing -> do
            TIO.putStrLn "Error: 'claude' not found on PATH. Install Claude Code to use this command."
            exitFailure
        Just claudeBinary -> do
            let args =
                    [ "--permission-mode"
                    , "plan"
                    , "--allowedTools"
                    , "Read"
                    , "Edit"
                    , "Write"
                    , "Bash(notion-cli *)"
                    , "Bash(cat *)"
                    , "Bash(echo *)"
                    , "--append-system-prompt"
                    , Text.unpack prompt
                    ]
                processSpec =
                    (proc claudeBinary args)
                        { std_in = Inherit
                        , std_out = Inherit
                        , std_err = Inherit
                        , delegate_ctlc = True
                        }
            (_, _, _, ph) <- createProcess processSpec
            exitCode <- waitForProcess ph
            case exitCode of
                ExitSuccess -> pure ()
                _ -> exitWith exitCode
