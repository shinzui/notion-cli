module NotionCli.Commands.Alias.Handler (
    handleAliasCommand,
) where

import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import NotionCli.Alias.Db (getAlias, listAliases, removeAlias, setAlias, withAliasDb)
import NotionCli.Alias.Types (Alias (..), ResourceType (..), resourceTypeToText)
import NotionCli.Commands.Alias.Types
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim, sectionHeader)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

handleAliasCommand :: ResolvedConfig -> AliasCommand -> IO ()
handleAliasCommand config = \case
    AliasSet opts -> handleSet config opts
    AliasGet opts -> handleGet config opts
    AliasList -> handleList config
    AliasRemove opts -> handleRemove config opts

handleSet :: ResolvedConfig -> AliasSetOpts -> IO ()
handleSet config AliasSetOpts{key, resourceRef, description} = do
    let ws = workspaceName config
        (resType, resId) = refToTypeAndId resourceRef
    withAliasDb $ \conn ->
        setAlias conn ws key resType resId description
    Text.putStrLn $
        "Alias " <> bold ("'" <> key <> "'") <> " set for workspace " <> bold ("'" <> ws <> "'") <> "."

handleGet :: ResolvedConfig -> AliasGetOpts -> IO ()
handleGet config AliasGetOpts{key} = do
    let ws = workspaceName config
    mAlias <- withAliasDb $ \conn -> getAlias conn ws key
    case mAlias of
        Nothing -> do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack key <> "' not found in workspace '" <> Text.unpack ws <> "'."
            exitFailure
        Just alias -> printAlias alias

handleList :: ResolvedConfig -> IO ()
handleList config = do
    let ws = workspaceName config
    aliases <- withAliasDb $ \conn -> listAliases conn ws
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
    removed <- withAliasDb $ \conn -> removeAlias conn ws key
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

refToTypeAndId :: ResourceRef -> (ResourceType, Text)
refToTypeAndId = \case
    PageRef rid -> (PageResource, rid)
    DbRef rid -> (DatabaseResource, rid)
    DsRef rid -> (DataSourceResource, rid)
