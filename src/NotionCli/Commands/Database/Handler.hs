module NotionCli.Commands.Database.Handler (
    handleDatabaseCommand,
) where

import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (UUID (..))
import Notion.V1.Databases (DatabaseObject (..))
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Database.Print (printDataSourcesList, printDatabase, printDatabaseJson)
import NotionCli.Commands.Database.Types (DatabaseCommand (..), DatabaseGetOpts (..), DatabaseListDSOpts (..))
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Config.Types (ResolvedConfig (..))

handleDatabaseCommand :: ResolvedConfig -> Methods -> DatabaseCommand -> IO ()
handleDatabaseCommand config methods = \case
    DatabaseGet DatabaseGetOpts{databaseId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) databaseId
        db <- retrieveDatabase methods (UUID resolvedId)
        case outputFormat of
            Json -> printDatabaseJson db
            _ -> printDatabase db
    DatabaseListDataSources DatabaseListDSOpts{databaseId} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) databaseId
        db <- retrieveDatabase methods (UUID resolvedId)
        printDataSourcesList (Vector.toList (dataSources db))
