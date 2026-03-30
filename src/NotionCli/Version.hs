{-# LANGUAGE CPP #-}
{-# LANGUAGE TemplateHaskell #-}

module NotionCli.Version (
    appVersion,
    appVersionWithGit,
    gitCommitShort,
)
where

import Data.Text (Text, pack)
import Data.Version (showVersion)
import GitHash (GitInfo, giHash, tGitInfoCwdTry)
import Paths_notion_cli (version)

-- | Base version from .cabal file
appVersion :: Text
appVersion = pack (showVersion version)

-- | Git info embedded at compile time via Template Haskell.
gitInfo :: Either String GitInfo
gitInfo = $$tGitInfoCwdTry

-- | Fallback git hash injected via CPP for Nix builds where .git is absent.
nixGitHash :: Maybe Text
#ifdef GIT_HASH
nixGitHash = Just GIT_HASH
#else
nixGitHash = Nothing
#endif

-- | Short git commit hash (first 7 characters).
gitCommitShort :: Maybe Text
gitCommitShort = case gitInfo of
    Right gi -> Just $ pack $ take 7 $ giHash gi
    Left _ -> nixGitHash

-- | Full version string, e.g. "notion-cli v0.1.0.0 (a1b2c3d)"
appVersionWithGit :: Text
appVersionWithGit = "notion-cli v" <> appVersion <> commitSuffix
  where
    commitSuffix = maybe "" (\c -> " (" <> c <> ")") gitCommitShort
