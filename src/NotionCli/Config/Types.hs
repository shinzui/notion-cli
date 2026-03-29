module NotionCli.Config.Types (
    UserConfig (..),
    WorkspaceConfig (..),
    ProjectConfig (..),
    ResolvedConfig (..),
    ConfigSource (..),
    TokenSource (..),
    WorkspaceSource (..),
    defaultBaseUrl,
    defaultUserConfig,
    userConfigDecoder,
    projectConfigDecoder,
) where

import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import KDL qualified
import NotionCli.Prelude

data UserConfig = UserConfig
    { defaultWorkspace :: !(Maybe Text)
    , workspaces :: !(Map Text WorkspaceConfig)
    }
    deriving stock (Show, Eq)

data WorkspaceConfig = WorkspaceConfig
    { token :: !Text
    , baseUrl :: !Text
    }
    deriving stock (Show, Eq)

data ProjectConfig = ProjectConfig
    { workspace :: !Text
    }
    deriving stock (Show, Eq)

data ResolvedConfig = ResolvedConfig
    { workspaceName :: !Text
    , token :: !Text
    , baseUrl :: !Text
    , tokenSource :: !TokenSource
    , workspaceSource :: !WorkspaceSource
    }
    deriving stock (Show, Eq)

data ConfigSource
    = ConfigFromEnv
    | ConfigFromXDG
    deriving stock (Eq, Show)

data TokenSource
    = TokenFromConfig
    | TokenFromEnv
    deriving stock (Eq, Show)

data WorkspaceSource
    = WsFromFlag
    | WsFromProject
    | WsFromDefault
    | WsFromFallback
    deriving stock (Eq, Show)

defaultBaseUrl :: Text
defaultBaseUrl = "https://api.notion.com/v1"

defaultUserConfig :: UserConfig
defaultUserConfig = UserConfig Nothing Map.empty

{- | Decoder for the user-level config file.

Expected KDL format:

@
default-workspace "personal"

workspace "personal" {
    token "ntn_xxx"
}

workspace "work" {
    token "ntn_yyy"
    base-url "https://api.notion.com/v1"
}
@
-}
userConfigDecoder :: KDL.DocumentDecoder UserConfig
userConfigDecoder = KDL.document $ do
    defWs <- KDL.optional $ KDL.argAt @Text "default-workspace"
    wsList <- KDL.many $ KDL.nodeWith "workspace" workspaceEntryDecoder
    pure
        UserConfig
            { defaultWorkspace = defWs
            , workspaces = Map.fromList wsList
            }
  where
    workspaceEntryDecoder :: KDL.NodeDecoder (Text, WorkspaceConfig)
    workspaceEntryDecoder = do
        name <- KDL.arg @Text
        config <- KDL.children $ do
            tok <- KDL.argAt @Text "token"
            url <- KDL.option defaultBaseUrl $ KDL.argAt @Text "base-url"
            pure
                WorkspaceConfig
                    { token = tok
                    , baseUrl = url
                    }
        pure (name, config)

{- | Decoder for the project-level config file.

Expected KDL format:

@
workspace "work"
@
-}
projectConfigDecoder :: KDL.DocumentDecoder ProjectConfig
projectConfigDecoder = KDL.document $ do
    ws <- KDL.argAt @Text "workspace"
    pure ProjectConfig{workspace = ws}
