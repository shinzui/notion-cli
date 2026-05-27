{-# LANGUAGE OverloadedRecordDot #-}

module NotionCli.Commands.Agent.Config (
    AgentConfigInputs (..),
    agentProviderEnvVar,
    agentModelEnvVar,
    agentProviderConfigKey,
    agentModelConfigKey,
    resolveAgentModelConfig,
    loadAgentModelConfig,
) where

import Data.Text qualified as Text
import NotionCli.Commands.Agent.Completion (
    AgentModelConfig (..),
    defaultAgentModelConfig,
    providerFromText,
 )
import NotionCli.Commands.Agent.Types (AssistOpts (..))
import NotionCli.Config.ProjectConfig (loadProjectConfig)
import NotionCli.Config.Types qualified as Config
import NotionCli.Config.UserConfig (loadUserConfig)
import NotionCli.Prelude
import System.Environment (lookupEnv)

agentProviderEnvVar :: String
agentProviderEnvVar = "NTN_AGENT_PROVIDER"

agentModelEnvVar :: String
agentModelEnvVar = "NTN_AGENT_MODEL"

agentProviderConfigKey :: Text
agentProviderConfigKey = "agent.provider"

agentModelConfigKey :: Text
agentModelConfigKey = "agent.model"

data AgentConfigInputs = AgentConfigInputs
    { cliProvider :: !(Maybe Text)
    , cliModel :: !(Maybe Text)
    , envProvider :: !(Maybe Text)
    , envModel :: !(Maybe Text)
    , projectProvider :: !(Maybe Text)
    , projectModel :: !(Maybe Text)
    , userProvider :: !(Maybe Text)
    , userModel :: !(Maybe Text)
    }
    deriving stock (Eq, Show)

resolveAgentModelConfig :: AgentConfigInputs -> Either Text AgentModelConfig
resolveAgentModelConfig inputs = do
    let providerCandidate =
            firstNonBlank
                [ inputs.cliProvider
                , inputs.envProvider
                , inputs.projectProvider
                , inputs.userProvider
                ]
        modelCandidate =
            firstNonBlank
                [ inputs.cliModel
                , inputs.envModel
                , inputs.projectModel
                , inputs.userModel
                ]
    prov <- case providerCandidate of
        Nothing -> Right defaultAgentModelConfig.agentProvider
        Just raw -> providerFromText raw
    Right AgentModelConfig{agentProvider = prov, agentModel = modelCandidate}

loadAgentModelConfig :: AssistOpts -> IO (Either Text AgentModelConfig)
loadAgentModelConfig opts = do
    envProv <- fmap Text.pack <$> lookupEnv agentProviderEnvVar
    envMod <- fmap Text.pack <$> lookupEnv agentModelEnvVar
    mUser <- loadUserConfig
    mProject <- loadProjectConfig
    let userProv = case mUser of
            Right u -> u.agentProvider
            Left _ -> Nothing
        userMod = case mUser of
            Right u -> u.agentModel
            Left _ -> Nothing
        projProv = case mProject of
            Just (_, Right p) -> (p :: Config.ProjectConfig).agentProvider
            _ -> Nothing
        projMod = case mProject of
            Just (_, Right p) -> (p :: Config.ProjectConfig).agentModel
            _ -> Nothing
    pure $
        resolveAgentModelConfig
            AgentConfigInputs
                { cliProvider = opts.agentProvider
                , cliModel = opts.agentModel
                , envProvider = envProv
                , envModel = envMod
                , projectProvider = projProv
                , projectModel = projMod
                , userProvider = userProv
                , userModel = userMod
                }

firstNonBlank :: [Maybe Text] -> Maybe Text
firstNonBlank = foldr step Nothing
  where
    step Nothing acc = acc
    step (Just t) acc
        | Text.null (Text.strip t) = acc
        | otherwise = Just t
