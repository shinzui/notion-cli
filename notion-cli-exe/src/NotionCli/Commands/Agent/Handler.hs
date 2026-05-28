{-# LANGUAGE OverloadedRecordDot #-}
{-# LANGUAGE TemplateHaskell #-}

module NotionCli.Commands.Agent.Handler (
    handleAgentCommand,
) where

import Baikai.Interactive (
    CodexApprovalPolicy (CodexApprovalOnRequest),
    CodexSandboxMode (CodexWorkspaceWrite),
    InteractiveLaunchRequest (..),
    InteractiveLaunchResult (..),
    InteractiveSafety (ClaudeAllowedTools, CodexSandbox),
 )
import Baikai.Provider.Claude.Interactive (
    defaultClaudeInteractiveConfig,
    launchClaudeInteractive,
 )
import Baikai.Provider.OpenAI.Interactive (
    defaultCodexInteractiveConfig,
    launchCodexInteractive,
 )
import Control.Monad (filterM)
import Data.FileEmbed (embedStringFile)
import Data.Text qualified as Text
import Data.Text.IO qualified as TIO
import NotionCli.Commands.Agent.Completion (
    AgentModelConfig (..),
    AgentProvider (..),
    providerToText,
    registerAgentProviders,
 )
import NotionCli.Commands.Agent.Config (loadAgentModelConfig)
import NotionCli.Commands.Agent.Types (AgentCommand (..), AssistOpts (..))
import NotionCli.Commands.Help.Handler (helpTopics)
import NotionCli.Commands.Help.Types (HelpTopic (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Prelude
import System.Directory (doesDirectoryExist, findExecutable, getCurrentDirectory, getHomeDirectory)
import System.Exit (ExitCode (..), exitFailure, exitWith)
import System.FilePath ((</>))

defaultAssistPrompt :: Text
defaultAssistPrompt = $(embedStringFile "src/NotionCli/Commands/Agent/prompts/assist.md")

handleAgentCommand :: ResolvedConfig -> AgentCommand -> IO ()
handleAgentCommand config (AgentAssist opts) = do
    resolved <- loadAgentModelConfig opts
    case resolved of
        Left err -> do
            TIO.putStrLn $ "Error: " <> err
            exitFailure
        Right modelConfig -> do
            let prompt = buildAssistPrompt config
            addDirs <- agentDirsForSession
            if opts.debug
                then do
                    TIO.putStrLn $
                        "resolved provider: "
                            <> providerToText modelConfig.agentProvider
                            <> case modelConfig.agentModel of
                                Just m -> " (model: " <> m <> ")"
                                Nothing -> " (model: <default>)"
                    TIO.putStrLn ""
                    TIO.putStrLn prompt
                else launchConfiguredAgent modelConfig addDirs prompt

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

agentDirsForSession :: IO [FilePath]
agentDirsForSession = do
    home <- getHomeDirectory
    cwd <- getCurrentDirectory
    let userAgentDir = home </> ".config" </> "ntn" </> "agents"
        projectAgentDir = cwd </> ".ntn" </> "agents"
    filterM doesDirectoryExist [userAgentDir, projectAgentDir]

launchConfiguredAgent :: AgentModelConfig -> [FilePath] -> Text -> IO ()
launchConfiguredAgent modelConfig addDirs prompt = do
    registerAgentProviders
    case modelConfig.agentProvider of
        AgentProviderClaudeCli ->
            launchClaudeViaBaikai modelConfig.agentModel addDirs prompt
        AgentProviderCodexCli ->
            launchCodexViaBaikai modelConfig.agentModel addDirs prompt
        AgentProviderAnthropic -> do
            TIO.putStrLn $
                "Error: --provider anthropic uses the HTTP API path,"
                    <> " which is not available for `ntn agent assist`."
                    <> " Use --provider claude-cli (default) or --provider codex-cli"
                    <> " for an interactive session."
            exitFailure
        AgentProviderOpenAI -> do
            TIO.putStrLn $
                "Error: --provider openai uses the HTTP API path,"
                    <> " which is not available for `ntn agent assist`."
                    <> " Use --provider codex-cli or --provider claude-cli (default)"
                    <> " for an interactive session."
            exitFailure

launchClaudeViaBaikai :: Maybe Text -> [FilePath] -> Text -> IO ()
launchClaudeViaBaikai mModel addDirs prompt = do
    mClaude <- findExecutable "claude"
    case mClaude of
        Nothing -> do
            TIO.putStrLn $
                "Error: 'claude' not found on PATH."
                    <> " Install Claude Code (https://docs.anthropic.com/en/docs/claude-code)"
                    <> " to use this command, or pass --provider codex-cli."
            exitFailure
        Just _ -> do
            cwd <- getCurrentDirectory
            result <-
                launchClaudeInteractive
                    defaultClaudeInteractiveConfig
                    InteractiveLaunchRequest
                        { systemPrompt = Just prompt
                        , userPrompt = ""
                        , model = mModel
                        , workingDir = Just cwd
                        , extraDirs = addDirs
                        , safety =
                            ClaudeAllowedTools
                                [ "Read"
                                , "Edit"
                                , "Write"
                                , "Bash(ntn *)"
                                , "Bash(cat *)"
                                , "Bash(echo *)"
                                ]
                        , extraArgs = ["--permission-mode", "plan"]
                        }
            case result.exitCode of
                ExitSuccess -> pure ()
                code -> exitWith code

launchCodexViaBaikai :: Maybe Text -> [FilePath] -> Text -> IO ()
launchCodexViaBaikai mModel addDirs prompt = do
    mCodex <- findExecutable "codex"
    case mCodex of
        Nothing -> do
            TIO.putStrLn $
                "Error: 'codex' not found on PATH."
                    <> " Install the OpenAI Codex CLI to use --provider codex-cli,"
                    <> " or pass --provider claude-cli (the default)."
            exitFailure
        Just _ -> do
            cwd <- getCurrentDirectory
            result <-
                launchCodexInteractive
                    defaultCodexInteractiveConfig
                    InteractiveLaunchRequest
                        { systemPrompt = Just prompt
                        , userPrompt = ""
                        , model = mModel
                        , workingDir = Just cwd
                        , extraDirs = addDirs
                        , safety =
                            CodexSandbox CodexWorkspaceWrite CodexApprovalOnRequest
                        , extraArgs = []
                        }
            case result.exitCode of
                ExitSuccess -> pure ()
                code -> exitWith code
