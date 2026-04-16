module NotionCli.Commands.Group.Handler (
    handleGroupCommand,
) where

import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Notion.V1 (Methods)
import NotionCli.Commands.Group.Types
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Group (
    CreateResult (..),
    Group (..),
    RenameGroupResult (..),
    countMembers,
    createGroup,
    deleteGroup,
    listGroups,
    renameGroup,
    withGroupDb,
 )
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim, sectionHeader)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hPutStrLn, stderr)

handleGroupCommand :: FzfConfig -> ResolvedConfig -> Methods -> GroupCommand -> IO ()
handleGroupCommand _fzfConfig config _methods = \case
    GroupCreate opts -> handleCreate config opts
    GroupDelete opts -> handleDelete config opts
    GroupList -> handleList config
    GroupShow _ -> notImplemented "group show"
    GroupRename opts -> handleRename config opts
    GroupAdd _ -> notImplemented "group add"
    GroupRemove _ -> notImplemented "group remove"
    GroupRefresh _ -> notImplemented "group refresh"

handleCreate :: ResolvedConfig -> GroupCreateOpts -> IO ()
handleCreate config GroupCreateOpts{name, description} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    result <- withGroupDb dir $ \conn -> createGroup conn ws name description
    case result of
        CreateOk ->
            Text.putStrLn $
                "Group "
                    <> bold ("'" <> name <> "'")
                    <> " created in workspace "
                    <> bold ("'" <> ws <> "'")
                    <> "."
        CreateAlreadyExists -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack name
                    <> "' already exists in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)

handleDelete :: ResolvedConfig -> GroupDeleteOpts -> IO ()
handleDelete config GroupDeleteOpts{name} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    deleted <- withGroupDb dir $ \conn -> deleteGroup conn ws name
    if deleted
        then
            Text.putStrLn $
                "Group " <> bold ("'" <> name <> "'") <> " deleted."
        else do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack name
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)

handleList :: ResolvedConfig -> IO ()
handleList config = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    rows <- withGroupDb dir $ \conn -> do
        gs <- listGroups conn ws
        forM' gs $ \g@Group{name = gName} -> do
            n <- countMembers conn ws gName
            pure (g, n)
    if null rows
        then
            Text.putStrLn $
                "No groups defined for workspace " <> bold ("'" <> ws <> "'") <> "."
        else do
            sectionHeader $ "Groups for workspace '" <> ws <> "'"
            Text.putStrLn ""
            forM_ rows $ \(Group{name = gName, description}, count) ->
                Text.putStrLn $
                    "  "
                        <> bold gName
                        <> "  ("
                        <> Text.pack (show count)
                        <> " members)"
                        <> maybe "" (\d -> "  " <> dim d) description
  where
    forM' xs f = traverse f xs

handleRename :: ResolvedConfig -> GroupRenameOpts -> IO ()
handleRename config GroupRenameOpts{oldName, newName} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    result <- withGroupDb dir $ \conn -> renameGroup conn ws oldName newName
    case result of
        RenameGroupOk ->
            Text.putStrLn $
                "Group "
                    <> bold ("'" <> oldName <> "'")
                    <> " renamed to "
                    <> bold ("'" <> newName <> "'")
                    <> "."
        RenameGroupOldMissing -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack oldName
                    <> "' not found in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)
        RenameGroupNewExists -> do
            hPutStrLn stderr $
                "Error: Group '"
                    <> Text.unpack newName
                    <> "' already exists in workspace '"
                    <> Text.unpack ws
                    <> "'."
            exitWith (ExitFailure 1)

notImplemented :: String -> IO ()
notImplemented cmdName = do
    hPutStrLn stderr $ "Error: '" <> cmdName <> "' is not yet implemented."
    exitWith (ExitFailure 2)
