module NotionCli.Commands.DataSource.Print
  ( printDataSource,
    printDataSourceJson,
    printQueryResults,
    printQueryResultsJson,
    printViews,
    printViewsJson,
    printSearchResults,
    printSearchResultsJson,
    printSchemaUpdateResult,
  )
where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.List qualified as List
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.DataSources (DataSourceObject (..), PageOrDataSource (..), PartialDataSourceObject (..))
import Notion.V1.Pages (PageObject (..), PartialPageObject (..), pageResponseJSON)
import Notion.V1.Properties (PropertySchema (..), RelationType (..))
import Notion.V1.PropertyValue (PropertyValue (..), SelectOptionValue (..))
import Notion.V1.RichText (RichText (..))
import Notion.V1.Search (SearchResult)
import Notion.V1.Views (ViewObject (..), ViewType (..))
import NotionCli.Pretty (bold, dim, sectionHeader)

-- Data Source display

printDataSource :: DataSourceObject -> IO ()
printDataSource DataSourceObject {title = dsTitle, url = dsUrl, description = dsDesc, properties = dsProps} = do
  Text.putStrLn $ bold (extractRichTextTitle dsTitle)
  Text.putStrLn $ dim dsUrl
  if Vector.null dsDesc
    then pure ()
    else do
      Text.putStrLn ""
      Text.putStrLn $ extractRichTextPlain dsDesc
  Text.putStrLn ""
  sectionHeader "Properties"
  if Map.null dsProps
    then Text.putStrLn $ dim "  (none)"
    else mapM_ printSchemaEntry (Map.toList dsProps)

printSchemaEntry :: (Text, PropertySchema) -> IO ()
printSchemaEntry (propName, schema) =
  Text.putStrLn $ "  " <> bold propName <> "  " <> dim (schemaTypeName schema)

schemaTypeName :: PropertySchema -> Text
schemaTypeName = \case
  TitleSchema {} -> "title"
  RichTextSchema {} -> "rich_text"
  NumberSchema {numberFormat} -> "number (" <> Text.pack (show numberFormat) <> ")"
  SelectSchema {selectOptions} -> "select (" <> Text.pack (show (Vector.length selectOptions)) <> " options)"
  MultiSelectSchema {multiSelectOptions} -> "multi_select (" <> Text.pack (show (Vector.length multiSelectOptions)) <> " options)"
  DateSchema {} -> "date"
  PeopleSchema {} -> "people"
  FilesSchema {} -> "files"
  CheckboxSchema {} -> "checkbox"
  UrlSchema {} -> "url"
  EmailSchema {} -> "email"
  PhoneNumberSchema {} -> "phone_number"
  FormulaSchema {} -> "formula"
  RelationSchema {relationDataSourceId = UUID dsId, relationType} ->
    let typeInfo = case relationType of
          SingleProperty -> "one-way"
          DualProperty {syncedPropertyName = name} -> "two-way, synced: " <> maybe "(unnamed)" (\syncedName -> syncedName) name
     in "relation -> " <> dsId <> " (" <> typeInfo <> ")"
  RollupSchema {} -> "rollup"
  CreatedTimeSchema {} -> "created_time"
  CreatedBySchema {} -> "created_by"
  LastEditedTimeSchema {} -> "last_edited_time"
  LastEditedBySchema {} -> "last_edited_by"
  StatusSchema {statusOptions} -> "status (" <> Text.pack (show (Vector.length statusOptions)) <> " options)"
  UniqueIdSchema {} -> "unique_id"
  PlaceSchema {} -> "place"
  ButtonSchema {} -> "button"
  VerificationSchema {} -> "verification"
  LocationSchema {} -> "location"
  LastVisitedTimeSchema {} -> "last_visited_time"
  UnknownSchema {schemaType} -> schemaType <> " (unknown)"

printDataSourceJson :: DataSourceObject -> IO ()
printDataSourceJson DataSourceObject {id = UUID dsId, title = dsTitle, description = dsDesc, url = dsUrl, properties = dsProps} =
  LBS.putStrLn $
    Aeson.Pretty.encodePretty $
      Aeson.object
        [ "id" .= dsId,
          "title" .= extractRichTextPlain dsTitle,
          "description" .= extractRichTextPlain dsDesc,
          "url" .= dsUrl,
          "properties" .= dsProps
        ]

-- Query results display

printQueryResults :: Vector PageOrDataSource -> IO ()
printQueryResults results
  | Vector.null results = Text.putStrLn $ dim "(no results)"
  | otherwise = Vector.forM_ results printQueryResult

printQueryResult :: PageOrDataSource -> IO ()
printQueryResult = \case
  PageResult page -> printPageSummary page
  PartialPageResult PartialPageObject {id = UUID pageId} -> Text.putStrLn $ bold "[page] (partial)" <> "  " <> dim pageId
  DataSourceResult DataSourceObject {id = UUID dsId, title} -> Text.putStrLn $ bold "[data source]" <> "  " <> extractRichTextTitle title <> "  " <> dim dsId
  PartialDataSourceResult PartialDataSourceObject {id = UUID dsId} -> Text.putStrLn $ bold "[data source] (partial)" <> "  " <> dim dsId
  UnknownResult _ -> Text.putStrLn $ dim "[unknown]"

printPageSummary :: PageObject -> IO ()
printPageSummary PageObject {properties = props, url = pageUrl} =
  let titleText = extractPageTitle props
      statusText = extractStatus props
      line = bold titleText <> statusSuffix statusText <> "  " <> dim pageUrl
   in Text.putStrLn line

statusSuffix :: Maybe Text -> Text
statusSuffix Nothing = ""
statusSuffix (Just s) = "  [" <> s <> "]"

extractPageTitle :: Map.Map Text PropertyValue -> Text
extractPageTitle props =
  case List.filter isTitleProp (Map.elems props) of
    (TitleValue _ rts : _) ->
      let t = extractRichTextPlain rts
       in if Text.null t then "(untitled)" else t
    _ -> "(untitled)"
  where
    isTitleProp (TitleValue _ _) = True
    isTitleProp _ = False

extractStatus :: Map.Map Text PropertyValue -> Maybe Text
extractStatus props =
  case List.filter isStatusProp (Map.elems props) of
    (StatusValue _ (Just SelectOptionValue {name = n}) : _) -> Just n
    _ -> Nothing
  where
    isStatusProp (StatusValue _ _) = True
    isStatusProp _ = False

printQueryResultsJson :: Vector PageOrDataSource -> IO ()
printQueryResultsJson results =
  LBS.putStrLn $ Aeson.Pretty.encodePretty $ fmap queryResultToJson results

queryResultToJson :: PageOrDataSource -> Aeson.Value
queryResultToJson = \case
  PageResult page -> pageResponseJSON page
  PartialPageResult PartialPageObject {id} -> Aeson.object ["object" .= ("page" :: Text), "id" .= id, "partial" .= True]
  DataSourceResult DataSourceObject {id, title, description, url, properties} ->
    Aeson.object
      [ "object" .= ("data_source" :: Text),
        "id" .= id,
        "title" .= title,
        "description" .= description,
        "url" .= url,
        "properties" .= properties
      ]
  PartialDataSourceResult PartialDataSourceObject {id, properties} -> Aeson.object ["object" .= ("data_source" :: Text), "id" .= id, "properties" .= properties, "partial" .= True]
  UnknownResult raw -> raw

-- Views display

printViews :: Vector ViewObject -> IO ()
printViews views
  | Vector.null views = Text.putStrLn $ dim "(no views)"
  | otherwise = do
      sectionHeader "Views"
      Vector.forM_ views printViewEntry

printViewEntry :: ViewObject -> IO ()
printViewEntry ViewObject {id = UUID viewId, name = mName, type_ = mType} = do
  let viewName = fromMaybe "(unnamed)" mName
      viewType = maybe "" (\t -> "  " <> dim (viewTypeText t)) mType
  Text.putStrLn $ "  " <> bold viewName <> viewType <> "  " <> dim viewId

viewTypeText :: ViewType -> Text
viewTypeText = \case
  TableView -> "table"
  BoardView -> "board"
  ListViewType -> "list"
  CalendarView -> "calendar"
  TimelineView -> "timeline"
  GalleryView -> "gallery"
  FormView -> "form"
  ChartView -> "chart"
  MapView -> "map"
  DashboardView -> "dashboard"
  UnknownViewType t -> t

printViewsJson :: Vector ViewObject -> IO ()
printViewsJson views =
  LBS.putStrLn $
    Aeson.Pretty.encodePretty $
      fmap
        ( \ViewObject {id = UUID viewId, name = vName, type_ = vType} ->
            Aeson.object
              [ "id" .= viewId,
                "name" .= vName,
                "type" .= fmap viewTypeText vType
              ]
        )
        views

-- Search results display

printSearchResults :: Vector SearchResult -> IO ()
printSearchResults results
  | Vector.null results = Text.putStrLn $ dim "(no results)"
  | otherwise = Vector.forM_ results printSearchEntry

printSearchEntry :: SearchResult -> IO ()
printSearchEntry (DataSourceResult DataSourceObject {id = UUID dsId, title = dsTitle}) =
  Text.putStrLn $ "  " <> bold (extractRichTextTitle dsTitle) <> "  " <> dim dsId
printSearchEntry (PartialDataSourceResult PartialDataSourceObject {id = UUID dsId}) =
  Text.putStrLn $ "  " <> bold "(partial data source)" <> "  " <> dim dsId
printSearchEntry (UnknownResult _) = Text.putStrLn $ dim "  [unknown]"
printSearchEntry _ = pure ()

printSearchResultsJson :: Vector SearchResult -> IO ()
printSearchResultsJson results =
  LBS.putStrLn $
    Aeson.Pretty.encodePretty $
      fmap searchResultToJson results
  where
    searchResultToJson (DataSourceResult DataSourceObject {id = UUID dsId, title = dsTitle, url = dsUrl}) =
      Aeson.object ["id" .= dsId, "title" .= extractRichTextTitle dsTitle, "url" .= dsUrl]
    searchResultToJson (PartialDataSourceResult PartialDataSourceObject {id, properties}) =
      Aeson.object ["id" .= id, "properties" .= properties, "partial" .= True]
    searchResultToJson (UnknownResult raw) = raw
    searchResultToJson other = Aeson.object ["unexpected_result" .= show other]

-- Helpers

extractRichTextTitle :: Vector RichText -> Text
extractRichTextTitle rts
  | Vector.null rts = "(untitled)"
  | otherwise =
      let t = extractRichTextPlain rts
       in if Text.null t then "(untitled)" else t

extractRichTextPlain :: Vector RichText -> Text
extractRichTextPlain = Text.concat . Vector.toList . fmap plainText

-- Schema update result

printSchemaUpdateResult :: Text -> Text -> DataSourceObject -> IO ()
printSchemaUpdateResult action propName DataSourceObject {title = dsTitle, properties = dsProps} = do
  Text.putStrLn $ "\ESC[32m✓\ESC[0m Property " <> bold ("\"" <> propName <> "\"") <> " " <> action <> " in " <> bold (extractRichTextTitle dsTitle)
  Text.putStrLn ""
  sectionHeader "Properties"
  if Map.null dsProps
    then Text.putStrLn $ dim "  (none)"
    else mapM_ printSchemaEntry (Map.toList dsProps)
