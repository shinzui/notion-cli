module NotionCli.Config.Types
  ( UserConfig (..),
    WorkspaceConfig (..),
    ProjectConfig (..),
    ResolvedConfig (..),
    ConfigSource (..),
    TokenSource (..),
    WorkspaceSource (..),
    DataDirSource (..),
    CommentDisplayAs (..),
    parseCommentDisplayAs,
    commentDisplayAsText,
    selectCommentDisplayAs,
    defaultBaseUrl,
    defaultUserConfig,
    userConfigDecoder,
    projectConfigDecoder,
  )
where

import Control.Applicative ((<|>))
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (listToMaybe)
import KDL qualified
import NotionCli.Prelude

data UserConfig = UserConfig
  { defaultWorkspace :: !(Maybe Text),
    workspaces :: !(Map Text WorkspaceConfig),
    commandAliases :: !(Map Text Text),
    agentProvider :: !(Maybe Text),
    agentModel :: !(Maybe Text)
  }
  deriving stock (Show, Eq)

data WorkspaceConfig = WorkspaceConfig
  { token :: !Text,
    baseUrl :: !Text,
    dataDir :: !(Maybe Text),
    commentDisplayAs :: !(Maybe CommentDisplayAs)
  }
  deriving stock (Show, Eq)

data ProjectConfig = ProjectConfig
  { defaultWorkspace :: !(Maybe Text),
    dataDir :: !(Maybe Text),
    agentProvider :: !(Maybe Text),
    agentModel :: !(Maybe Text)
  }
  deriving stock (Show, Eq)

data ResolvedConfig = ResolvedConfig
  { workspaceName :: !Text,
    token :: !Text,
    baseUrl :: !Text,
    tokenSource :: !TokenSource,
    workspaceSource :: !WorkspaceSource,
    dataDir :: !FilePath,
    commentDisplayAs :: !(Maybe CommentDisplayAs),
    dataDirSource :: !DataDirSource
  }
  deriving stock (Show, Eq)

data CommentDisplayAs = CommentAsUser | CommentAsIntegration
  deriving stock (Show, Eq)

parseCommentDisplayAs :: Text -> Either Text CommentDisplayAs
parseCommentDisplayAs = \case
  "user" -> Right CommentAsUser
  "integration" -> Right CommentAsIntegration
  value -> Left ("Invalid comment display choice '" <> value <> "'. Expected user or integration.")

commentDisplayAsText :: CommentDisplayAs -> Text
commentDisplayAsText CommentAsUser = "user"
commentDisplayAsText CommentAsIntegration = "integration"

selectCommentDisplayAs :: Maybe CommentDisplayAs -> Maybe CommentDisplayAs -> Maybe CommentDisplayAs
selectCommentDisplayAs flag preference = flag <|> preference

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

data DataDirSource
  = DataDirFromProject
  | DataDirFromWorkspace
  | DataDirFromEnv
  | DataDirFromXDG
  deriving stock (Eq, Show)

defaultBaseUrl :: Text
defaultBaseUrl = "https://api.notion.com/v1"

defaultUserConfig :: UserConfig
defaultUserConfig = UserConfig Nothing Map.empty Map.empty Nothing Nothing

-- | Decoder for the user-level config file.
--
-- Expected KDL format:
--
-- @
-- default-workspace "personal"
--
-- workspace "personal" {
--     token "ntn_xxx"
-- }
--
-- workspace "work" {
--     token "ntn_yyy"
--     base-url "https://api.notion.com/v1"
-- }
--
-- command-alias {
--     pl "page list"
--     cs "comment show"
-- }
--
-- agent {
--     provider "claude-cli"
--     model "sonnet"
-- }
-- @
userConfigDecoder :: KDL.DocumentDecoder UserConfig
userConfigDecoder = KDL.document $ do
  defWs <- KDL.optional $ KDL.argAt @Text "default-workspace"
  wsList <- KDL.many $ KDL.nodeWith "workspace" workspaceEntryDecoder
  cmdAliases <- KDL.option Map.empty $
    KDL.nodeWith "command-alias" $
      KDL.children $ do
        rawMap <- KDL.remainingNodesWith (KDL.arg @Text)
        pure $ Map.mapMaybe listToMaybe rawMap
  (mProv, mMod) <- KDL.option (Nothing, Nothing) $
    KDL.nodeWith "agent" $
      KDL.children $ do
        p <- KDL.optional $ KDL.argAt @Text "provider"
        m <- KDL.optional $ KDL.argAt @Text "model"
        pure (p, m)
  pure
    UserConfig
      { defaultWorkspace = defWs,
        workspaces = Map.fromList wsList,
        commandAliases = cmdAliases,
        agentProvider = mProv,
        agentModel = mMod
      }
  where
    workspaceEntryDecoder :: KDL.NodeDecoder (Text, WorkspaceConfig)
    workspaceEntryDecoder = do
      name <- KDL.arg @Text
      config <- KDL.children $ do
        tok <- KDL.argAt @Text "token"
        url <- KDL.option defaultBaseUrl $ KDL.argAt @Text "base-url"
        ddir <- KDL.optional $ KDL.argAt @Text "data-dir"
        rawDisplay <- KDL.optional $ KDL.argAt @Text "comment-display-as"
        display <- traverse (either KDL.fail pure . parseCommentDisplayAs) rawDisplay
        pure
          WorkspaceConfig
            { token = tok,
              baseUrl = url,
              dataDir = ddir,
              commentDisplayAs = display
            }
      pure (name, config)

-- | Decoder for the project-level config file.
--
-- Expected KDL format:
--
-- @
-- default-workspace "work"
-- data-dir ".ntn"
--
-- agent {
--     provider "codex-cli"
-- }
-- @
--
-- The legacy field name @workspace@ is also accepted. If both are present,
-- @default-workspace@ takes precedence. All fields are optional.
projectConfigDecoder :: KDL.DocumentDecoder ProjectConfig
projectConfigDecoder = KDL.document $ do
  mDefWs <- KDL.optional $ KDL.argAt @Text "default-workspace"
  mLegacyWs <- KDL.optional $ KDL.argAt @Text "workspace"
  ddir <- KDL.optional $ KDL.argAt @Text "data-dir"
  (mProv, mMod) <- KDL.option (Nothing, Nothing) $
    KDL.nodeWith "agent" $
      KDL.children $ do
        p <- KDL.optional $ KDL.argAt @Text "provider"
        m <- KDL.optional $ KDL.argAt @Text "model"
        pure (p, m)
  pure
    ProjectConfig
      { defaultWorkspace = mDefWs <|> mLegacyWs,
        dataDir = ddir,
        agentProvider = mProv,
        agentModel = mMod
      }
