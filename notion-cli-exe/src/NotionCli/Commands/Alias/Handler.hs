module NotionCli.Commands.Alias.Handler (
    handleAliasCommand,
) where

import Control.Exception (SomeException, try)
import Control.Monad (foldM)
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy qualified as LBS
import Data.ByteString.Lazy.Char8 qualified as LBS8
import Data.Map.Strict qualified
import Data.Text qualified as Text
import Data.Text.Encoding qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.DataSources (DataSourceObject (..))
import Notion.V1.Databases (DatabaseObject (..))
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.Pagination (paginateAll)
import Notion.V1.PropertyValue (PropertyValue (..))
import Notion.V1.Search (SearchResult (..), parseSearchResults, _SearchRequest)
import Notion.V1.Search qualified as Search
import NotionCli.Alias.Db (RenameResult (..), countAliases, dbFilePath, getAlias, listAliases, removeAlias, renameAlias, setAlias, withAliasDb)
import NotionCli.Alias.Slug (toSlug)
import NotionCli.Alias.Types (Alias (..), ResourceType (..), resourceTypeFromText, resourceTypeToText)
import NotionCli.Alias.Types qualified as Alias
import NotionCli.Client (withNotionClient)
import NotionCli.Commands.Alias.Types
import NotionCli.Config.ProjectConfig (findProjectConfig)
import NotionCli.Config.Types (ConfigSource (..), DataDirSource (..), ResolvedConfig (..), TokenSource (..), WorkspaceSource (..))
import NotionCli.Config.UserConfig (findConfigFile)
import NotionCli.Fzf (Candidate (..), FzfConfig, FzfResult (..), isFzfAvailable, runFzf, withAnsi, withHeader, withHeight, withNoSort, withPrompt)
import NotionCli.Fzf.AliasSelector (selectAlias)
import NotionCli.Prelude
import NotionCli.Pretty (bold, dim, sectionHeader)
import NotionCli.RichText (extractPlainText, extractTitle)
import NotionCli.Url (extractIdFromUrl, looksLikeNotionUrl)
import System.Directory (doesFileExist, getFileSize)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)

handleAliasCommand :: FzfConfig -> ResolvedConfig -> AliasCommand -> IO ()
handleAliasCommand fzfConfig config = \case
    AliasSet opts -> handleSet fzfConfig config opts
    AliasGet opts -> handleGet fzfConfig config opts
    AliasList -> handleList config
    AliasRemove opts -> handleRemove fzfConfig config opts
    AliasRename opts -> handleRename config opts
    AliasExport opts -> handleExport config opts
    AliasImport opts -> handleImport config opts
    AliasStatus -> handleStatus config

handleSet :: FzfConfig -> ResolvedConfig -> AliasSetOpts -> IO ()
handleSet fzfConfig config AliasSetOpts{key = mKey, resourceSource, description, skipValidation} =
    case resourceSource of
        DirectSource resourceRef -> do
            k <- case mKey of
                Just k -> pure k
                Nothing -> do
                    hPutStrLn stderr "Error: KEY argument is required when using --page, --database, or --data-source."
                    exitFailure
            let ws = workspaceName config
                ResolvedConfig{dataDir = dir} = config
                (resType, resId) = normalizeDirectRef resourceRef
            if skipValidation
                then do
                    withAliasDb dir $ \conn ->
                        setAlias conn ws k resType resId description
                    Text.putStrLn $
                        "Alias " <> bold ("'" <> k <> "'") <> " set for workspace " <> bold ("'" <> ws <> "'") <> "."
                else do
                    title <- withNotionClient config $ \methods ->
                        validateDirectResource methods resType resId
                    withAliasDb dir $ \conn ->
                        setAlias conn ws k resType resId description
                    Text.putStrLn $
                        "Alias "
                            <> bold ("'" <> k <> "'")
                            <> " set -> "
                            <> resourceTypeToText resType
                            <> " "
                            <> dim (Text.take 12 resId <> "...")
                            <> " ("
                            <> title
                            <> ")"
        SearchSource query mPick -> handleSetFromSearch fzfConfig config mKey query mPick description

{- | Map a 'ResourceRef' to its 'ResourceType' and canonical 32-hex resource ID.

If the input looks like a Notion share URL, the ID is extracted from it.
Otherwise the input is returned unchanged — downstream validation (or the user)
will catch malformed IDs.
-}
normalizeDirectRef :: ResourceRef -> (ResourceType, Text)
normalizeDirectRef = \case
    PageRef rid -> (PageResource, normalizeId rid)
    DbRef rid -> (DatabaseResource, normalizeId rid)
    DsRef rid -> (DataSourceResource, normalizeId rid)
  where
    normalizeId raw
        | looksLikeNotionUrl raw = fromMaybe raw (extractIdFromUrl raw)
        | otherwise = raw

{- | Fetch the resource from Notion to confirm it exists and return its title.

On any failure — 404, auth error, network — print an error that names both the
resource ID and the underlying cause, then exit. The alias database is left
untouched because the caller only invokes 'setAlias' after this action succeeds.
-}
validateDirectResource :: Methods -> ResourceType -> Text -> IO Text
validateDirectResource methods resType resId = do
    result <- try @SomeException fetchTitle
    case result of
        Right title -> pure title
        Left err -> do
            hPutStrLn stderr $
                "Error: Notion rejected the "
                    <> resourceTypeToText' resType
                    <> " lookup for '"
                    <> Text.unpack resId
                    <> "'."
            hPutStrLn stderr $ "  " <> show err
            hPutStrLn stderr "Alias was not saved. Use --no-validate to skip this check."
            exitFailure
  where
    uuid = UUID resId
    fetchTitle = case resType of
        PageResource -> do
            PageObject{properties = props} <- retrievePage methods uuid
            pure (extractPageTitleFromProps props)
        DatabaseResource -> do
            DatabaseObject{title = dbTitle} <- retrieveDatabase methods uuid
            pure (titleOrUntitled (extractTitle dbTitle))
        DataSourceResource -> do
            DataSourceObject{title = dsTitle} <- retrieveDataSource methods uuid
            pure (titleOrUntitled (extractTitle dsTitle))
        ViewResource -> do
            hPutStrLn stderr "Internal error: view aliases cannot be set with --page/--database/--data-source."
            exitFailure
    resourceTypeToText' = Text.unpack . resourceTypeToText
    titleOrUntitled t = if Text.null t then "(untitled)" else t

handleSetFromSearch :: FzfConfig -> ResolvedConfig -> Maybe Text -> Text -> Maybe Int -> Maybe Text -> IO ()
handleSetFromSearch fzfConfig config mKey query mPick description = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    withNotionClient config $ \methods -> do
        rawValues <-
            paginateAll $ \cursor ->
                search
                    methods
                    _SearchRequest
                        { Search.query = Just query
                        , Search.filter = Nothing
                        , Search.startCursor = cursor
                        , Search.pageSize = Just 100
                        , Search.sort = Nothing
                        }
        let parsed = parseSearchResults List{results = rawValues, hasMore = False, nextCursor = Nothing, type_ = Nothing, object = Nothing}
        when (Vector.null parsed) $ do
            hPutStrLn stderr $ "No resources found matching '" <> Text.unpack query <> "'."
            exitFailure
        selected <- case mPick of
            Just n -> do
                when (n < 1 || n > Vector.length parsed) $ do
                    hPutStrLn stderr $
                        "Error: --pick " <> show n <> " is out of range. Found " <> show (Vector.length parsed) <> " result(s)."
                    exitFailure
                pure $ parsed Vector.! (n - 1)
            Nothing ->
                if Vector.length parsed == 1
                    then pure $ Vector.head parsed
                    else
                        if isFzfAvailable fzfConfig
                            then do
                                let candidates = Vector.toList $ Vector.map formatSearchCandidate parsed
                                    opts =
                                        withPrompt "select resource> "
                                            <> withHeader ("Search: " <> query)
                                            <> withHeight "40%"
                                            <> withAnsi
                                            <> withNoSort
                                fzfResult <- runFzf fzfConfig opts candidates
                                case fzfResult of
                                    FzfSelected r -> pure r
                                    FzfCancelled -> exitFailure
                                    FzfNoMatch -> do
                                        hPutStrLn stderr "No match selected."
                                        exitFailure
                                    FzfError msg -> do
                                        hPutStrLn stderr $ "Error: " <> Text.unpack msg
                                        exitFailure
                            else do
                                Text.putStrLn $ "Multiple matches for " <> bold ("'" <> query <> "'") <> ":"
                                Text.putStrLn ""
                                Vector.iforM_ parsed $ \i result -> do
                                    let (rTitle, rType, UUID rId) = searchResultInfo result
                                        idx = Text.pack (show (i + 1))
                                        truncId = Text.take 12 rId <> "..."
                                    Text.putStrLn $
                                        "  " <> bold idx <> ". " <> rTitle <> "  " <> dim (resourceTypeToText rType) <> "  " <> dim truncId
                                Text.putStrLn ""
                                Text.putStrLn $ "Re-run with " <> bold "--pick N" <> " to select a result."
                                exitFailure
        let (title, resType, UUID resId) = searchResultInfo selected
            k = case mKey of
                Just key -> key
                Nothing -> toSlug title
        withAliasDb dir $ \conn ->
            setAlias conn ws k resType resId description
        Text.putStrLn $
            "Alias "
                <> bold ("'" <> k <> "'")
                <> " set -> "
                <> resourceTypeToText resType
                <> " "
                <> dim (Text.take 12 resId <> "...")
                <> " ("
                <> title
                <> ")"

searchResultInfo :: SearchResult -> (Text, ResourceType, UUID)
searchResultInfo (PageResult PageObject{id = pid, properties = props}) =
    let title = extractPageTitleFromProps props
     in (title, PageResource, pid)
searchResultInfo (DataSourceResult DataSourceObject{id = dsId, title = dsTitle}) =
    (extractTitle dsTitle, DataSourceResource, dsId)

formatSearchCandidate :: SearchResult -> Candidate SearchResult
formatSearchCandidate result =
    Candidate
        { candidateDisplay = display
        , candidateValue = result
        }
  where
    (rTitle, rType, UUID rId) = searchResultInfo result
    display =
        rTitle
            <> "  "
            <> dim (resourceTypeToText rType)
            <> "  "
            <> dim (Text.take 12 rId <> "...")

extractPageTitleFromProps :: Data.Map.Strict.Map Text PropertyValue -> Text
extractPageTitleFromProps props =
    case filter isTitleProp (Data.Map.Strict.elems props) of
        (TitleValue _ rts : _) ->
            let t = extractPlainText rts
             in if Text.null t then "(untitled)" else t
        _ -> "(untitled)"
  where
    isTitleProp (TitleValue _ _) = True
    isTitleProp _ = False

handleExport :: ResolvedConfig -> AliasExportOpts -> IO ()
handleExport config AliasExportOpts{exportFormat} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    aliases <- withAliasDb dir $ \conn -> listAliases conn ws
    case exportFormat of
        JsonFormat -> do
            let entries = map aliasToEntry aliases
            LBS8.putStrLn $ Aeson.Pretty.encodePretty entries
        TsvFormat ->
            forM_ aliases $ \Alias{key = k, resourceType = rt, resourceId = rid, description = desc} ->
                Text.putStrLn $
                    k <> "\t" <> resourceTypeToText rt <> "\t" <> rid <> "\t" <> fromMaybe "" desc

handleImport :: ResolvedConfig -> AliasImportOpts -> IO ()
handleImport config AliasImportOpts{importFile = file, dryRun, overwrite} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    content <- if file == "-" then LBS.getContents else LBS.readFile file
    entries <- case parseImportData content of
        Left err -> do
            hPutStrLn stderr $ "Error parsing import file: " <> err
            exitFailure
        Right es -> pure es
    when (null entries) $ do
        hPutStrLn stderr "No aliases found in import file."
        exitFailure
    imported <- withAliasDb dir $ \conn ->
        foldM
            ( \acc AliasEntry{entryKey = k, entryType = rt, entryId = rid, entryDescription = desc} ->
                case resourceTypeFromText rt of
                    Nothing -> do
                        hPutStrLn stderr $ "Warning: skipping alias '" <> Text.unpack k <> "' with unknown type '" <> Text.unpack rt <> "'."
                        pure acc
                    Just resType -> do
                        mExisting <- getAlias conn ws k
                        case mExisting of
                            Just _ | not overwrite -> do
                                Text.putStrLn $ dim $ "  Skipping '" <> k <> "' (already exists)"
                                pure acc
                            _ ->
                                if dryRun
                                    then do
                                        Text.putStrLn $ "  Would import: " <> bold k <> "  " <> dim rt <> "  " <> rid
                                        pure (acc + 1)
                                    else do
                                        setAlias conn ws k resType rid desc
                                        pure (acc + 1)
            )
            (0 :: Int)
            entries
    if dryRun
        then Text.putStrLn $ "\n" <> Text.pack (show imported) <> " alias(es) would be imported."
        else Text.putStrLn $ Text.pack (show imported) <> " alias(es) imported for workspace " <> bold ("'" <> ws <> "'") <> "."

aliasToEntry :: Alias -> AliasEntry
aliasToEntry Alias{key = k, resourceType = rt, resourceId = rid, description = desc} =
    AliasEntry
        { entryKey = k
        , entryType = resourceTypeToText rt
        , entryId = rid
        , entryDescription = desc
        }

parseImportData :: LBS.ByteString -> Either String [AliasEntry]
parseImportData content
    | LBS.null stripped = Right []
    | isJsonArray stripped = case Aeson.eitherDecode content of
        Left err -> Left err
        Right entries -> Right entries
    | otherwise = parseTsv (Text.decodeUtf8 (LBS.toStrict content))
  where
    stripped = LBS.dropWhile (\b -> b == 0x20 || b == 0x0A || b == 0x0D || b == 0x09) content
    isJsonArray bs = not (LBS.null bs) && LBS.head bs == 0x5B -- '['

parseTsv :: Text -> Either String [AliasEntry]
parseTsv t =
    let ls = filter (not . Text.null) (Text.lines t)
     in mapM parseTsvLine ls

parseTsvLine :: Text -> Either String AliasEntry
parseTsvLine line =
    case Text.splitOn "\t" line of
        [k, rt, rid] ->
            Right AliasEntry{entryKey = k, entryType = rt, entryId = rid, entryDescription = Nothing}
        [k, rt, rid, desc] ->
            Right AliasEntry{entryKey = k, entryType = rt, entryId = rid, entryDescription = if Text.null desc then Nothing else Just desc}
        _ -> Left $ "Invalid TSV line: " <> Text.unpack line

handleGet :: FzfConfig -> ResolvedConfig -> AliasGetOpts -> IO ()
handleGet fzfConfig config AliasGetOpts{key = mKey} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    k <- resolveAliasKey fzfConfig dir ws Nothing mKey
    mAlias <- withAliasDb dir $ \conn -> getAlias conn ws k
    case mAlias of
        Nothing -> do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack k <> "' not found in workspace '" <> Text.unpack ws <> "'."
            exitFailure
        Just alias -> printAlias alias

handleList :: ResolvedConfig -> IO ()
handleList config = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    aliases <- withAliasDb dir $ \conn -> listAliases conn ws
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

handleRemove :: FzfConfig -> ResolvedConfig -> AliasRemoveOpts -> IO ()
handleRemove fzfConfig config AliasRemoveOpts{key = mKey} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    k <- resolveAliasKey fzfConfig dir ws Nothing mKey
    removed <- withAliasDb dir $ \conn -> removeAlias conn ws k
    if removed
        then Text.putStrLn $ "Alias " <> bold ("'" <> k <> "'") <> " removed."
        else do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack k <> "' not found in workspace '" <> Text.unpack ws <> "'."
            exitFailure

handleRename :: ResolvedConfig -> AliasRenameOpts -> IO ()
handleRename config AliasRenameOpts{oldKey, newKey} = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir} = config
    result <- withAliasDb dir $ \conn -> renameAlias conn ws oldKey newKey
    case result of
        RenameOk ->
            Text.putStrLn $
                "Alias " <> bold ("'" <> oldKey <> "'") <> " renamed to " <> bold ("'" <> newKey <> "'") <> "."
        RenameOldNotFound -> do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack oldKey <> "' not found in workspace '" <> Text.unpack ws <> "'."
            exitFailure
        RenameNewExists -> do
            hPutStrLn stderr $
                "Alias '" <> Text.unpack newKey <> "' already exists in workspace '" <> Text.unpack ws <> "'."
            exitFailure

printAlias :: Alias -> IO ()
printAlias Alias{key, resourceType, resourceId, description, workspace, createdAt} = do
    Text.putStrLn $ bold "Key:          " <> key
    Text.putStrLn $ bold "Type:         " <> resourceTypeToText resourceType
    Text.putStrLn $ bold "Resource ID:  " <> resourceId
    Text.putStrLn $ bold "Description:  " <> fromMaybe (dim "(none)") description
    Text.putStrLn $ bold "Workspace:    " <> workspace
    Text.putStrLn $ bold "Created:      " <> createdAt

handleStatus :: ResolvedConfig -> IO ()
handleStatus config = do
    let ws = workspaceName config
        ResolvedConfig{dataDir = dir, dataDirSource = ddSrc, tokenSource = tokSrc, workspaceSource = wsSrc, token = tok} = config
        path = dbFilePath dir

    -- Config section
    sectionHeader "Config"
    Text.putStrLn ""
    mUserFile <- findConfigFile
    case mUserFile of
        Nothing -> Text.putStrLn $ "  User config:     " <> dim "(none)"
        Just (p, source) ->
            Text.putStrLn $
                "  User config:     " <> Text.pack p <> " " <> dim ("(" <> showConfigSource source <> ")")
    mProjectFile <- findProjectConfig
    case mProjectFile of
        Nothing -> Text.putStrLn $ "  Project config:  " <> dim "(none)"
        Just p -> Text.putStrLn $ "  Project config:  " <> Text.pack p
    Text.putStrLn $
        "  Workspace:       " <> bold ws <> " " <> dim ("(" <> showWsSource wsSrc <> ")")
    Text.putStrLn $
        "  Token:           " <> maskToken tok <> " " <> dim ("(" <> showTokenSource tokSrc <> ")")
    Text.putStrLn ""

    -- Alias Database section
    sectionHeader "Alias Database"
    Text.putStrLn ""
    Text.putStrLn $
        "  Data directory:  " <> Text.pack dir <> " " <> dim ("(" <> showDdSource ddSrc <> ")")
    Text.putStrLn $ "  Database:        " <> Text.pack path
    exists <- doesFileExist path
    if exists
        then do
            size <- getFileSize path
            Text.putStrLn $ "  File size:       " <> formatBytes size
            count <- withAliasDb dir $ \conn -> countAliases conn ws
            Text.putStrLn $ "  Aliases:         " <> Text.pack (show count)
        else
            Text.putStrLn $ "  Status:          " <> dim "(database not yet created)"

showConfigSource :: ConfigSource -> Text
showConfigSource ConfigFromEnv = "NTN_CONFIG"
showConfigSource ConfigFromXDG = "XDG"

showWsSource :: WorkspaceSource -> Text
showWsSource WsFromFlag = "from --workspace flag"
showWsSource WsFromProject = "from project config"
showWsSource WsFromDefault = "from user config default"
showWsSource WsFromFallback = "fallback"

showTokenSource :: TokenSource -> Text
showTokenSource TokenFromConfig = "from config file"
showTokenSource TokenFromEnv = "from NOTION_TOKEN env var"

showDdSource :: DataDirSource -> Text
showDdSource DataDirFromProject = "from project config"
showDdSource DataDirFromWorkspace = "from workspace config"
showDdSource DataDirFromEnv = "from NTN_DATA env var"
showDdSource DataDirFromXDG = "XDG default"

maskToken :: Text -> Text
maskToken t
    | Text.length t <= 8 = Text.replicate (Text.length t) "*"
    | otherwise = Text.take 8 t <> "..."

formatBytes :: Integer -> Text
formatBytes n
    | n < 1024 = Text.pack (show n) <> " B"
    | n < 1024 * 1024 = Text.pack (show (n `div` 1024)) <> " KB"
    | otherwise = Text.pack (show (n `div` (1024 * 1024))) <> " MB"

-- | Resolve an alias key, falling back to FZF selection when no key is provided.
resolveAliasKey :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> Maybe Text -> IO Text
resolveAliasKey _ _ _ _ (Just k) = pure k
resolveAliasKey fzfConfig dir ws mResourceType Nothing
    | isFzfAvailable fzfConfig = do
        result <- selectAlias fzfConfig dir ws mResourceType
        case result of
            FzfSelected alias -> pure $ Alias.key alias
            FzfNoMatch -> do
                hPutStrLn stderr "No aliases configured."
                exitFailure
            FzfCancelled -> exitFailure
            FzfError msg -> do
                hPutStrLn stderr $ "Error: " <> Text.unpack msg
                exitFailure
    | otherwise = do
        hPutStrLn stderr "Alias key is required. Install fzf for interactive selection: https://github.com/junegunn/fzf"
        exitFailure
