module NotionCli.Config.ProjectConfig (
    findProjectConfig,
    loadProjectConfig,
) where

import KDL qualified
import NotionCli.Config.Types
import NotionCli.Prelude
import System.Directory (doesFileExist, getCurrentDirectory)
import System.FilePath (takeDirectory, (</>))

{- | Walk up the directory tree looking for @.notion-cli.kdl@.

Starts from the current working directory and checks each parent directory
until the filesystem root is reached. Returns the path of the first match.
-}
findProjectConfig :: IO (Maybe FilePath)
findProjectConfig = do
    cwd <- getCurrentDirectory
    searchUp cwd
  where
    searchUp :: FilePath -> IO (Maybe FilePath)
    searchUp dir = do
        let candidate = dir </> ".notion-cli.kdl"
        exists <- doesFileExist candidate
        if exists
            then pure (Just candidate)
            else do
                let parent = takeDirectory dir
                if parent == dir
                    then pure Nothing
                    else searchUp parent

{- | Load the project config from disk.

Returns 'Nothing' if no @.notion-cli.kdl@ is found in the directory tree.
Returns @Just (path, Left err)@ if the file exists but cannot be parsed.
Returns @Just (path, Right config)@ on success. The path is included so
callers can resolve relative paths (e.g. @data-dir@) against the config
file's parent directory.
-}
loadProjectConfig :: IO (Maybe (FilePath, Either Text ProjectConfig))
loadProjectConfig = do
    mPath <- findProjectConfig
    case mPath of
        Nothing -> pure Nothing
        Just path -> do
            result <- KDL.decodeFileWith projectConfigDecoder path
            case result of
                Left err -> pure $ Just (path, Left $ KDL.renderDecodeError err)
                Right config -> pure $ Just (path, Right config)
