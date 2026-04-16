module NotionCli.Commands.Group.Handler (
    handleGroupCommand,
) where

import Notion.V1 (Methods)
import NotionCli.Commands.Group.Types
import NotionCli.Config.Types (ResolvedConfig)
import NotionCli.Fzf (FzfConfig)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hPutStrLn, stderr)

handleGroupCommand :: FzfConfig -> ResolvedConfig -> Methods -> GroupCommand -> IO ()
handleGroupCommand _ _ _ = \case
    GroupCreate _ -> notImplemented "group create"
    GroupDelete _ -> notImplemented "group delete"
    GroupList -> notImplemented "group list"
    GroupShow _ -> notImplemented "group show"
    GroupRename _ -> notImplemented "group rename"
    GroupAdd _ -> notImplemented "group add"
    GroupRemove _ -> notImplemented "group remove"
    GroupRefresh _ -> notImplemented "group refresh"

notImplemented :: String -> IO ()
notImplemented cmdName = do
    hPutStrLn stderr $ "Error: '" <> cmdName <> "' is not yet implemented."
    exitWith (ExitFailure 2)
