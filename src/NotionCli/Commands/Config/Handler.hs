module NotionCli.Commands.Config.Handler (
    handleConfigCommand,
) where

import Data.Map.Strict qualified as Map
import Data.Text qualified as Text
import Data.Text.IO qualified as TIO
import NotionCli.Commands.Config.Types
import NotionCli.Config.ProjectConfig (findProjectConfig)
import NotionCli.Config.Resolve (resolveConfig)
import NotionCli.Config.Types
import NotionCli.Config.UserConfig (findConfigFile, loadUserConfig)
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim)

handleConfigCommand :: Maybe Text -> ConfigCommand -> IO ()
handleConfigCommand mWorkspace ConfigShow = showConfig mWorkspace
handleConfigCommand _mWorkspace ConfigAliases = showCommandAliases

showConfig :: Maybe Text -> IO ()
showConfig mWorkspace = do
    -- Show config file locations
    TIO.putStrLn $ bold "Config files:"
    mUserFile <- findConfigFile
    case mUserFile of
        Nothing -> TIO.putStrLn $ "  User config: " <> dim "(none)"
        Just (path, source) ->
            TIO.putStrLn $
                "  User config: " <> Text.pack path <> " " <> dim ("(" <> showSource source <> ")")

    mProjectFile <- findProjectConfig
    case mProjectFile of
        Nothing -> TIO.putStrLn $ "  Project config: " <> dim "(none)"
        Just path -> TIO.putStrLn $ "  Project config: " <> Text.pack path

    TIO.putStrLn ""

    -- Show workspaces from user config
    TIO.putStrLn $ bold "Workspaces:"
    mUserConf <- loadUserConfigSafe
    case mUserConf of
        Nothing -> TIO.putStrLn $ "  " <> dim "(none defined)"
        Just userConf ->
            if Map.null (workspaces userConf)
                then TIO.putStrLn $ "  " <> dim "(none defined)"
                else forM_ (Map.keys (workspaces userConf)) $ \name ->
                    TIO.putStrLn $ "  " <> name

    TIO.putStrLn ""

    -- Show resolved config
    resolved <- resolveConfig mWorkspace
    let ResolvedConfig
            { workspaceName = wsName
            , token = resolvedToken
            , tokenSource = tokSource
            , workspaceSource = wsSource
            , dataDir = resolvedDataDir
            , dataDirSource = resolvedDdSource
            } = resolved
    TIO.putStrLn $ bold "Active workspace:"
    TIO.putStrLn $
        "  "
            <> wsName
            <> " "
            <> dim ("(" <> showWsSource wsSource <> ")")

    TIO.putStrLn ""
    TIO.putStrLn $ bold "Token:"
    TIO.putStrLn $
        "  "
            <> maskToken resolvedToken
            <> " "
            <> dim ("(" <> showTokenSource tokSource <> ")")

    TIO.putStrLn ""
    TIO.putStrLn $ bold "Data directory:"
    TIO.putStrLn $
        "  "
            <> Text.pack resolvedDataDir
            <> " "
            <> dim ("(" <> showDdSource resolvedDdSource <> ")")

showCommandAliases :: IO ()
showCommandAliases = do
    mUserConf <- loadUserConfigSafe
    case mUserConf of
        Nothing -> TIO.putStrLn "No command aliases configured."
        Just userConf ->
            let aliases = commandAliases userConf
             in if Map.null aliases
                    then TIO.putStrLn "No command aliases configured."
                    else do
                        let maxKeyLen = maximum $ map Text.length $ Map.keys aliases
                        mapM_
                            ( \(name, expansion) ->
                                TIO.putStrLn $
                                    Text.justifyLeft (maxKeyLen + 2) ' ' name <> "= " <> expansion
                            )
                            (Map.toAscList aliases)

loadUserConfigSafe :: IO (Maybe UserConfig)
loadUserConfigSafe = do
    result <- loadUserConfig
    case result of
        Right cfg -> pure $ Just cfg
        Left _ -> pure Nothing

showSource :: ConfigSource -> Text
showSource ConfigFromEnv = "NOTION_CLI_CONFIG"
showSource ConfigFromXDG = "XDG"

showWsSource :: WorkspaceSource -> Text
showWsSource WsFromFlag = "from --workspace flag"
showWsSource WsFromProject = "from project config"
showWsSource WsFromDefault = "from user config default"
showWsSource WsFromFallback = "fallback"

showTokenSource :: TokenSource -> Text
showTokenSource TokenFromConfig = "from config file"
showTokenSource TokenFromEnv = "from NOTION_TOKEN env var"

maskToken :: Text -> Text
maskToken t
    | Text.length t <= 8 = Text.replicate (Text.length t) "*"
    | otherwise = Text.take 8 t <> "..."

showDdSource :: DataDirSource -> Text
showDdSource DataDirFromProject = "from project config"
showDdSource DataDirFromWorkspace = "from workspace config"
showDdSource DataDirFromEnv = "from NOTION_CLI_DATA env var"
showDdSource DataDirFromXDG = "XDG default"
