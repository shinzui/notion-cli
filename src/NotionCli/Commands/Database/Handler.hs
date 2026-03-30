module NotionCli.Commands.Database.Handler (
    handleDatabaseCommand,
) where

import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.Databases (DatabaseObject (..))
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Database.Print (printDataSourcesList, printDatabase, printDatabaseJson)
import NotionCli.Commands.Database.Types (DatabaseCommand (..), DatabaseGetOpts (..), DatabaseListDSOpts (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)

handleDatabaseCommand :: FzfConfig -> ResolvedConfig -> Methods -> DatabaseCommand -> IO ()
handleDatabaseCommand fzfConfig config methods = \case
    DatabaseGet DatabaseGetOpts{databaseId = mDatabaseId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DatabaseResource) mDatabaseId
        db <- retrieveDatabase methods (UUID resolvedId)
        case outputFormat of
            Json -> printDatabaseJson db
            _ -> printDatabase db
    DatabaseListDataSources DatabaseListDSOpts{databaseId = mDatabaseId} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DatabaseResource) mDatabaseId
        db <- retrieveDatabase methods (UUID resolvedId)
        printDataSourcesList (Vector.toList (dataSources db))
