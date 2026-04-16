module NotionCli.Fzf.AliasSelector (
    formatAliasCandidate,
    selectAlias,
    selectAliasAmong,
    resolveWithFzf,
    resolveWithFzfAmong,
) where

import Data.Text qualified as Text
import NotionCli.Alias.Db (listAliases, withAliasDb)
import NotionCli.Alias.Resolve (resolveIdOrAliasAmong)
import NotionCli.Alias.Types (Alias (..), ResourceType (..), resourceTypeToText)
import NotionCli.Fzf (Candidate (..), FzfConfig, FzfOpts, FzfResult (..), isFzfAvailable, runFzf, withAnsi, withHeight, withNoSort, withPrompt)
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

{- | Format an alias as an FZF candidate.

Display: bold key, dim type, dim truncated ID, dim description (if present).
-}
formatAliasCandidate :: Alias -> Candidate Alias
formatAliasCandidate alias =
    Candidate
        { candidateDisplay = display
        , candidateValue = alias
        }
  where
    display =
        bold (key alias)
            <> "  "
            <> dim (resourceTypeToText (resourceType alias))
            <> "  "
            <> dim (Text.take 12 (resourceId alias) <> "...")
            <> maybe "" (\d -> "  " <> dim d) (description alias)

-- | Default FZF options for the alias picker.
defaultAliasOpts :: [ResourceType] -> FzfOpts
defaultAliasOpts allowedTypes =
    withPrompt prompt <> withHeight "40%" <> withAnsi <> withNoSort
  where
    prompt = promptLabel allowedTypes <> " alias> "

promptLabel :: [ResourceType] -> Text
promptLabel = \case
    [] -> ""
    ts -> Text.intercalate "/" (map resourceTypeToText ts)

-- | Show an FZF picker with aliases filtered to a single type (or all when 'Nothing').
selectAlias :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> IO (FzfResult Alias)
selectAlias fzfConfig dir workspace mResourceType =
    selectAliasAmong fzfConfig dir workspace (maybe [] pure mResourceType)

-- | Show an FZF picker with aliases filtered to any of the given types (or all when []).
selectAliasAmong :: FzfConfig -> FilePath -> Text -> [ResourceType] -> IO (FzfResult Alias)
selectAliasAmong fzfConfig dir workspace allowedTypes = do
    allAliases <- withAliasDb dir $ \conn -> listAliases conn workspace
    let filtered = case allowedTypes of
            [] -> allAliases
            ts -> filter (\a -> resourceType a `elem` ts) allAliases
        candidates = map formatAliasCandidate filtered
    runFzf fzfConfig (defaultAliasOpts allowedTypes) candidates

{- | Resolve a resource ID, falling back to FZF alias selection when no ID is provided.

Three-way dispatch:

1. @Just idText@ — delegate to 'resolveIdOrAlias' (existing behavior).
2. @Nothing@ with fzf available — show alias picker, return selected alias's resource ID.
3. @Nothing@ without fzf — print error and exit.
-}
resolveWithFzf :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> Maybe Text -> IO Text
resolveWithFzf fzfConfig dir workspace mResourceType =
    resolveWithFzfAmong fzfConfig dir workspace (maybe [] pure mResourceType)

-- | 'resolveWithFzf' with a list of allowed resource types (empty = any).
resolveWithFzfAmong :: FzfConfig -> FilePath -> Text -> [ResourceType] -> Maybe Text -> IO Text
resolveWithFzfAmong _ dir workspace allowedTypes (Just idText) =
    resolveIdOrAliasAmong dir workspace allowedTypes idText
resolveWithFzfAmong fzfConfig dir workspace allowedTypes Nothing
    | isFzfAvailable fzfConfig = do
        result <- selectAliasAmong fzfConfig dir workspace allowedTypes
        case result of
            FzfSelected alias -> pure $ resourceId alias
            FzfNoMatch -> do
                hPutStrLn stderr $ noAliasesMessage allowedTypes
                exitFailure
            FzfCancelled -> exitFailure
            FzfError msg -> do
                hPutStrLn stderr $ "Error: " <> Text.unpack msg
                exitFailure
    | otherwise = do
        hPutStrLn stderr $ noIdMessage allowedTypes
        exitFailure

noAliasesMessage :: [ResourceType] -> String
noAliasesMessage allowedTypes =
    let typeStr = case allowedTypes of
            [] -> ""
            ts -> Text.unpack (Text.intercalate "/" (map resourceTypeToText ts)) <> " "
     in "No "
            <> typeStr
            <> "aliases configured. Create one with:\n  ntn alias set KEY --"
            <> flagForType allowedTypes
            <> " UUID"

noIdMessage :: [ResourceType] -> String
noIdMessage allowedTypes =
    let typeStr = case allowedTypes of
            [] -> "ID or alias"
            ts -> Text.unpack (Text.intercalate "/" (map resourceTypeToText ts)) <> " ID or alias"
     in typeStr <> " is required. Install fzf for interactive selection: https://github.com/junegunn/fzf"

flagForType :: [ResourceType] -> String
flagForType = \case
    (PageResource : _) -> "page"
    (DatabaseResource : _) -> "database"
    (DataSourceResource : _) -> "data-source"
    (ViewResource : _) -> "view"
    [] -> "page"
