{-# LANGUAGE OverloadedRecordDot #-}

module NotionCli.Commands.Agent.Completion (
    AgentProvider (..),
    AgentModelConfig (..),
    defaultAgentModelConfig,
    providerFromText,
    providerToText,
    AgentCompletionRequest (..),
    buildBaikaiModel,
    registerAgentProviders,
    runAgentCompletion,
    responseText,
) where

import Baikai qualified
import Baikai.Provider.Claude.Api qualified as ClaudeApi
import Baikai.Provider.Claude.Cli qualified as ClaudeCli
import Baikai.Provider.OpenAI.Api qualified as OpenAIApi
import Baikai.Provider.OpenAI.Cli qualified as CodexCli
import Control.Exception (try)
import Data.Text qualified as Text
import Data.Vector qualified as V
import NotionCli.Prelude

data AgentProvider
    = AgentProviderClaudeCli
    | AgentProviderCodexCli
    | AgentProviderAnthropic
    | AgentProviderOpenAI
    deriving stock (Eq, Show)

data AgentModelConfig = AgentModelConfig
    { agentProvider :: !AgentProvider
    , agentModel :: !(Maybe Text)
    }
    deriving stock (Eq, Show)

defaultAgentModelConfig :: AgentModelConfig
defaultAgentModelConfig =
    AgentModelConfig
        { agentProvider = AgentProviderClaudeCli
        , agentModel = Nothing
        }

providerFromText :: Text -> Either Text AgentProvider
providerFromText raw =
    case Text.toLower (Text.strip raw) of
        "claude-cli" -> Right AgentProviderClaudeCli
        "codex-cli" -> Right AgentProviderCodexCli
        "anthropic" -> Right AgentProviderAnthropic
        "openai" -> Right AgentProviderOpenAI
        _ ->
            Left $
                "Unknown agent provider: "
                    <> raw
                    <> ". Accepted values are: claude-cli, codex-cli, anthropic, openai."

providerToText :: AgentProvider -> Text
providerToText p = case p of
    AgentProviderClaudeCli -> "claude-cli"
    AgentProviderCodexCli -> "codex-cli"
    AgentProviderAnthropic -> "anthropic"
    AgentProviderOpenAI -> "openai"

buildBaikaiModel :: AgentModelConfig -> Baikai.Model
buildBaikaiModel cfg = case cfg.agentProvider of
    AgentProviderClaudeCli ->
        (baseCliModel cfg)
            { Baikai.api = Baikai.AnthropicMessagesCli
            , Baikai.provider = "anthropic"
            , Baikai.name = maybe "Claude CLI default" id cfg.agentModel
            }
    AgentProviderCodexCli ->
        (baseCliModel cfg)
            { Baikai.api = Baikai.OpenAICompletionsCli
            , Baikai.provider = "openai"
            , Baikai.name = maybe "Codex CLI default" id cfg.agentModel
            }
    AgentProviderAnthropic ->
        Baikai._Model
            { Baikai.modelId = maybe "claude-sonnet-4-6" id cfg.agentModel
            , Baikai.name = maybe "Claude Sonnet 4.6" id cfg.agentModel
            , Baikai.api = Baikai.AnthropicMessages
            , Baikai.provider = "anthropic"
            , Baikai.baseUrl = "https://api.anthropic.com"
            }
    AgentProviderOpenAI ->
        Baikai._Model
            { Baikai.modelId = maybe "gpt-4o-mini" id cfg.agentModel
            , Baikai.name = maybe "GPT-4o Mini" id cfg.agentModel
            , Baikai.api = Baikai.OpenAIChatCompletions
            , Baikai.provider = "openai"
            , Baikai.baseUrl = "https://api.openai.com"
            }
  where
    baseCliModel c =
        Baikai._Model
            { Baikai.modelId = maybe "" id c.agentModel
            , Baikai.contextWindow = 0
            , Baikai.maxOutputTokens = 0
            }

registerAgentProviders :: IO ()
registerAgentProviders = do
    ClaudeCli.register
    CodexCli.register
    ClaudeApi.register
    OpenAIApi.register

data AgentCompletionRequest = AgentCompletionRequest
    { completionSystemPrompt :: !Text
    , completionInitialPrompt :: !(Maybe Text)
    , completionModelConfig :: !AgentModelConfig
    }
    deriving stock (Eq, Show)

runAgentCompletion :: AgentCompletionRequest -> IO (Either Text Text)
runAgentCompletion req = do
    registerAgentProviders
    let model = buildBaikaiModel req.completionModelConfig
        ctx =
            Baikai._Context
                { Baikai.systemPrompt = Just req.completionSystemPrompt
                , Baikai.messages =
                    maybe V.empty (V.singleton . Baikai.user) req.completionInitialPrompt
                , Baikai.tools = V.empty
                }
    result <- try (Baikai.completeRequest model ctx Baikai._Options) :: IO (Either Baikai.BaikaiError Baikai.Response)
    pure $ case result of
        Left err -> Left (Text.pack (show err))
        Right resp ->
            let body = responseText resp
             in if Text.null (Text.strip body)
                    then Left "Provider returned no assistant text."
                    else Right body

responseText :: Baikai.Response -> Text
responseText =
    Text.intercalate "\n"
        . V.toList
        . V.mapMaybe assistantText
        . Baikai.flattenAssistantBlocks
  where
    assistantText (Baikai.AssistantText (Baikai.TextContent t)) = Just t
    assistantText _ = Nothing
