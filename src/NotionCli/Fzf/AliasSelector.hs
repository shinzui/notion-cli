module NotionCli.Fzf.AliasSelector (
    formatAliasCandidate,
    selectAlias,
    resolveWithFzf,
) where

import Data.Text qualified as Text
import NotionCli.Alias.Db (listAliases, withAliasDb)
import NotionCli.Alias.Resolve (resolveIdOrAlias)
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
defaultAliasOpts :: Maybe ResourceType -> FzfOpts
defaultAliasOpts mResourceType =
    withPrompt prompt <> withHeight "40%" <> withAnsi <> withNoSort
  where
    prompt = case mResourceType of
        Just PageResource -> "page alias> "
        Just DatabaseResource -> "database alias> "
        Just DataSourceResource -> "data-source alias> "
        Just ViewResource -> "view alias> "
        Nothing -> "alias> "

-- | Show an FZF picker with aliases, optionally filtered by resource type.
selectAlias :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> IO (FzfResult Alias)
selectAlias fzfConfig dir workspace mResourceType = do
    allAliases <- withAliasDb dir $ \conn -> listAliases conn workspace
    let filtered = case mResourceType of
            Just t -> filter (\a -> resourceType a == t) allAliases
            Nothing -> allAliases
        candidates = map formatAliasCandidate filtered
    runFzf fzfConfig (defaultAliasOpts mResourceType) candidates

{- | Resolve a resource ID, falling back to FZF alias selection when no ID is provided.

Three-way dispatch:

1. @Just idText@ — delegate to 'resolveIdOrAlias' (existing behavior).
2. @Nothing@ with fzf available — show alias picker, return selected alias's resource ID.
3. @Nothing@ without fzf — print error and exit.
-}
resolveWithFzf :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> Maybe Text -> IO Text
resolveWithFzf _ dir workspace mResourceType (Just idText) =
    resolveIdOrAlias dir workspace mResourceType idText
resolveWithFzf fzfConfig dir workspace mResourceType Nothing
    | isFzfAvailable fzfConfig = do
        result <- selectAlias fzfConfig dir workspace mResourceType
        case result of
            FzfSelected alias -> pure $ resourceId alias
            FzfNoMatch -> do
                hPutStrLn stderr $ noAliasesMessage mResourceType
                exitFailure
            FzfCancelled -> exitFailure
            FzfError msg -> do
                hPutStrLn stderr $ "Error: " <> Text.unpack msg
                exitFailure
    | otherwise = do
        hPutStrLn stderr $ noIdMessage mResourceType
        exitFailure

noAliasesMessage :: Maybe ResourceType -> String
noAliasesMessage mResourceType =
    let typeStr = case mResourceType of
            Just PageResource -> "page "
            Just DatabaseResource -> "database "
            Just DataSourceResource -> "data-source "
            Just ViewResource -> "view "
            Nothing -> ""
     in "No "
            <> typeStr
            <> "aliases configured. Create one with:\n  notion-cli alias set KEY --"
            <> flagForType mResourceType
            <> " UUID"

noIdMessage :: Maybe ResourceType -> String
noIdMessage mResourceType =
    let typeStr = case mResourceType of
            Just PageResource -> "page ID or alias"
            Just DatabaseResource -> "database ID or alias"
            Just DataSourceResource -> "data source ID or alias"
            Just ViewResource -> "view ID or alias"
            Nothing -> "ID or alias"
     in typeStr <> " is required. Install fzf for interactive selection: https://github.com/junegunn/fzf"

flagForType :: Maybe ResourceType -> String
flagForType (Just PageResource) = "page"
flagForType (Just DatabaseResource) = "database"
flagForType (Just DataSourceResource) = "data-source"
flagForType (Just ViewResource) = "view"
flagForType Nothing = "page"
