module NotionCli.Commands.View.Print (
    printView,
    printViewJson,
    printViewCreated,
    printViewUpdated,
    printViewDeleted,
) where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.Views (ViewObject (..), ViewType (..))
import NotionCli.Pretty (bold, dim, sectionHeader)

printView :: ViewObject -> IO ()
printView ViewObject{id = UUID viewId, name = mName, type_ = mType, url = mUrl, dataSourceId = mDsId, filter = mFilter, sorts = mSorts, configuration = mConfig} = do
    Text.putStrLn $ bold (fromMaybe "(unnamed)" mName)
    case mType of
        Just t -> Text.putStrLn $ dim (viewTypeText t)
        Nothing -> pure ()
    Text.putStrLn $ dim viewId
    case mUrl of
        Just u -> Text.putStrLn $ dim u
        Nothing -> pure ()
    Text.putStrLn ""
    sectionHeader "Details"
    case mDsId of
        Just (UUID dsId) -> Text.putStrLn $ "  Data source  " <> dim dsId
        Nothing -> pure ()
    Text.putStrLn $ "  Filter       " <> presenceText mFilter
    Text.putStrLn $ "  Sorts        " <> sortsPresenceText mSorts
    Text.putStrLn $ "  Config       " <> presenceText mConfig

presenceText :: Maybe a -> Text
presenceText Nothing = dim "(none)"
presenceText (Just _) = "\ESC[32m\x2713\ESC[0m configured"

sortsPresenceText :: Maybe (Vector.Vector Aeson.Value) -> Text
sortsPresenceText Nothing = dim "(none)"
sortsPresenceText (Just v)
    | Vector.null v = dim "(none)"
    | otherwise = "\ESC[32m\x2713\ESC[0m " <> Text.pack (show (Vector.length v)) <> " sort(s)"

printViewJson :: ViewObject -> IO ()
printViewJson ViewObject{id = UUID viewId, name = mName, type_ = mType, url = mUrl, dataSourceId = mDsId, filter = mFilter, sorts = mSorts, configuration = mConfig} =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Aeson.object
                [ "id" .= viewId
                , "name" .= mName
                , "type" .= fmap viewTypeText mType
                , "url" .= mUrl
                , "data_source_id" .= fmap (\(UUID dsId) -> dsId) mDsId
                , "filter" .= mFilter
                , "sorts" .= mSorts
                , "configuration" .= mConfig
                ]

printViewCreated :: ViewObject -> IO ()
printViewCreated ViewObject{id = UUID viewId, name = mName, type_ = mType} = do
    let viewName = fromMaybe "(unnamed)" mName
        typeStr = maybe "" (\t -> " (" <> viewTypeText t <> ")") mType
    Text.putStrLn $ "\ESC[32m\x2713\ESC[0m View " <> bold ("\"" <> viewName <> "\"") <> typeStr <> " created"
    Text.putStrLn $ "  " <> dim viewId

printViewUpdated :: ViewObject -> IO ()
printViewUpdated ViewObject{id = UUID viewId, name = mName} = do
    let viewName = fromMaybe "(unnamed)" mName
    Text.putStrLn $ "\ESC[32m\x2713\ESC[0m View " <> bold ("\"" <> viewName <> "\"") <> " updated"
    Text.putStrLn $ "  " <> dim viewId

printViewDeleted :: ViewObject -> IO ()
printViewDeleted ViewObject{id = UUID viewId, name = mName} = do
    let viewName = fromMaybe "(unnamed)" mName
    Text.putStrLn $ "\ESC[32m\x2713\ESC[0m View " <> bold ("\"" <> viewName <> "\"") <> " deleted"
    Text.putStrLn $ "  " <> dim viewId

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
