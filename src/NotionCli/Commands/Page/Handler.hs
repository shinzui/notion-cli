module NotionCli.Commands.Page.Handler (
    handlePageCommand,
) where

import Data.Aeson qualified as Aeson
import Data.Map.Strict qualified as Map
import Data.Text.IO qualified as Text
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.Pages (PageObject (..), PropertyValue (..), PropertyValueType (..), mkCreatePage)
import NotionCli.Commands.Page.Print (printPage, printPageJson)
import NotionCli.Commands.Page.Types (PageCommand (..), PageCreateOpts (..), PageGetOpts (..))
import NotionCli.Pagination (fetchAll)

handlePageCommand :: Methods -> PageCommand -> IO ()
handlePageCommand methods = \case
    PageGet PageGetOpts{pageId, jsonOutput} -> do
        let uuid = UUID pageId
        page <- retrievePage methods uuid
        blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
        if jsonOutput
            then printPageJson page blocks
            else printPage page blocks
    PageCreate PageCreateOpts{databaseId, title} -> do
        let parent = DatabaseParent{databaseId = UUID databaseId}
            titleRichText =
                Aeson.Array $
                    Vector.singleton $
                        Aeson.object [("text", Aeson.object [("content", Aeson.String title)])]
            props = Map.fromList [("title", PropertyValue{type_ = Title, value = Just titleRichText})]
            request = mkCreatePage parent props
        PageObject{id = pageId, url} <- createPage methods request
        Text.putStrLn $ "Created page: " <> url
        let UUID pageIdText = pageId
        Text.putStrLn $ "Page ID: " <> pageIdText
