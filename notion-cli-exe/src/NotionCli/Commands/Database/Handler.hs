module NotionCli.Commands.Database.Handler
  ( handleDatabaseCommand,
  )
where

import Control.Exception (SomeException, try)
import Data.Foldable (for_)
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text.IO qualified as TextIO
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.Databases (CreateDatabase (..), DataSource (..), DatabaseObject (..), InitialDataSource (..))
import Notion.V1.Properties (PropertySchema (..))
import NotionCli.Alias (setAlias, withAliasDb)
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Slug (toSlug)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.DataSource.SchemaParse (buildPropertySchema)
import NotionCli.Commands.Database.Print (printDataSourcesList, printDatabase, printDatabaseJson)
import NotionCli.Commands.Database.Types (DBPropSpec (..), DatabaseCommand (..), DatabaseCreateOpts (..), DatabaseGetOpts (..), DatabaseListDSOpts (..))
import NotionCli.Commands.Page.Handler (rethrowAsync)
import NotionCli.Commands.Page.PropertyParse (plainTextRichText)
import NotionCli.Commands.Page.Types (OutputFormat (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import NotionCli.Pretty (bold)
import System.Exit (exitFailure)
import System.IO (stderr)

handleDatabaseCommand :: FzfConfig -> ResolvedConfig -> Methods -> DatabaseCommand -> IO ()
handleDatabaseCommand fzfConfig config methods = \case
  DatabaseGet DatabaseGetOpts {databaseId = mDatabaseId, outputFormat} -> do
    let ResolvedConfig {dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DatabaseResource) mDatabaseId
    db <- retrieveDatabase methods (UUID resolvedId)
    case outputFormat of
      Json -> printDatabaseJson db
      _ -> printDatabase db
  DatabaseListDataSources DatabaseListDSOpts {databaseId = mDatabaseId} -> do
    let ResolvedConfig {dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DatabaseResource) mDatabaseId
    db <- retrieveDatabase methods (UUID resolvedId)
    printDataSourcesList (Vector.toList (dataSources db))
  DatabaseCreate opts -> handleDatabaseCreate config methods opts

handleDatabaseCreate :: ResolvedConfig -> Methods -> DatabaseCreateOpts -> IO ()
handleDatabaseCreate config methods DatabaseCreateOpts {parentPage, title, propSpecs, titlePropName, aliasKey, autoAlias, outputFormat} = do
  let ResolvedConfig {dataDir = dir} = config
  parentId <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) parentPage
  -- Build the initial data source schema from the --prop specs.
  builtProps <- case traverse buildSpec propSpecs of
    Left err -> do
      TextIO.hPutStrLn stderr ("Error: " <> err)
      exitFailure
    Right ps -> pure ps
  -- Notion requires exactly one title property. Inject one named
  -- 'titlePropName' unless the user already supplied a title-typed prop.
  let hasTitle = any (isTitleSchema . snd) builtProps
      titleEntry = (titlePropName, TitleSchema {schemaId = "", schemaName = "", schemaDescription = Nothing})
      propMap = Map.fromList (if hasTitle then builtProps else titleEntry : builtProps)
  let request =
        CreateDatabase
          { parent = PageParent {pageId = UUID parentId},
            title = Just (Vector.singleton (plainTextRichText title)),
            initialDataSource = Just InitialDataSource {properties = Just propMap},
            icon = Nothing,
            cover = Nothing,
            description = Nothing,
            isInline = Nothing,
            databaseType = Nothing
          }
  db@DatabaseObject {id = UUID dbId, url = dbUrl, dataSources = dsList} <- createDatabase methods request
  let progress = case outputFormat of
        Json -> const (pure ())
        _ -> TextIO.putStrLn
  progress $ "Created database: " <> bold title
  progress $ "Database ID: " <> dbId
  for_ (Vector.toList dsList) $ \DataSource {id = UUID dsId} ->
    progress $ "Data source ID: " <> dsId
  let mAliasKey = case (aliasKey, autoAlias) of
        (Just k, _) -> Just k
        (Nothing, True) -> Just (toSlug title)
        (Nothing, False) -> Nothing
  for_ mAliasKey $ \k -> do
    result <- try @SomeException $ withAliasDb dir $ \conn ->
      setAlias conn (workspaceName config) k DatabaseResource dbId Nothing
    case result of
      Left e -> do
        rethrowAsync e
        TextIO.hPutStrLn stderr $ "Error: alias creation failed after creating database " <> dbId <> " (" <> dbUrl <> "). Create the alias manually; do not repeat database creation."
        exitFailure
      Right () -> progress $ "Alias " <> bold ("'" <> k <> "'") <> " created."
  case outputFormat of
    Json -> printDatabaseJson db
    _ -> pure ()
  where
    buildSpec :: DBPropSpec -> Either Text (Text, PropertySchema)
    buildSpec DBPropSpec {specName, specType, specOptions} =
      case buildPropertySchema specType specOptions Nothing Nothing Nothing of
        Left err -> Left ("property '" <> specName <> "': " <> err)
        Right schema -> Right (specName, schema)

isTitleSchema :: PropertySchema -> Bool
isTitleSchema TitleSchema {} = True
isTitleSchema _ = False
