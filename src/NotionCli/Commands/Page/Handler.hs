module NotionCli.Commands.Page.Handler (
    handlePageCommand,
) where

import Control.Lens ((&), (.~))
import Data.Aeson qualified as Aeson
import Data.Generics.Labels ()
import Data.Map.Strict qualified as Map
import Data.Text.IO qualified as Text
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.Pages (PageObject (..), PropertyValue (..), PropertyValueType (..), mkCreatePage)
import Notion.V1.Pages qualified as Pages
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
                Pages.PageMarkdown{Pages.markdown = md} <- retrievePageMarkdown methods uuid Nothing
                Text.putStr md
            Json -> do
                page <- retrievePage methods uuid
                blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
                printPageJson page blocks
            Human -> do
                page <- retrievePage methods uuid
                blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
                printPage page blocks
    PageCreate PageCreateOpts{parentRef, title, markdownFile} -> do
        let ResolvedConfig{dataDir = dir} = config
        parent <- case parentRef of
            DatabaseRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) idOrAlias
                pure $ DatabaseParent{databaseId = UUID rid}
            DataSourceRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) idOrAlias
                pure $ DataSourceParent{dataSourceId = UUID rid}
            PageRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) idOrAlias
                pure $ PageParent{pageId = UUID rid}
        let titleRichText =
                Aeson.Array $
                    Vector.singleton $
                        Aeson.object [("text", Aeson.object [("content", Aeson.String title)])]
            props = Map.fromList [("title", PropertyValue{type_ = Title, value = Just titleRichText})]
        mMarkdown <- case markdownFile of
            Nothing -> pure Nothing
            Just path -> Just <$> Text.readFile path
        let request = mkCreatePage parent props & #markdown .~ mMarkdown
        PageObject{id = pageId, url} <- createPage methods request
        Text.putStrLn $ "Created page: " <> url
        let UUID pageIdText = pageId
        Text.putStrLn $ "Page ID: " <> pageIdText
