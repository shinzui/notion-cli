module NotionCli.Config.Resolve (
    resolveConfig,
) where

import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import NotionCli.Config.ProjectConfig (loadProjectConfig)
import NotionCli.Config.Types
import NotionCli.Config.UserConfig (loadUserConfig)
import NotionCli.Prelude
import System.Environment (lookupEnv)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

-- | Resolve the final config by layering: CLI flag > project config > user default > env var.
resolveConfig :: Maybe Text -> IO ResolvedConfig
resolveConfig mFlagWorkspace = do
    -- Load user config (warn on failure, fall back to defaults)
    userConf <- do
        result <- loadUserConfig
        case result of
            Right cfg -> pure cfg
            Left err -> do
                hPutStrLn stderr $ "Warning: " <> Text.unpack err
                pure defaultUserConfig

    -- Load project config (warn on failure, ignore if absent)
    mProjectWorkspace <- do
        result <- loadProjectConfig
        case result of
            Just (Right pc) -> pure $ Just (workspace pc)
            Just (Left err) -> do
                hPutStrLn stderr $ "Warning: " <> Text.unpack err
                pure Nothing
            Nothing -> pure Nothing

    -- Determine active workspace: flag > project > user default > "default"
    let (activeWorkspace, wsSource) = case mFlagWorkspace of
            Just ws -> (ws, WsFromFlag)
            Nothing -> case mProjectWorkspace of
                Just ws -> (ws, WsFromProject)
                Nothing -> case defaultWorkspace userConf of
                    Just ws -> (ws, WsFromDefault)
                    Nothing -> ("default", WsFromFallback)

    -- Look up workspace in user config
    case Map.lookup activeWorkspace (workspaces userConf) of
        Just WorkspaceConfig{token = wsToken, baseUrl = wsBaseUrl} ->
            pure
                ResolvedConfig
                    { workspaceName = activeWorkspace
                    , token = wsToken
                    , baseUrl = wsBaseUrl
                    , tokenSource = TokenFromConfig
                    , workspaceSource = wsSource
                    }
        Nothing -> do
            -- Fall back to NOTION_TOKEN env var
            mToken <- lookupEnv "NOTION_TOKEN"
            case mToken of
                Just tok ->
                    pure
                        ResolvedConfig
                            { workspaceName = activeWorkspace
                            , token = Text.pack tok
                            , baseUrl = defaultBaseUrl
                            , tokenSource = TokenFromEnv
                            , workspaceSource = wsSource
                            }
                Nothing -> do
                    hPutStrLn stderr $
                        "Error: Workspace '"
                            <> Text.unpack activeWorkspace
                            <> "' not found in config and NOTION_TOKEN is not set."
                    hPutStrLn stderr ""
                    hPutStrLn stderr "To fix this, either:"
                    hPutStrLn stderr "  1. Create a config file at ~/.config/notion-cli/config.kdl"
                    hPutStrLn stderr "  2. Set the NOTION_TOKEN environment variable"
                    exitFailure
