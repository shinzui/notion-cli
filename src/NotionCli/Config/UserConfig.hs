module NotionCli.Config.UserConfig (
    findConfigFile,
    loadUserConfig,
) where

import KDL qualified
import NotionCli.Config.Types
import NotionCli.Prelude
import System.Directory (XdgDirectory (..), doesFileExist, getXdgDirectory)
import System.Environment (lookupEnv)
import System.FilePath ((</>))

{- | Find the user config file by checking locations in priority order.

1. @NOTION_CLI_CONFIG@ environment variable (if set and file exists)
2. @~\/.config\/notion-cli\/config.kdl@ (XDG config directory)

Returns the file path and its source, or 'Nothing' if no config file exists.
-}
findConfigFile :: IO (Maybe (FilePath, ConfigSource))
findConfigFile = do
    mEnvPath <- lookupEnv "NOTION_CLI_CONFIG"
    case mEnvPath of
        Just envPath -> do
            envExists <- doesFileExist envPath
            if envExists
                then pure (Just (envPath, ConfigFromEnv))
                else findXDGConfig
        Nothing -> findXDGConfig
  where
    findXDGConfig :: IO (Maybe (FilePath, ConfigSource))
    findXDGConfig = do
        xdgDir <- getXdgDirectory XdgConfig "notion-cli"
        let xdgPath = xdgDir </> "config.kdl"
        xdgExists <- doesFileExist xdgPath
        if xdgExists
            then pure (Just (xdgPath, ConfigFromXDG))
            else pure Nothing

{- | Load the user config from disk.

Returns 'Right' 'defaultUserConfig' if no config file is found.
Returns 'Left' with an error message if the file exists but cannot be parsed.
-}
loadUserConfig :: IO (Either Text UserConfig)
loadUserConfig = do
    mPath <- findConfigFile
    case mPath of
        Nothing -> pure $ Right defaultUserConfig
        Just (path, _source) -> do
            result <- KDL.decodeFileWith userConfigDecoder path
            case result of
                Left err -> pure $ Left $ KDL.renderDecodeError err
                Right config -> pure $ Right config
