module NotionCli.Commands.Alias.Handler (
    handleAliasCommand,
) where

import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import NotionCli.Alias.Db (countAliases, dbFilePath, getAlias, listAliases, removeAlias, setAlias, withAliasDb)
import NotionCli.Alias.Types (Alias (..), ResourceType (..), resourceTypeToText)
import NotionCli.Commands.Alias.Types
import NotionCli.Config.ProjectConfig (findProjectConfig)
import NotionCli.Config.Types (ConfigSource (..), DataDirSource (..), ResolvedConfig (..), TokenSource (..), WorkspaceSource (..))
import NotionCli.Config.UserConfig (findConfigFile)
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim, sectionHeader)
import System.Directory (doesFileExist, getFileSize)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

handleAliasCommand :: ResolvedConfig -> AliasCommand -> IO ()
handleAliasCommand config = \case
    AliasSet opts -> handleSet config opts
    AliasGet opts -> handleGet config opts
    AliasList -> handleList config
    AliasRemove opts -> handleRemove config opts
    AliasStatus -> handleStatus config

handleSet :: ResolvedConfig -> AliasSetOpts -> IO ()
handleSet config AliasSetOpts{key, resourceRef, description} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
        (resType, resId) = refToTypeAndId resourceRef
    withAliasDb dir $ \conn ->
        setAlias conn ws key resType resId description
    Text.putStrLn $
        "Alias " <> bold ("'" <> key <> "'") <> " set for workspace " <> bold ("'" <> ws <> "'") <> "."

handleGet :: ResolvedConfig -> AliasGetOpts -> IO ()
handleGet config AliasGetOpts{key} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    mAlias <- withAliasDb dir $ \conn -> getAlias conn ws key
    case mAlias of
        Nothing -> do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack key <> "' not found in workspace '" <> Text.unpack ws <> "'."
            exitFailure
        Just alias -> printAlias alias

handleList :: ResolvedConfig -> IO ()
handleList config = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    aliases <- withAliasDb dir $ \conn -> listAliases conn ws
    if null aliases
        then Text.putStrLn $ "No aliases defined for workspace " <> bold ("'" <> ws <> "'") <> "."
        else do
            sectionHeader $ "Aliases for workspace '" <> ws <> "'"
            Text.putStrLn ""
            forM_ aliases $ \Alias{key = k, resourceType = rt, resourceId = rid, description = desc} -> do
                Text.putStrLn $
                    "  "
                        <> bold k
                        <> "  "
                        <> dim (resourceTypeToText rt)
                        <> "  "
                        <> rid
                        <> maybe "" (\d -> "  " <> dim d) desc

handleRemove :: ResolvedConfig -> AliasRemoveOpts -> IO ()
handleRemove config AliasRemoveOpts{key} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    removed <- withAliasDb dir $ \conn -> removeAlias conn ws key
    if removed
        then Text.putStrLn $ "Alias " <> bold ("'" <> key <> "'") <> " removed."
        else do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack key <> "' not found in workspace '" <> Text.unpack ws <> "'."
            exitFailure

printAlias :: Alias -> IO ()
printAlias Alias{key, resourceType, resourceId, description, workspace, createdAt} = do
    Text.putStrLn $ bold "Key:          " <> key
    Text.putStrLn $ bold "Type:         " <> resourceTypeToText resourceType
    Text.putStrLn $ bold "Resource ID:  " <> resourceId
    Text.putStrLn $ bold "Description:  " <> fromMaybe (dim "(none)") description
    Text.putStrLn $ bold "Workspace:    " <> workspace
    Text.putStrLn $ bold "Created:      " <> createdAt

handleStatus :: ResolvedConfig -> IO ()
handleStatus config = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir, dataDirSource = ddSrc, tokenSource = tokSrc, workspaceSource = wsSrc, token = tok} = config
        path = dbFilePath dir

    -- Config section
    sectionHeader "Config"
    Text.putStrLn ""
    mUserFile <- findConfigFile
    case mUserFile of
        Nothing -> Text.putStrLn $ "  User config:     " <> dim "(none)"
        Just (p, source) ->
            Text.putStrLn $
                "  User config:     " <> Text.pack p <> " " <> dim ("(" <> showConfigSource source <> ")")
    mProjectFile <- findProjectConfig
    case mProjectFile of
        Nothing -> Text.putStrLn $ "  Project config:  " <> dim "(none)"
        Just p -> Text.putStrLn $ "  Project config:  " <> Text.pack p
    Text.putStrLn $
        "  Workspace:       " <> bold ws <> " " <> dim ("(" <> showWsSource wsSrc <> ")")
    Text.putStrLn $
        "  Token:           " <> maskToken tok <> " " <> dim ("(" <> showTokenSource tokSrc <> ")")
    Text.putStrLn ""

    -- Alias Database section
    sectionHeader "Alias Database"
    Text.putStrLn ""
    Text.putStrLn $
        "  Data directory:  " <> Text.pack dir <> " " <> dim ("(" <> showDdSource ddSrc <> ")")
    Text.putStrLn $ "  Database:        " <> Text.pack path
    exists <- doesFileExist path
    if exists
        then do
            size <- getFileSize path
            Text.putStrLn $ "  File size:       " <> formatBytes size
            count <- withAliasDb dir $ \conn -> countAliases conn ws
            Text.putStrLn $ "  Aliases:         " <> Text.pack (show count)
        else
            Text.putStrLn $ "  Status:          " <> dim "(database not yet created)"

showConfigSource :: ConfigSource -> Text
showConfigSource ConfigFromEnv = "NOTION_CLI_CONFIG"
showConfigSource ConfigFromXDG = "XDG"

showWsSource :: WorkspaceSource -> Text
showWsSource WsFromFlag = "from --workspace flag"
showWsSource WsFromProject = "from project config"
showWsSource WsFromDefault = "from user config default"
showWsSource WsFromFallback = "fallback"

showTokenSource :: TokenSource -> Text
showTokenSource TokenFromConfig = "from config file"
showTokenSource TokenFromEnv = "from NOTION_TOKEN env var"

showDdSource :: DataDirSource -> Text
showDdSource DataDirFromProject = "from project config"
showDdSource DataDirFromWorkspace = "from workspace config"
showDdSource DataDirFromEnv = "from NOTION_CLI_DATA env var"
showDdSource DataDirFromXDG = "XDG default"

maskToken :: Text -> Text
maskToken t
    | Text.length t <= 8 = Text.replicate (Text.length t) "*"
    | otherwise = Text.take 8 t <> "..."

formatBytes :: Integer -> Text
formatBytes n
    | n < 1024 = Text.pack (show n) <> " B"
    | n < 1024 * 1024 = Text.pack (show (n `div` 1024)) <> " KB"
    | otherwise = Text.pack (show (n `div` (1024 * 1024))) <> " MB"

refToTypeAndId :: ResourceRef -> (ResourceType, Text)
refToTypeAndId = \case
    PageRef rid -> (PageResource, rid)
    DbRef rid -> (DatabaseResource, rid)
    DsRef rid -> (DataSourceResource, rid)
