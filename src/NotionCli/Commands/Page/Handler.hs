module NotionCli.Commands.Page.Handler (
    handlePageCommand,
) where

import Data.Aeson qualified as Aeson
import Data.Map.Strict qualified as Map
import Data.Text.IO qualified as Text
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.Pages (PageMarkdown (..), PageObject (..), PropertyValue (..), PropertyValueType (..), mkCreatePage)
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Page.Print (printPage, printPageJson)
import NotionCli.Commands.Page.Types (OutputFormat (..), PageCommand (..), PageCreateOpts (..), PageGetOpts (..), ParentRef (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Pagination (fetchAll)

handlePageCommand :: ResolvedConfig -> Methods -> PageCommand -> IO ()
handlePageCommand config methods = \case
    PageGet PageGetOpts{pageId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) pageId
        let uuid = UUID resolvedId
        case outputFormat of
            Markdown -> do
                PageMarkdown{markdown = md} <- retrievePageMarkdown methods uuid Nothing
                Text.putStr md
            Json -> do
                page <- retrievePage methods uuid
                blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
                printPageJson page blocks
            Human -> do
                page <- retrievePage methods uuid
                blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
                printPage page blocks
    PageCreate PageCreateOpts{parentRef, title} -> do
        let ResolvedConfig{dataDir = dir} = config
        parent <- case parentRef of
            DatabaseRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) idOrAlias
                pure $ DatabaseParent{databaseId = UUID rid}
            DataSourceRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) idOrAlias
                pure $ DataSourceParent{dataSourceId = UUID rid}
        let titleRichText =
                Aeson.Array $
                    Vector.singleton $
                        Aeson.object [("text", Aeson.object [("content", Aeson.String title)])]
            props = Map.fromList [("title", PropertyValue{type_ = Title, value = Just titleRichText})]
            request = mkCreatePage parent props
        PageObject{id = pageId, url} <- createPage methods request
        Text.putStrLn $ "Created page: " <> url
        let UUID pageIdText = pageId
        Text.putStrLn $ "Page ID: " <> pageIdText
