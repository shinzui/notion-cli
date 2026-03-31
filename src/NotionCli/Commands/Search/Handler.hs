module NotionCli.Commands.Search.Handler (
    handleSearchCommand,
) where

import Notion.V1 (Methods (..))
import Notion.V1.ListOf (ListOf (..))
import Notion.V1.Pagination (paginateAll)
import Notion.V1.Search (SearchRequest (..), SearchResult, SearchSort (..), SearchSortDirection (..), dataSourceFilter, pageFilter, parseSearchResults, _SearchRequest)
import NotionCli.Commands.Search.Print (printSearchResults, printSearchResultsJson)
import NotionCli.Commands.Search.Types (SearchCommand (..), SearchOpts (..))

handleSearchCommand :: Methods -> SearchCommand -> IO ()
handleSearchCommand methods (Search SearchOpts{queryText, filterPages, filterDataSources, sortDirection, jsonOutput}) = do
    let mFilter
            | filterPages && not filterDataSources = Just pageFilter
            | filterDataSources && not filterPages = Just dataSourceFilter
            | otherwise = Nothing
        mSort = case sortDirection of
            Just "ascending" -> Just SearchSort{direction = Ascending, timestamp = "last_edited_time"}
            Just "descending" -> Just SearchSort{direction = Descending, timestamp = "last_edited_time"}
            _ -> Nothing
    rawValues <-
        paginateAll $ \cursor ->
            search
                methods
                _SearchRequest
                    { query = Just queryText
                    , filter = mFilter
                    , sort = mSort
                    , startCursor = cursor
                    , pageSize = Just 100
                    }
    let parsed = parseSearchResults List{results = rawValues, hasMore = False, nextCursor = Nothing, type_ = Nothing, object = Nothing}
    if jsonOutput
        then printSearchResultsJson parsed
        else printSearchResults parsed
