module NotionCli.Commands.DataSource.Handler (
    handleDataSourceCommand,
) where

import Data.Map.Strict qualified as Map
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.DataSources qualified as DataSources
import Notion.V1.Filter (Filter (..), PropertyCondition (..), SelectCondition (..), StatusCondition (..))
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Pagination (paginateAll)
import Notion.V1.Search (SearchRequest (..), dataSourceFilter, parseSearchResults, _SearchRequest)
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.DataSource.Print (printDataSource, printDataSourceJson, printQueryResults, printQueryResultsJson, printSearchResults, printSearchResultsJson, printViews, printViewsJson)
import NotionCli.Commands.DataSource.Types (DSGetOpts (..), DSQueryOpts (..), DSSearchOpts (..), DSViewsOpts (..), DataSourceCommand (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Config.Types (ResolvedConfig (..))

handleDataSourceCommand :: ResolvedConfig -> Methods -> DataSourceCommand -> IO ()
handleDataSourceCommand config methods = \case
    DSGet DSGetOpts{dataSourceId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) dataSourceId
        ds <- retrieveDataSource methods (UUID resolvedId)
        case outputFormat of
            Json -> printDataSourceJson ds
            _ -> printDataSource ds
    DSQuery DSQueryOpts{dataSourceId, outputFormat, filterStatus, filterSelect} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) dataSourceId
        let statusFilters = case filterStatus of
                Nothing -> []
                Just val -> [PropertyFilter "Status" (StatusCondition (StatusEquals val))]
            selectFilters = map (\(k, v) -> PropertyFilter k (SelectCondition (SelectEquals v))) (Map.toList filterSelect)
            allFilters = statusFilters <> selectFilters
            mFilter = case allFilters of
                [] -> Nothing
                [f] -> Just f
                fs -> Just (And fs)
        pages <-
            paginateAll $ \cursor ->
                queryDataSource
                    methods
                    (UUID resolvedId)
                    DataSources.QueryDataSource
                        { filter = mFilter
                        , sorts = Nothing
                        , startCursor = cursor
                        , pageSize = Just 100
                        , inTrash = Nothing
                        , filterProperties = Nothing
                        }
        case outputFormat of
            Json -> printQueryResultsJson pages
            _ -> printQueryResults pages
    DSViews DSViewsOpts{dataSourceId, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) dataSourceId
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
