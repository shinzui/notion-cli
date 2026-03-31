module NotionCli.Commands.DataSource.Handler (
    handleDataSourceCommand,
) where

import Data.Map.Strict qualified as Map
import Data.Text.IO qualified as TextIO
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.DataSources (DataSourceObject (..))
import Notion.V1.DataSources qualified as DataSources
import Notion.V1.Filter (Filter (..), PropertyCondition (..), SelectCondition (..), Sort (..), StatusCondition (..), TimestampType (..))
import Notion.V1.Filter qualified as F
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Pagination (paginateAll)
import Notion.V1.Search (SearchRequest (..), dataSourceFilter, parseSearchResults, _SearchRequest)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.DataSource.Filter (buildFilters)
import NotionCli.Commands.DataSource.Print (printDataSource, printDataSourceJson, printQueryResults, printQueryResultsJson, printSearchResults, printSearchResultsJson, printViews, printViewsJson)
import NotionCli.Commands.DataSource.Types (DSGetOpts (..), DSQueryOpts (..), DSSearchOpts (..), DSViewsOpts (..), DataSourceCommand (..), FilterLogic (..), SortDir (..), SortSpec (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import System.Exit (exitFailure)
import System.IO (stderr)

handleDataSourceCommand :: FzfConfig -> ResolvedConfig -> Methods -> DataSourceCommand -> IO ()
handleDataSourceCommand fzfConfig config methods = \case
    DSGet DSGetOpts{dataSourceId = mDataSourceId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        ds <- retrieveDataSource methods (UUID resolvedId)
        case outputFormat of
            Json -> printDataSourceJson ds
            _ -> printDataSource ds
    DSQuery DSQueryOpts{dataSourceId = mDataSourceId, outputFormat, filterStatus, filterSelect, sorts = sortSpecs, whereExprs, filterLogic} -> do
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
        pages <-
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
        case outputFormat of
            Json -> printQueryResultsJson pages
            _ -> printQueryResults pages
    DSViews DSViewsOpts{dataSourceId = mDataSourceId, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
        views <-
            paginateAll $ \cursor ->
                listViews methods Nothing (Just (UUID resolvedId)) cursor Nothing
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

convertSort :: SortSpec -> Sort
convertSort SortSpec{sortProperty, sortDirection} =
    let dir = case sortDirection of
            SortAsc -> F.Ascending
            SortDesc -> F.Descending
     in case sortProperty of
            "created_time" -> TimestampSort FilterCreatedTime dir
            "last_edited_time" -> TimestampSort FilterLastEditedTime dir
            _ -> PropertySort sortProperty dir
