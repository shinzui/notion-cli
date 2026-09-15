module NotionCli.Commands.Search.Print
  ( printSearchResults,
    printSearchResultsJson,
    searchResultLine,
    searchResultToJson,
    searchResultInfo,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.DataSources (DataSourceObject (..), PageOrDataSource (..), PartialDataSourceObject (..))
import Notion.V1.Pages (PageObject (..), PartialPageObject (..))
import Notion.V1.PropertyValue (PropertyValue (..))
import Notion.V1.RichText (RichText (..))
import Notion.V1.Search (SearchResult)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Pretty (bold, dim)

printSearchResults :: Vector SearchResult -> IO ()
printSearchResults results
  | Vector.null results = Text.putStrLn "(no results)"
  | otherwise = Vector.forM_ results printSearchEntry

printSearchEntry :: SearchResult -> IO ()
printSearchEntry = Text.putStrLn . searchResultLine

searchResultLine :: SearchResult -> Text
searchResultLine = \case
  PageResult PageObject {properties = props, url = pageUrl} ->
    dim "[page]       " <> "  " <> bold (extractPageTitle props) <> "  " <> dim pageUrl
  PartialPageResult PartialPageObject {id = UUID pageId} ->
    dim "[page]       " <> "  " <> bold "(partial)" <> "  " <> dim pageId
  DataSourceResult DataSourceObject {id = UUID dsId, title = dsTitle, url = dsUrl} ->
    dim "[datasource] " <> "  " <> bold (extractRichTextTitle dsTitle) <> "  " <> dim dsId <> "  " <> dim dsUrl
  PartialDataSourceResult PartialDataSourceObject {id = UUID dsId} ->
    dim "[datasource] " <> "  " <> bold "(partial)" <> "  " <> dim dsId
  UnknownResult _ -> dim "[unknown]"

printSearchResultsJson :: Vector SearchResult -> IO ()
printSearchResultsJson results =
  LBS.putStrLn $
    Aeson.Pretty.encodePretty $
      Vector.map searchResultToJson results

searchResultToJson :: SearchResult -> Aeson.Value
searchResultToJson = \case
  PageResult PageObject {id = UUID pageId, properties = props, url = pageUrl} ->
    Aeson.object ["type" .= ("page" :: Text), "id" .= pageId, "title" .= extractPageTitle props, "url" .= pageUrl]
  PartialPageResult PartialPageObject {id = UUID pageId} ->
    Aeson.object ["type" .= ("page" :: Text), "id" .= pageId, "partial" .= True]
  DataSourceResult DataSourceObject {id = UUID dsId, title = dsTitle, url = dsUrl} ->
    Aeson.object ["type" .= ("data_source" :: Text), "id" .= dsId, "title" .= extractRichTextTitle dsTitle, "url" .= dsUrl]
  PartialDataSourceResult PartialDataSourceObject {id = UUID dsId, properties} ->
    Aeson.object ["type" .= ("data_source" :: Text), "id" .= dsId, "properties" .= properties, "partial" .= True]
  UnknownResult raw -> raw

searchResultInfo :: SearchResult -> Maybe (Text, ResourceType, UUID)
searchResultInfo = \case
  PageResult PageObject {id = pageId, properties} ->
    Just (extractPageTitle properties, PageResource, pageId)
  PartialPageResult PartialPageObject {id = pageId} ->
    Just ("(partial page)", PageResource, pageId)
  DataSourceResult DataSourceObject {id = dataSourceId, title} ->
    Just (extractRichTextTitle title, DataSourceResource, dataSourceId)
  PartialDataSourceResult PartialDataSourceObject {id = dataSourceId} ->
    Just ("(partial data source)", DataSourceResource, dataSourceId)
  UnknownResult _ -> Nothing

extractPageTitle :: Map.Map Text PropertyValue -> Text
extractPageTitle props =
  case filter isTitleProp (Map.elems props) of
    (TitleValue _ rts : _) ->
      let t = extractRichTextPlain rts
       in if t == "" then "(untitled)" else t
    _ -> "(untitled)"
  where
    isTitleProp (TitleValue _ _) = True
    isTitleProp _ = False

extractRichTextTitle :: Vector RichText -> Text
extractRichTextTitle rts
  | Vector.null rts = "(untitled)"
  | otherwise =
      let t = extractRichTextPlain rts
       in if t == "" then "(untitled)" else t

extractRichTextPlain :: Vector RichText -> Text
extractRichTextPlain = mconcat . Vector.toList . fmap plainText
