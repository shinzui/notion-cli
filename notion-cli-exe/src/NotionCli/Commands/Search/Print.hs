module NotionCli.Commands.Search.Print (
    printSearchResults,
    printSearchResultsJson,
) where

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
import Notion.V1.DataSources (DataSourceObject (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.PropertyValue (PropertyValue (..))
import Notion.V1.RichText (RichText (..))
import Notion.V1.Search (SearchResult (..))
import NotionCli.Pretty (bold, dim)

printSearchResults :: Vector SearchResult -> IO ()
printSearchResults results
    | Vector.null results = Text.putStrLn "(no results)"
    | otherwise = Vector.forM_ results printSearchEntry

printSearchEntry :: SearchResult -> IO ()
printSearchEntry (PageResult PageObject{properties = props, url = pageUrl}) =
    Text.putStrLn $ dim "[page]       " <> "  " <> bold (extractPageTitle props) <> "  " <> dim pageUrl
printSearchEntry (DataSourceResult DataSourceObject{id = UUID dsId, title = dsTitle, url = dsUrl}) =
    Text.putStrLn $
        dim "[datasource] "
            <> "  "
            <> bold (extractRichTextTitle dsTitle)
            <> "  "
            <> dim dsId
            <> "  "
            <> dim dsUrl

printSearchResultsJson :: Vector SearchResult -> IO ()
printSearchResultsJson results =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Vector.map searchResultToJson results

searchResultToJson :: SearchResult -> Aeson.Value
searchResultToJson (PageResult PageObject{id = UUID pageId, properties = props, url = pageUrl}) =
    Aeson.object
        [ "type" .= ("page" :: Text)
        , "id" .= pageId
        , "title" .= extractPageTitle props
        , "url" .= pageUrl
        ]
searchResultToJson (DataSourceResult DataSourceObject{id = UUID dsId, title = dsTitle, url = dsUrl}) =
    Aeson.object
        [ "type" .= ("datasource" :: Text)
        , "id" .= dsId
        , "title" .= extractRichTextTitle dsTitle
        , "url" .= dsUrl
        ]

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
