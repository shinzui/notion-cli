module NotionCli.Commands.Database.Print (
    printDatabase,
    printDatabaseJson,
    printDataSourcesList,
) where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector qualified as Vector
import Notion.V1.Common (UUID (..))
import Notion.V1.Databases (DataSource (..), DatabaseObject (..))
import Notion.V1.RichText (RichText (..))
import NotionCli.Pretty (bold, dim, sectionHeader)

printDatabase :: DatabaseObject -> IO ()
printDatabase db = do
    Text.putStrLn $ bold (extractRichTextTitle (title db))
    Text.putStrLn $ dim (url db)
    case description db of
        Just desc | not (Vector.null desc) -> do
            Text.putStrLn ""
            Text.putStrLn $ extractRichTextPlain desc
        _ -> pure ()
    Text.putStrLn ""
    let dsList = Vector.toList (dataSources db)
    case dsList of
        [] -> Text.putStrLn $ dim "(no data sources)"
        _ -> do
            sectionHeader "Data Sources"
            mapM_ printDSEntry dsList

printDatabaseJson :: DatabaseObject -> IO ()
printDatabaseJson DatabaseObject{id = UUID dbId, title = dbTitle, description = dbDesc, url = dbUrl, dataSources = dbDS, properties = dbProps} =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Aeson.object
                [ "id" .= dbId
                , "title" .= extractRichTextPlain dbTitle
                , "description" .= fmap extractRichTextPlain dbDesc
                , "url" .= dbUrl
                , "data_sources" .= fmap (\DataSource{id = UUID dsId, name = dsName} -> Aeson.object ["id" .= dsId, "name" .= dsName]) dbDS
                , "properties" .= dbProps
                ]

printDataSourcesList :: [DataSource] -> IO ()
printDataSourcesList [] = Text.putStrLn $ dim "(no data sources)"
printDataSourcesList dsList = do
    sectionHeader "Data Sources"
    mapM_ printDSEntry dsList

printDSEntry :: DataSource -> IO ()
printDSEntry DataSource{id = UUID dsId, name = dsName} =
    Text.putStrLn $ "  " <> bold dsName <> "  " <> dim dsId

extractRichTextTitle :: Vector.Vector RichText -> Text
extractRichTextTitle rts
    | Vector.null rts = "(untitled)"
    | otherwise =
        let t = extractRichTextPlain rts
         in if Text.null t then "(untitled)" else t

extractRichTextPlain :: Vector.Vector RichText -> Text
extractRichTextPlain = Text.concat . Vector.toList . fmap plainText
