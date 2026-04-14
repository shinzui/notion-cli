module NotionCli.Commands.View.Handler (
    handleViewCommand,
) where

import Data.Aeson ((.=))
import Data.Aeson qualified as Aeson
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Encoding qualified as Text.Encoding
import Data.Text.IO qualified as TextIO
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.Views qualified as Views
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Commands.View.Print (printView, printViewCreated, printViewDeleted, printViewJson, printViewUpdated)
import NotionCli.Commands.View.Types (SortDir (..), SortSpec (..), VCreateOpts (..), VDeleteOpts (..), VGetOpts (..), VUpdateOpts (..), ViewCommand (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import System.Exit (exitFailure)
import System.IO (stderr)

handleViewCommand :: FzfConfig -> ResolvedConfig -> Methods -> ViewCommand -> IO ()
handleViewCommand fzfConfig config methods = \case
    VGet VGetOpts{viewId = mViewId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just ViewResource) mViewId
        view <- retrieveView methods (UUID resolvedId)
        case outputFormat of
            Json -> printViewJson view
            _ -> printView view
    VCreate VCreateOpts{dataSourceId = mDsId, databaseId = mDbId, viewName, viewType, sorts = sortSpecs, filterJson = mFilterJson, configJson = mConfigJson, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedDsId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDsId
        mResolvedDbId <- case mDbId of
            Nothing -> pure Nothing
            Just dbId -> Just <$> resolveWithFzf fzfConfig dir (workspaceName config) (Just DatabaseResource) (Just dbId)
        mFilter <- parseJsonFlag "filter-json" mFilterJson
        mConfig <- parseJsonFlag "config-json" mConfigJson
        let mSorts = case sortSpecs of
                [] -> Nothing
                specs -> Just (Vector.fromList (map convertSort specs))
        view <-
            createView
                methods
                Views.CreateView
                    { dataSourceId = UUID resolvedDsId
                    , name = viewName
                    , type_ = viewType
                    , databaseId = fmap UUID mResolvedDbId
                    , viewId = Nothing
                    , filter = mFilter
                    , sorts = mSorts
                    , quickFilters = Nothing
                    , configuration = mConfig
                    , position = Nothing
                    }
        case outputFormat of
            Json -> printViewJson view
            _ -> printViewCreated view
    VUpdate VUpdateOpts{viewId = mViewId, viewName = mName, sorts = sortSpecs, filterJson = mFilterJson, configJson = mConfigJson, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just ViewResource) mViewId
        mFilter <- parseJsonFlag "filter-json" mFilterJson
        mConfig <- parseJsonFlag "config-json" mConfigJson
        let mSorts = case sortSpecs of
                [] -> Nothing
                specs -> Just (Vector.fromList (map convertSort specs))
        view <-
            updateView
                methods
                (UUID resolvedId)
                Views.UpdateView
                    { name = mName
                    , filter = mFilter
                    , sorts = mSorts
                    , quickFilters = Nothing
                    , configuration = mConfig
                    }
        case outputFormat of
            Json -> printViewJson view
            _ -> printViewUpdated view
    VDelete VDeleteOpts{viewId = mViewId} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just ViewResource) mViewId
        view <- deleteView methods (UUID resolvedId)
        printViewDeleted view

convertSort :: SortSpec -> Aeson.Value
convertSort SortSpec{sortProperty, sortDirection} =
    Aeson.object
        [ "property" .= sortProperty
        , "direction"
            .= ( case sortDirection of
                    SortAsc -> "ascending"
                    SortDesc -> "descending" :: Text
               )
        ]

parseJsonFlag :: String -> Maybe Text -> IO (Maybe Aeson.Value)
parseJsonFlag _ Nothing = pure Nothing
parseJsonFlag flagName (Just raw) =
    case Aeson.decodeStrict (Text.Encoding.encodeUtf8 raw) of
        Nothing -> do
            TextIO.hPutStrLn stderr $ "Error: invalid JSON in --" <> Text.pack flagName
            exitFailure
        Just v -> pure (Just v)
