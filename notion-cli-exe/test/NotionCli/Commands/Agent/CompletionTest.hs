{-# LANGUAGE OverloadedRecordDot #-}

module NotionCli.Commands.Agent.CompletionTest (tests) where

import Baikai qualified
import Data.Text qualified as Text
import NotionCli.Commands.Agent.Completion
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, testCase, (@?=))

tests :: TestTree
tests =
    testGroup
        "Agent.Completion"
        [ providerParsing
        , modelConstruction
        , defaultConfig
        ]

providerParsing :: TestTree
providerParsing =
    testGroup
        "providerFromText"
        [ testCase "parses known providers" $ do
            providerFromText "claude-cli" @?= Right AgentProviderClaudeCli
            providerFromText "codex-cli" @?= Right AgentProviderCodexCli
            providerFromText "anthropic" @?= Right AgentProviderAnthropic
            providerFromText "openai" @?= Right AgentProviderOpenAI
        , testCase "is case-insensitive and trims whitespace" $ do
            providerFromText "  CLAUDE-CLI  " @?= Right AgentProviderClaudeCli
            providerFromText "Codex-Cli" @?= Right AgentProviderCodexCli
        , testCase "rejects unknown values with a helpful error" $
            case providerFromText "llama" of
                Left err ->
                    assertBool "error lists all accepted values" $
                        Text.isInfixOf "claude-cli" err
                            && Text.isInfixOf "codex-cli" err
                            && Text.isInfixOf "anthropic" err
                            && Text.isInfixOf "openai" err
                Right _ -> assertBool "expected Left" False
        , testCase "providerToText is the inverse on round-trip" $ do
            let roundTrip p = providerFromText (providerToText p)
            roundTrip AgentProviderClaudeCli @?= Right AgentProviderClaudeCli
            roundTrip AgentProviderCodexCli @?= Right AgentProviderCodexCli
            roundTrip AgentProviderAnthropic @?= Right AgentProviderAnthropic
            roundTrip AgentProviderOpenAI @?= Right AgentProviderOpenAI
        ]

modelConstruction :: TestTree
modelConstruction =
    testGroup
        "buildBaikaiModel"
        [ testCase "ClaudeCli uses AnthropicMessagesCli with empty modelId when unset" $ do
            let m = buildBaikaiModel (AgentModelConfig AgentProviderClaudeCli Nothing)
            m.api @?= Baikai.AnthropicMessagesCli
            m.provider @?= "anthropic"
            m.modelId @?= ""
        , testCase "ClaudeCli forwards explicit model" $ do
            let m = buildBaikaiModel (AgentModelConfig AgentProviderClaudeCli (Just "sonnet"))
            m.modelId @?= "sonnet"
        , testCase "CodexCli uses OpenAICompletionsCli" $ do
            let m = buildBaikaiModel (AgentModelConfig AgentProviderCodexCli (Just "gpt-5"))
            m.api @?= Baikai.OpenAICompletionsCli
            m.provider @?= "openai"
            m.modelId @?= "gpt-5"
        , testCase "Anthropic uses the HTTP API tag and a default model" $ do
            let m = buildBaikaiModel (AgentModelConfig AgentProviderAnthropic Nothing)
            m.api @?= Baikai.AnthropicMessages
            m.modelId @?= "claude-sonnet-4-6"
        , testCase "OpenAI uses the HTTP API tag and a default model" $ do
            let m = buildBaikaiModel (AgentModelConfig AgentProviderOpenAI Nothing)
            m.api @?= Baikai.OpenAIChatCompletions
            m.modelId @?= "gpt-4o-mini"
        ]

defaultConfig :: TestTree
defaultConfig =
    testCase "defaultAgentModelConfig is claude-cli with no model" $ do
        agentProvider defaultAgentModelConfig @?= AgentProviderClaudeCli
        agentModel defaultAgentModelConfig @?= Nothing
