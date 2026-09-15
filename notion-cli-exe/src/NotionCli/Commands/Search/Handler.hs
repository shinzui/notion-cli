module NotionCli.Commands.Search.Handler
  ( handleSearchCommand,
  )
where

import Notion.V1 (Methods)
import Notion.V1.Effectful (search)
import Notion.V1.Search (SearchRequest (..), SearchSort (..), SearchSortDirection (..), dataSourceFilter, pageFilter, _SearchRequest)
import NotionCli.Commands.Search.Print (printSearchResults, printSearchResultsJson)
import NotionCli.Commands.Search.Types (SearchCommand (..), SearchOpts (..), SearchOrder (..))
import NotionCli.Effectful (dieWithNotionError, paginateAllEff, runCli)

handleSearchCommand :: Methods -> SearchCommand -> IO ()
handleSearchCommand methods (Search SearchOpts {queryText, filterPages, filterDataSources, sortOrder, jsonOutput}) = do
  let mFilter
        | filterPages && not filterDataSources = Just pageFilter
        | filterDataSources && not filterPages = Just dataSourceFilter
        | otherwise = Nothing
      mSort = case sortOrder of
        Just Relevance -> Just SearchByRelevance
        Just LastEditedAscending -> Just (SearchByLastEditedTime Ascending)
        Just LastEditedDescending -> Just (SearchByLastEditedTime Descending)
        Nothing -> Nothing
  result <- runCli methods $
    paginateAllEff $ \cursor ->
      search
        _SearchRequest
          { query = Just queryText,
            filter = mFilter,
            sort = mSort,
            startCursor = cursor,
            pageSize = Just 100
          }
  case result of
    Right results -> do
      if jsonOutput
        then printSearchResultsJson results
        else printSearchResults results
    Left notionErr -> dieWithNotionError notionErr
