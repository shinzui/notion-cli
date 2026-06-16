module NotionCli.Commands.DataSource.Handler (
    handleDataSourceCommand,
) where

import Control.Exception (SomeException, fromException, throwIO, try)
import Data.Foldable (for_)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as TextIO
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.DataSources (DataSourceObject (..))
import Notion.V1.DataSources qualified as DataSources
import Notion.V1.Databases (DataSource (..), DatabaseObject (..))
import Notion.V1.Error (NotionError)
import Notion.V1.Error qualified as Notion
import Notion.V1.Filter (Filter (..), PropertyCondition (..), SelectCondition (..), Sort (..), StatusCondition (..), TimestampType (..))
import Notion.V1.Filter qualified as F
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Pagination (paginateAll)
import Notion.V1.Properties (SelectOption (..))
import Notion.V1.Search (SearchRequest (..), dataSourceFilter, parseSearchResults, _SearchRequest)
import Notion.V1.Views (ViewObject (..))
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.DataSource.Filter (buildFilters)
import NotionCli.Commands.DataSource.Print (printDataSource, printDataSourceJson, printQueryResults, printQueryResultsJson, printSchemaUpdateResult, printSearchResults, printSearchResultsJson, printViews, printViewsJson)
import NotionCli.Commands.DataSource.SchemaParse (buildPropertySchema, parseSelectOption, renameSchema, schemaOptions, setSchemaOptions)
import NotionCli.Commands.DataSource.Types (DSAddOptionOpts (..), DSAddPropOpts (..), DSGetOpts (..), DSQueryOpts (..), DSRemovePropOpts (..), DSRenamePropOpts (..), DSSearchOpts (..), DSViewsOpts (..), DataSourceCommand (..), FilterLogic (..), SortDir (..), SortSpec (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import Numeric.Natural (Natural)
import System.Exit (exitFailure)
import System.IO (stderr)

handleDataSourceCommand :: FzfConfig -> ResolvedConfig -> Methods -> DataSourceCommand -> IO ()
handleDataSourceCommand fzfConfig config methods = \case
    DSGet DSGetOpts{dataSourceId = mDataSourceId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        ds <- retrieveDataSourceSmart methods resolvedId
        case outputFormat of
            Json -> printDataSourceJson ds
            _ -> printDataSource ds
    DSQuery DSQueryOpts{dataSourceId = mDataSourceId, outputFormat, filterStatus, filterSelect, sorts = sortSpecs, whereExprs, filterLogic, limit = mLimit} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        -- Legacy filters (--filter-status, --filter)
        let statusFilters = case filterStatus of
                Nothing -> []
                Just val -> [PropertyFilter "Status" (StatusCondition (StatusEquals val))]
            selectFilters = map (\(k, v) -> PropertyFilter k (SelectCondition (SelectEquals v))) (Map.toList filterSelect)
            legacyFilters = statusFilters <> selectFilters
        -- Schema-aware filters (--where)
        schemaFilters <- case whereExprs of
            [] -> pure []
            _ -> do
                DataSourceObject{properties = schema} <- retrieveDataSource methods (UUID resolvedId)
                case buildFilters schema whereExprs of
                    Left err -> do
                        TextIO.hPutStrLn stderr ("Error: " <> err)
                        exitFailure
                    Right fs -> pure fs
        -- Merge all filters
        let allFilters = legacyFilters <> schemaFilters
            mFilter = case allFilters of
                [] -> Nothing
                [f] -> Just f
                fs -> case filterLogic of
                    LogicAnd -> Just (And fs)
                    LogicOr -> Just (Or fs)
        -- Sorts
        let mSorts = case sortSpecs of
                [] -> Nothing
                specs -> Just (map convertSort specs)
        pages <- case mLimit of
            Nothing ->
                paginateAll $ \cursor ->
                    queryDataSource
                        methods
                        (UUID resolvedId)
                        DataSources.QueryDataSource
                            { filter = mFilter
                            , sorts = mSorts
                            , startCursor = cursor
                            , pageSize = Just 100
                            , inTrash = Nothing
                            , filterProperties = Nothing
                            }
            Just n ->
                paginateUpTo n $ \cursor remaining ->
                    queryDataSource
                        methods
                        (UUID resolvedId)
                        DataSources.QueryDataSource
                            { filter = mFilter
                            , sorts = mSorts
                            , startCursor = cursor
                            , pageSize = Just (min 100 remaining)
                            , inTrash = Nothing
                            , filterProperties = Nothing
                            }
        case outputFormat of
            Json -> printQueryResultsJson pages
            _ -> printQueryResults pages
    DSViews DSViewsOpts{dataSourceId = mDataSourceId, jsonOutput, includeLinked} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        let dsUuid = UUID resolvedId
        views <-
            if includeLinked
                then do
                    partialViews <-
                        paginateAll $ \cursor ->
                            listViews methods Nothing (Just dsUuid) cursor Nothing
                    Vector.mapM (\ViewObject{id = vid} -> retrieveView methods vid) partialViews
                else do
                    ds <- retrieveDataSource methods dsUuid
                    let DataSourceObject{parent = dsParent} = ds
                    case dsParent of
                        DatabaseParent{databaseId = ownerDbId} -> do
                            partialViews <-
                                paginateAll $ \cursor ->
                                    listViews methods (Just ownerDbId) Nothing cursor Nothing
                            enriched <-
                                Vector.mapM
                                    (\ViewObject{id = vid} -> retrieveView methods vid)
                                    partialViews
                            pure $
                                Vector.filter
                                    ( \ViewObject{dataSourceId = mDsId} ->
                                        mDsId == Just dsUuid
                                    )
                                    enriched
                        _ -> do
                            TextIO.hPutStrLn
                                stderr
                                "Warning: data source parent is not a database; falling back to linked-inclusive listing."
                            partialViews <-
                                paginateAll $ \cursor ->
                                    listViews methods Nothing (Just dsUuid) cursor Nothing
                            Vector.mapM
                                (\ViewObject{id = vid} -> retrieveView methods vid)
                                partialViews
        if jsonOutput
            then printViewsJson views
            else printViews views
    DSSearch DSSearchOpts{queryText, jsonOutput} -> do
        rawValues <-
            paginateAll $ \cursor ->
                search
                    methods
                    _SearchRequest
                        { query = Just queryText
                        , filter = Just dataSourceFilter
                        , startCursor = cursor
                        , pageSize = Just 100
                        , sort = Nothing
                        }
        let parsed = parseSearchResults List{results = rawValues, hasMore = False, nextCursor = Nothing, type_ = Nothing, object = Nothing}
        if jsonOutput
            then printSearchResultsJson parsed
            else printSearchResults parsed
    DSAddProp DSAddPropOpts{dataSourceId = mDataSourceId, propName, propType, options = mOptions, numberFormat = mNumFmt, formula = mFormula, relatedDs = mRelatedDs} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        case buildPropertySchema propType mOptions mNumFmt mFormula mRelatedDs of
            Left err -> do
                TextIO.hPutStrLn stderr ("Error: " <> err)
                exitFailure
            Right schema -> do
                updatedDs <-
                    updateDataSource
                        methods
                        (UUID resolvedId)
                        DataSources.UpdateDataSource
                            { title = Nothing
                            , icon = Nothing
                            , properties = Just (Map.singleton propName (Just schema))
                            , inTrash = Nothing
                            , parent = Nothing
                            }
                printSchemaUpdateResult "added" propName updatedDs
    DSAddOption DSAddOptionOpts{dataSourceId = mDataSourceId, propName, options = rawOptions} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        -- Parse + validate the requested options up front (rejects commas).
        newOptions <- case traverse parseSelectOption rawOptions of
            Left err -> do
                TextIO.hPutStrLn stderr ("Error: " <> err)
                exitFailure
            Right opts -> pure opts
        ds <- retrieveDataSourceSmart methods resolvedId
        let DataSourceObject{id = dsUuid, properties = schemaMap} = ds
        case Map.lookup propName schemaMap of
            Nothing -> do
                let available = Map.keys schemaMap
                TextIO.hPutStrLn stderr $ "Error: Property '" <> propName <> "' not found. Available properties: " <> Text.intercalate ", " available
                exitFailure
            Just existingSchema -> case schemaOptions existingSchema of
                Nothing -> do
                    TextIO.hPutStrLn stderr $ "Error: Property '" <> propName <> "' is not a select, multi_select, or status property."
                    exitFailure
                Just existing -> do
                    -- Dedupe by name: appending an existing option is a no-op.
                    let existingNames = [n | SelectOption{name = n} <- Vector.toList existing]
                        toAdd = dedupeByName existingNames newOptions
                    if null toAdd
                        then TextIO.putStrLn $ "No new options to add to " <> propName <> " (all already present)."
                        else do
                            let merged = existing <> Vector.fromList toAdd
                                updatedSchema = setSchemaOptions merged existingSchema
                            updatedDs <-
                                updateDataSource
                                    methods
                                    dsUuid
                                    DataSources.UpdateDataSource
                                        { title = Nothing
                                        , icon = Nothing
                                        , properties = Just (Map.singleton propName (Just updatedSchema))
                                        , inTrash = Nothing
                                        , parent = Nothing
                                        }
                            printSchemaUpdateResult "updated" propName updatedDs
    DSRemoveProp DSRemovePropOpts{dataSourceId = mDataSourceId, propName} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        ds <- retrieveDataSource methods (UUID resolvedId)
        let DataSourceObject{properties = schemaMap} = ds
        case Map.lookup propName schemaMap of
            Nothing -> do
                let available = Map.keys schemaMap
                TextIO.hPutStrLn stderr $ "Error: Property '" <> propName <> "' not found. Available properties: " <> Text.intercalate ", " available
                exitFailure
            Just _ -> do
                updatedDs <-
                    updateDataSource
                        methods
                        (UUID resolvedId)
                        DataSources.UpdateDataSource
                            { title = Nothing
                            , icon = Nothing
                            , properties = Just (Map.singleton propName Nothing)
                            , inTrash = Nothing
                            , parent = Nothing
                            }
                printSchemaUpdateResult "removed" propName updatedDs
    DSRenameProp DSRenamePropOpts{dataSourceId = mDataSourceId, propName, newName} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        ds <- retrieveDataSource methods (UUID resolvedId)
        let DataSourceObject{properties = schemaMap} = ds
        case Map.lookup propName schemaMap of
            Nothing -> do
                let available = Map.keys schemaMap
                TextIO.hPutStrLn stderr $ "Error: Property '" <> propName <> "' not found. Available properties: " <> Text.intercalate ", " available
                exitFailure
            Just existingSchema -> do
                let updatedSchema = renameSchema newName existingSchema
                updatedDs <-
                    updateDataSource
                        methods
                        (UUID resolvedId)
                        DataSources.UpdateDataSource
                            { title = Nothing
                            , icon = Nothing
                            , properties = Just (Map.singleton propName (Just updatedSchema))
                            , inTrash = Nothing
                            , parent = Nothing
                            }
                printSchemaUpdateResult "renamed" newName updatedDs

{- | Like 'paginateAll', but stop once 'target' results have been collected.
The callback receives the cursor and the number of results still wanted,
so it can size its per-request @pageSize@ accordingly.
-}
paginateUpTo ::
    Natural ->
    (Maybe Text.Text -> Natural -> IO (ListOf a)) ->
    IO (Vector.Vector a)
paginateUpTo target fetch = go Nothing Vector.empty
  where
    go cursor acc
        | fromIntegral (Vector.length acc) >= target =
            pure (Vector.take (fromIntegral target) acc)
        | otherwise = do
            let remaining = target - fromIntegral (Vector.length acc)
            List{results, nextCursor, hasMore} <- fetch cursor remaining
            let acc' = acc <> results
            if fromIntegral (Vector.length acc') >= target
                then pure (Vector.take (fromIntegral target) acc')
                else
                    if hasMore
                        then case nextCursor of
                            Just nc -> go (Just nc) acc'
                            Nothing -> pure acc'
                        else pure acc'

convertSort :: SortSpec -> Sort
convertSort SortSpec{sortProperty, sortDirection} =
    let dir = case sortDirection of
            SortAsc -> F.Ascending
            SortDesc -> F.Descending
     in case sortProperty of
            "created_time" -> TimestampSort FilterCreatedTime dir
            "last_edited_time" -> TimestampSort FilterLastEditedTime dir
            _ -> PropertySort sortProperty dir

{- | Keep only the options whose name is neither already present on the
property nor duplicated earlier in the request, preserving order.
-}
dedupeByName :: [Text] -> [SelectOption] -> [SelectOption]
dedupeByName existingNames = go existingNames
  where
    go _ [] = []
    go seen (opt@SelectOption{name = n} : rest)
        | n `elem` seen = go seen rest
        | otherwise = opt : go (n : seen) rest

{- | Retrieve a data source, falling back to "look up as a database and
use its sole data source" when the ID is really a database ID. On a
multi-source database, list the candidates and exit. Any error other
than @object_not_found@ / @validation_error@ from the first call is
re-raised as-is, so auth and network failures surface normally.
-}
retrieveDataSourceSmart :: Methods -> Text -> IO DataSourceObject
retrieveDataSourceSmart methods rawId = do
    result <- try @SomeException (retrieveDataSource methods (UUID rawId))
    case result of
        Right ds -> pure ds
        Left exc
            | isObjectMismatch exc -> fallbackViaDatabase exc
            | otherwise -> throwIO exc
  where
    isObjectMismatch exc = case fromException exc of
        Just (ne :: NotionError) ->
            Notion.code ne == "object_not_found"
                || Notion.code ne == "validation_error"
        Nothing -> False

    fallbackViaDatabase originalExc = do
        dbResult <- try @SomeException (retrieveDatabase methods (UUID rawId))
        case dbResult of
            Left _ -> throwIO originalExc
            Right DatabaseObject{dataSources = dsList} ->
                case Vector.toList dsList of
                    [] -> do
                        TextIO.hPutStrLn stderr $
                            "Error: '" <> rawId <> "' is a database with no data sources."
                        exitFailure
                    [DataSource{id = dsId}] ->
                        retrieveDataSource methods dsId
                    many -> do
                        TextIO.hPutStrLn stderr $
                            "Error: '" <> rawId <> "' is a multi-source database. Specify which data source to use:"
                        for_ many $ \DataSource{id = UUID sid, name = dsName} ->
                            TextIO.hPutStrLn stderr $ "  " <> dsName <> "  " <> sid
                        exitFailure
