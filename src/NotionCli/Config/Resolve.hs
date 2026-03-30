module NotionCli.Config.Resolve (
    resolveConfig,
) where

import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import NotionCli.Config.ProjectConfig (loadProjectConfig)
import NotionCli.Config.Types
import NotionCli.Config.UserConfig (findConfigFile, loadUserConfig)
import NotionCli.Prelude
import System.Directory (XdgDirectory (..), getXdgDirectory)
import System.Environment (lookupEnv)
import System.Exit (exitFailure)
import System.FilePath (isRelative, takeDirectory, (</>))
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
    (mProjectPath, mProjectWorkspace, mProjectDataDir) <- do
        result <- loadProjectConfig
        case result of
            Just (path, Right ProjectConfig{defaultWorkspace = mWs, dataDir = dd}) ->
                pure (Just path, mWs, dd)
            Just (_path, Left err) -> do
                hPutStrLn stderr $ "Warning: " <> Text.unpack err
                pure (Nothing, Nothing, Nothing)
            Nothing -> pure (Nothing, Nothing, Nothing)

    -- Determine active workspace: flag > project > user default > "default"
    let UserConfig{defaultWorkspace = mUserDefault} = userConf
        (activeWorkspace, wsSource) = case mFlagWorkspace of
            Just ws -> (ws, WsFromFlag)
            Nothing -> case mProjectWorkspace of
                Just ws -> (ws, WsFromProject)
                Nothing -> case mUserDefault of
                    Just ws -> (ws, WsFromDefault)
                    Nothing -> ("default", WsFromFallback)

    -- Look up workspace in user config
    let mWsConfig = Map.lookup activeWorkspace (workspaces userConf)
        mWsDataDir = mWsConfig >>= (\WorkspaceConfig{dataDir = dd} -> dd)

    -- Resolve data directory: project config > workspace config > env var > XDG default
    (resolvedDataDir, ddSource) <- resolveDataDir mProjectPath mProjectDataDir mWsDataDir

    case mWsConfig of
        Just WorkspaceConfig{token = wsToken, baseUrl = wsBaseUrl} ->
            pure
                ResolvedConfig
                    { workspaceName = activeWorkspace
                    , token = wsToken
                    , baseUrl = wsBaseUrl
                    , tokenSource = TokenFromConfig
                    , workspaceSource = wsSource
                    , dataDir = resolvedDataDir
                    , dataDirSource = ddSource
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
                            , dataDir = resolvedDataDir
                            , dataDirSource = ddSource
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

resolveDataDir :: Maybe FilePath -> Maybe Text -> Maybe Text -> IO (FilePath, DataDirSource)
resolveDataDir mProjectPath mProjectDataDir mWsDataDir =
    case mProjectDataDir of
        Just dd -> do
            let dir = resolveRelative mProjectPath (Text.unpack dd)
            pure (dir, DataDirFromProject)
        Nothing -> case mWsDataDir of
            Just dd -> do
                mUserPath <- findConfigFile
                let configDir = case mUserPath of
                        Just (p, _) -> takeDirectory p
                        Nothing -> "."
                let dir =
                        if isRelative (Text.unpack dd)
                            then configDir </> Text.unpack dd
                            else Text.unpack dd
                pure (dir, DataDirFromWorkspace)
            Nothing -> do
                mEnvPath <- lookupEnv "NOTION_CLI_DATA"
                case mEnvPath of
                    Just envPath -> pure (envPath, DataDirFromEnv)
                    Nothing -> do
                        xdgDir <- getXdgDirectory XdgData "notion-cli"
                        pure (xdgDir, DataDirFromXDG)

resolveRelative :: Maybe FilePath -> FilePath -> FilePath
resolveRelative mBasePath relPath
    | isRelative relPath = case mBasePath of
        Just basePath -> takeDirectory basePath </> relPath
        Nothing -> relPath
    | otherwise = relPath
