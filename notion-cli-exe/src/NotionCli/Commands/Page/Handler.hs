module NotionCli.Commands.Page.Handler
  ( handlePageCommand,
    fetchParentSchema,
  )
where

import Control.Exception (IOException, SomeAsyncException, SomeException, fromException, throwIO, try)
import Control.Lens ((&), (.~))
import Control.Monad (unless, when)
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Foldable (for_)
import Data.Generics.Labels ()
import Data.Map.Strict qualified as Map
import Data.Maybe (catMaybes)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.Encoding qualified as TextEncoding
import Data.Text.IO qualified as TextIO
import Data.Traversable (for)
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.BlockContent (BlockContent)
import Notion.V1.Blocks (AppendBlockChildren (..))
import Notion.V1.Common (Parent (..), UUID (..))
import Notion.V1.DataSources (DataSourceObject (..))
import Notion.V1.Databases (DataSource (..), DatabaseObject (..))
import Notion.V1.Error (APIErrorCode (..), NotionError (..))
import Notion.V1.Pages (PageObject (..), mkCreatePage, mkUpdatePage)
import Notion.V1.Pages qualified as Pages
import Notion.V1.Properties (PropertySchema (..))
import Notion.V1.PropertyValue (PropertyValue (..), RelationRef (..), fileUploadFilesValue, peopleValue, relationValue, titleValue)
import Notion.V1.RichText (RichText (..), RichTextContent (..), TextContent (..), defaultAnnotations)
import NotionCli.Alias (setAlias, withAliasDb)
import NotionCli.Alias.Resolve (resolveIdOrAlias)
import NotionCli.Alias.Slug (toSlug)
import NotionCli.Alias.Types (ResourceType (..))
import NotionCli.Commands.Page.Delete (runPageDelete)
import NotionCli.Commands.Page.Edit (EditInputs (..), EditUsageError (..), buildEditRequest, decodeReplaceFile, diagnoseMismatches, renderMismatch, requestUpdates, summarizeNotionMessage)
import NotionCli.Commands.Page.Links (extractLinks, printLinks, printLinksJson)
import NotionCli.Commands.Page.MarkdownReport (MarkdownMode (..), MarkdownReport (..), buildMarkdownReport)
import NotionCli.Commands.Page.PeopleResolve (newMethodsPeopleResolver)
import NotionCli.Commands.Page.Print (extractTitle, printPage, printPageJson, printPageProps, printPagePropsJson)
import NotionCli.Commands.Page.PropertyParse (parsePropertyValue)
import NotionCli.Commands.Page.Types (AssignOp (..), MarkdownSource (..), OutputFormat (..), PageCommand (..), PageCreateOpts (..), PageEditOpts (..), PageGetOpts (..), PageLinksOpts (..), PagePropsOpts (..), PageSetOpts (..), ParentRef (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Error (formatNotionError)
import NotionCli.FileUpload (uploadFileWithProgress)
import NotionCli.Fzf (FzfConfig)
import NotionCli.Fzf.AliasSelector (resolveWithFzf)
import NotionCli.Markdown.Chunk (ChunkError (..), chunkForCreate)
import NotionCli.Markdown.ToBlocks (markdownToBlocks)
import NotionCli.MimeType (inferMimeType)
import NotionCli.Pagination (fetchAll)
import NotionCli.Pretty (bold)
import System.Directory (doesFileExist)
import System.Exit (ExitCode (..), exitFailure, exitWith)
import System.FilePath (takeFileName)
import System.IO (hFlush, hIsTerminalDevice, stderr, stdin, stdout)

handlePageCommand :: (Text -> IO Text) -> FzfConfig -> ResolvedConfig -> Methods -> PageCommand -> IO ()
handlePageCommand resolveUser fzfConfig config methods = \case
  PageGet PageGetOpts {pageId = mPageId, outputFormat, strict} -> do
    let ResolvedConfig {dataDir = dir} = config
        wantsMarkdown = case outputFormat of
          Markdown -> True
          MarkdownJson -> True
          _ -> False
    when (strict && not wantsMarkdown) $ do
      TextIO.hPutStrLn stderr "Error: --strict only applies to --markdown output."
      exitFailure
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
    let uuid = UUID resolvedId
        emitMarkdown mode = do
          pm <- retrievePageMarkdown methods uuid Nothing
          let MarkdownReport {stdoutBytes, stderrLines, exitCode} = buildMarkdownReport mode strict pm
          LBS.putStr stdoutBytes
          -- Flush first so a warning never lands in the middle of the markdown.
          hFlush stdout
          for_ stderrLines (TextIO.hPutStrLn stderr)
          when (exitCode /= ExitSuccess) (exitWith exitCode)
    case outputFormat of
      Markdown -> emitMarkdown MarkdownText
      MarkdownJson -> emitMarkdown MarkdownAsJson
      Json -> do
        page <- retrievePage methods uuid
        blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
        printPageJson page blocks
      Human -> do
        page <- retrievePage methods uuid
        blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
        printPage page blocks
  PageLinks PageLinksOpts {pageId = mPageId, jsonOutput} -> do
    let ResolvedConfig {dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
    let uuid = UUID resolvedId
    page@PageObject {properties = pageProps} <- retrievePage methods uuid
    blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
    let links = extractLinks page blocks
    if jsonOutput
      then printLinksJson links
      else printLinks (extractTitle pageProps) links
  PageProps PagePropsOpts {pageId = mPageId, jsonOutput} -> do
    let ResolvedConfig {dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
    let uuid = UUID resolvedId
    PageObject {properties = pageProps, parent = pageParent} <- retrievePage methods uuid
    if jsonOutput
      then printPagePropsJson pageProps
      else do
        mSchema <- fetchParentSchema methods pageParent
        printPageProps resolveUser methods pageProps mSchema
  PageSet PageSetOpts {pageId = mPageId, propAssignments, fileAssignments, createMissingOptions} -> do
    let ResolvedConfig {dataDir = dir} = config
    when (null propAssignments && null fileAssignments) $ do
      TextIO.hPutStrLn stderr "Error: At least one --prop or --file assignment is required."
      exitFailure
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
    let uuid = UUID resolvedId
    PageObject {parent = pageParent} <- retrievePage methods uuid
    mSchema <- fetchParentSchema methods pageParent
    case mSchema of
      Nothing -> do
        TextIO.hPutStrLn stderr "Error: Cannot determine property schema for this page. The page may not belong to a database."
        exitFailure
      Just schemaMap -> do
        -- For += / -=, we need current page properties
        let needsCurrentProps = any (\(_, op, _) -> op /= OpReplace) propAssignments
        currentProps <-
          if needsCurrentProps
            then do
              PageObject {properties = p} <- retrievePage methods uuid
              pure p
            else pure Map.empty
        resolvePeople <- newMethodsPeopleResolver methods
        parsedProps <- mapM (handleAssignment resolvePeople createMissingOptions dir (workspaceName config) schemaMap currentProps) propAssignments
        fileProps <- mapM (uploadFileAssignment methods) fileAssignments
        let allProps = parsedProps <> fileProps
            update = mkUpdatePage (Map.fromList allProps)
        PageObject {url = updatedUrl} <- updatePage methods uuid update
        TextIO.putStrLn $ "Updated page: " <> updatedUrl
        for_ allProps $ \(propName, _) ->
          TextIO.putStrLn $ "  Set " <> bold propName
  PageEdit opts -> handlePageEdit config methods opts
  PageDelete opts -> do
    isTerminal <- hIsTerminalDevice stdin
    runPageDelete
      isTerminal
      stdin
      stdout
      stderr
      (resolveIdOrAlias (dataDir config) (workspaceName config) (Just PageResource))
      (retrievePage methods)
      (updatePage methods)
      opts
  PageCreate PageCreateOpts {parentRef, title, markdownSource, propAssignments, fileAssignments, aliasKey, autoAlias, jsonOutput} -> do
    let ResolvedConfig {dataDir = dir} = config
        progress = unless jsonOutput . TextIO.putStrLn
    -- Reject += and -= operators on create: there is no existing value to
    -- append to or remove from.
    when (any (\(_, op, _) -> op /= OpReplace) propAssignments) $ do
      TextIO.hPutStrLn stderr "Error: '+=' and '-=' operators are only supported by 'page set', not 'page create'."
      exitFailure
    -- Reject attempts to set the title via --prop.
    when (any (\(n, _, _) -> n == "title") propAssignments) $ do
      TextIO.hPutStrLn stderr "Error: Use --title to set the page title, not --prop."
      exitFailure
    parent <- case parentRef of
      DatabaseRef idOrAlias -> do
        rid <- resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) idOrAlias
        pure $ DatabaseParent {databaseId = UUID rid}
      DataSourceRef idOrAlias -> do
        rid <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) idOrAlias
        pure $ DataSourceParent {dataSourceId = UUID rid, parentDatabaseId = Nothing}
      PageRef idOrAlias -> do
        rid <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) idOrAlias
        pure $ PageParent {pageId = UUID rid}
    let hasAssignments = not (null propAssignments) || not (null fileAssignments)
    parsedProps <-
      if hasAssignments
        then do
          mSchema <- fetchParentSchema methods parent
          case mSchema of
            Nothing -> do
              TextIO.hPutStrLn stderr "Error: --prop/--file require a database or data-source parent. This page has a page parent with no schema."
              exitFailure
            Just schemaMap -> do
              resolvePeople <- newMethodsPeopleResolver methods
              pProps <- mapM (handleAssignment resolvePeople False dir (workspaceName config) schemaMap Map.empty) propAssignments
              fProps <- mapM (uploadFileAssignmentWithProgress progress methods) fileAssignments
              pure (pProps <> fProps)
        else pure []
    let titleRichText =
          Vector.singleton $
            RichText
              { plainText = title,
                href = Nothing,
                annotations = defaultAnnotations,
                type_ = "text",
                content = TextContentWrapper TextContent {content = title, link = Nothing}
              }
        props = Map.fromList (("title", titleValue titleRichText) : parsedProps)
    -- Build the create request and, for parsed markdown only, the
    -- list of additional chunks to append after the page exists.
    (request, restChunks, totalBlocks) <- case markdownSource of
      NoMarkdown -> pure (mkCreatePage parent props, [], 0)
      ParsedMarkdown path -> do
        src <- TextIO.readFile path
        case markdownToBlocks src of
          Left err -> do
            TextIO.hPutStrLn stderr $ "Error: markdown parse failed: " <> err
            exitFailure
          Right blocks -> case chunkForCreate 100 blocks of
            Left (BlockTooLarge ix n) -> do
              TextIO.hPutStrLn stderr $
                "Error: block at index "
                  <> Text.pack (show ix)
                  <> " contains "
                  <> Text.pack (show n)
                  <> " nested blocks (Notion limit is 100 per request). "
                  <> "Reduce the size of this block or split it across multiple top-level blocks."
              exitFailure
            Right (firstChunk, rest) ->
              let total = Vector.length blocks
               in pure
                    ( mkCreatePage parent props & #children .~ Just firstChunk,
                      rest,
                      total
                    )
      RawMarkdown path -> do
        TextIO.hPutStrLn stderr "warning: --markdown-raw is deprecated and will be removed in a future release; prefer --markdown (client-side parser)."
        src <- TextIO.readFile path
        pure (mkCreatePage parent props & #markdown .~ Just src, [], 0)
    page@PageObject {id = pageId, url} <- createPage methods request
    progress $ "Created page: " <> url
    let UUID pageIdText = pageId
    progress $ "Page ID: " <> pageIdText
    -- Append any remaining chunks. On failure, report the batch
    -- index plus the page URL so the operator can clean up.
    unless (null restChunks) $ do
      appendRemainingChunks methods pageId url (length restChunks + 1) restChunks
      progress $
        "Appended "
          <> Text.pack (show totalBlocks)
          <> " blocks across "
          <> Text.pack (show (length restChunks + 1))
          <> " batches."
    for_ parsedProps $ \(propName, _) ->
      progress $ "  Set " <> bold propName
    let mAliasKey = case (aliasKey, autoAlias) of
          (Just k, _) -> Just k
          (Nothing, True) -> Just (toSlug title)
          (Nothing, False) -> Nothing
    for_ mAliasKey $ \k -> do
      result <- try @SomeException $ withAliasDb dir $ \conn ->
        setAlias conn (workspaceName config) k PageResource pageIdText Nothing
      case result of
        Left e -> do
          rethrowAsync e
          TextIO.hPutStrLn stderr $ "Error: alias creation failed after creating page " <> pageIdText <> " (" <> url <> "). Create the alias manually; do not repeat page creation."
          exitFailure
        Right () -> progress $ "Alias " <> bold ("'" <> k <> "'") <> " created."
    when jsonOutput $ do
      LBS.putStr (Aeson.Pretty.encodePretty (Pages.pageResponseJSON page))
      TextIO.putStrLn ""

-- | @ntn page edit@. Exit statuses: 0 success; 1 other failures; 2 invalid
-- flags or unreadable input (nothing sent); 3 the page content did not
-- match (Notion refused the edit, or the pre-flight check found a
-- problem), so the page is unchanged and the caller should re-read it.
handlePageEdit :: ResolvedConfig -> Methods -> PageEditOpts -> IO ()
handlePageEdit config methods opts = do
  let ResolvedConfig {dataDir = dir} = config
      PageEditOpts {pageId = rawPageId, replaceFile, contentText, contentFile, jsonOutput} = opts
  when (replaceFile == Just "-" && contentFile == Just "-") $
    usageExit "only one of --replace-file and --content-file can read stdin (-)"
  fileUpdates <- for replaceFile $ \path -> do
    bytes <- readInput path
    either usageExit pure (decodeReplaceFile (LBS.fromStrict bytes))
  fileContent <- for contentFile $ \path -> do
    bytes <- readInput path
    case TextEncoding.decodeUtf8' bytes of
      Left _ -> usageExit ("--content-file " <> Text.pack path <> " is not valid UTF-8")
      Right text -> pure text
  let PageEditOpts {replaceOlds, replaceNews, replaceAll, replaceRange, insertAfter, insertStart, insertEnd, allowDeletingContent} = opts
      inputs =
        EditInputs
          { replaceOlds,
            replaceNews,
            replaceFileUpdates = fileUpdates,
            replaceAll,
            replaceRange,
            insertAfter,
            insertStart,
            insertEnd,
            content = maybe fileContent Just contentText,
            contentSourceCount = length (catMaybes [() <$ contentText, () <$ contentFile]),
            allowDeletingContent
          }
  request <- case buildEditRequest inputs of
    Left (EditUsageError msg) -> usageExit msg
    Right r -> pure r
  resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) rawPageId
  let uuid = UUID resolvedId
      updates = requestUpdates request
  -- Notion silently skips an unmatched search string when another update in
  -- the same request applies, so multi-update edits are checked first.
  for_ updates $ \us -> when (length us > 1) $ do
    Pages.PageMarkdown {Pages.markdown = current} <- retrievePageMarkdown methods uuid Nothing
    let problems = diagnoseMismatches current us
    unless (null problems) $ do
      TextIO.hPutStrLn stderr "ntn: the page was not changed; these search strings do not match the current page (nothing was sent):"
      mapM_ (TextIO.hPutStrLn stderr . renderMismatch) problems
      exitWith (ExitFailure 3)
  result <- try @SomeException (updatePageMarkdown methods uuid request)
  case result of
    Right response@Pages.PageMarkdown {Pages.markdown = md, Pages.truncated = isTruncated} -> do
      if jsonOutput
        then LBS.putStr (Aeson.Pretty.encodePretty response) >> TextIO.putStrLn ""
        else TextIO.putStr md
      when isTruncated $
        TextIO.hPutStrLn stderr $
          "warning: Notion returned truncated markdown; run 'ntn page get " <> rawPageId <> " --markdown' to see the full page"
    Left exc -> case fromException exc of
      Just ne@NotionError {code = ValidationError, message} -> do
        TextIO.hPutStrLn stderr (formatNotionError ne {message = summarizeNotionMessage message})
        case updates of
          Just us -> do
            diagnosis <- try @SomeException (retrievePageMarkdown methods uuid Nothing)
            case diagnosis of
              Left _ -> TextIO.hPutStrLn stderr "ntn: the page was not changed; re-read it with 'ntn page get PAGE --markdown' and redraft"
              Right Pages.PageMarkdown {Pages.markdown = current} ->
                case diagnoseMismatches current us of
                  [] -> TextIO.hPutStrLn stderr "ntn: the page was not changed; every search string is present locally, so Notion rejected the edit for another reason"
                  problems -> do
                    TextIO.hPutStrLn stderr "ntn: the page was not changed; these search strings did not match:"
                    mapM_ (TextIO.hPutStrLn stderr . renderMismatch) problems
          Nothing -> TextIO.hPutStrLn stderr "ntn: the page was not changed; check that the selection matches the current page markdown"
        exitWith (ExitFailure 3)
      Just ne -> do
        TextIO.hPutStrLn stderr (formatNotionError ne)
        exitFailure
      Nothing -> throwIO exc
  where
    usageExit :: Text -> IO a
    usageExit msg = do
      TextIO.hPutStrLn stderr ("Error: " <> msg)
      exitWith (ExitFailure 2)
    readInput :: FilePath -> IO BS.ByteString
    readInput path = do
      result <- try @IOException (if path == "-" then BS.getContents else BS.readFile path)
      case result of
        Left err -> usageExit ("cannot read " <> Text.pack path <> ": " <> Text.pack (show err))
        Right bytes -> pure bytes

-- | Handle a property assignment with support for =, +=, and -= operators.
handleAssignment :: (Text -> IO (Either Text [UUID])) -> Bool -> FilePath -> Text -> Map.Map Text PropertySchema -> Map.Map Text PropertyValue -> (Text, AssignOp, Text) -> IO (Text, PropertyValue)
handleAssignment resolvePeople createMissing dir workspace schemaMap currentProps (propName, op, rawValue) =
  case Map.lookup propName schemaMap of
    Nothing -> do
      let available = Map.keys schemaMap
      TextIO.hPutStrLn stderr $ "Error: Unknown property '" <> propName <> "'. Available properties: " <> Text.intercalate ", " available
      exitFailure
    Just schema -> case op of
      OpReplace -> do
        pv <- parseAndResolve resolvePeople propName createMissing dir workspace schema rawValue
        pure (propName, pv)
      OpAppend -> do
        case schema of
          RelationSchema {} -> do
            newPv <- parseAndResolve resolvePeople propName createMissing dir workspace schema rawValue
            let existingIds = extractRelationIds (Map.lookup propName currentProps)
                newIds = extractRelationIdsFromValue newPv
                merged = existingIds <> filter (`notElem` existingIds) newIds
            pure (propName, relationValue merged)
          _ -> do
            TextIO.hPutStrLn stderr $ "Error: Operator '+=' is only supported for relation properties, not " <> propValueType schema
            exitFailure
      OpRemove -> do
        case schema of
          RelationSchema {} -> do
            removePv <- parseAndResolve resolvePeople propName createMissing dir workspace schema rawValue
            let existingIds = extractRelationIds (Map.lookup propName currentProps)
                removeIds = extractRelationIdsFromValue removePv
                remaining = filter (`notElem` removeIds) existingIds
            pure (propName, relationValue remaining)
          _ -> do
            TextIO.hPutStrLn stderr $ "Error: Operator '-=' is only supported for relation properties, not " <> propValueType schema
            exitFailure

-- | Resolve people entries or parse a raw value and resolve relation aliases.
parseAndResolve :: (Text -> IO (Either Text [UUID])) -> Text -> Bool -> FilePath -> Text -> PropertySchema -> Text -> IO PropertyValue
parseAndResolve resolvePeople propName createMissing dir workspace schema rawValue =
  case schema of
    PeopleSchema {} -> do
      result <- resolvePeople rawValue
      case result of
        Left err -> do
          TextIO.hPutStrLn stderr $ "Error: Property '" <> propName <> "': " <> Text.replace "\r" " " (Text.replace "\n" " " err)
          exitFailure
        Right ids -> pure (peopleValue ids)
    _ -> case parsePropertyValue createMissing schema rawValue of
      Left err -> do
        TextIO.hPutStrLn stderr $ "Error: " <> err
        exitFailure
      Right pv -> resolveRelationIds dir workspace schema pv

-- | Extract relation UUIDs from an existing property value.
extractRelationIds :: Maybe PropertyValue -> [UUID]
extractRelationIds = \case
  Just (RelationValue _ refs _) -> Vector.toList (fmap (\RelationRef {id = rid} -> rid) refs)
  _ -> []

-- | Extract relation UUIDs from a freshly parsed property value.
extractRelationIdsFromValue :: PropertyValue -> [UUID]
extractRelationIdsFromValue = \case
  RelationValue _ refs _ -> Vector.toList (fmap (\RelationRef {id = rid} -> rid) refs)
  _ -> []

-- | Human-readable property type name from schema.
propValueType :: PropertySchema -> Text
propValueType = \case
  TitleSchema {} -> "title"
  RichTextSchema {} -> "rich_text"
  NumberSchema {} -> "number"
  SelectSchema {} -> "select"
  MultiSelectSchema {} -> "multi_select"
  StatusSchema {} -> "status"
  CheckboxSchema {} -> "checkbox"
  UrlSchema {} -> "url"
  EmailSchema {} -> "email"
  PhoneNumberSchema {} -> "phone_number"
  DateSchema {} -> "date"
  RelationSchema {} -> "relation"
  PeopleSchema {} -> "people"
  FilesSchema {} -> "files"
  FormulaSchema {} -> "formula"
  RollupSchema {} -> "rollup"
  CreatedTimeSchema {} -> "created_time"
  CreatedBySchema {} -> "created_by"
  LastEditedTimeSchema {} -> "last_edited_time"
  LastEditedBySchema {} -> "last_edited_by"
  UniqueIdSchema {} -> "unique_id"
  PlaceSchema {} -> "place"
  ButtonSchema {} -> "button"
  VerificationSchema {} -> "verification"
  LocationSchema {} -> "location"
  LastVisitedTimeSchema {} -> "last_visited_time"
  UnknownSchema {schemaType} -> schemaType

-- | Resolve aliases and Notion URLs in relation property values.
resolveRelationIds :: FilePath -> Text -> PropertySchema -> PropertyValue -> IO PropertyValue
resolveRelationIds dir workspace schema pv = case (schema, pv) of
  (RelationSchema {}, RelationValue _ refs _) -> do
    resolvedRefs <- Vector.mapM resolveRef refs
    pure $ relationValue (Vector.toList (fmap (\RelationRef {id = rid} -> rid) resolvedRefs))
  _ -> pure pv
  where
    resolveRef (RelationRef (UUID rawId)) = do
      resolved <- resolveIdOrAlias dir workspace (Just PageResource) rawId
      pure $ RelationRef (UUID resolved)

-- | Upload a file and return a property assignment.
uploadFileAssignment :: Methods -> (Text, FilePath) -> IO (Text, PropertyValue)
uploadFileAssignment = uploadFileAssignmentWithProgress TextIO.putStrLn

uploadFileAssignmentWithProgress :: (Text -> IO ()) -> Methods -> (Text, FilePath) -> IO (Text, PropertyValue)
uploadFileAssignmentWithProgress progress methods (propName, path) = do
  exists <- doesFileExist path
  unless exists $ do
    TextIO.hPutStrLn stderr $ "Error: File not found: " <> Text.pack path
    exitFailure
  let fileName = Text.pack (takeFileName path)
      contentType = inferMimeType path
  uploadId <- uploadFileWithProgress progress methods path fileName contentType
  pure (propName, fileUploadFilesValue [(fileName, uploadId)])

-- | Send the tail chunks produced by 'chunkForCreate' to
-- @appendBlockChildren@. The first argument is the total number of
-- batches (create call + appends) so the error message can name which
-- batch failed in 1-indexed form. On any failure, print a clear error
-- that names the batch and surfaces the page URL, then 'exitFailure'.
--
-- Chunks are appended in source order with @position = Nothing@, which
-- Notion treats as \"append at end\" — the default. This preserves the
-- document order across requests.
appendRemainingChunks :: Methods -> UUID -> Text -> Int -> [Vector BlockContent] -> IO ()
appendRemainingChunks methods pageId pageUrl totalBatches = goBatch 2
  where
    -- The first batch is the 'CreatePage' call itself, so the tail
    -- chunks start at batch 2.
    goBatch _ [] = pure ()
    goBatch k (chunk : rest) = do
      result <-
        try @SomeException $
          appendBlockChildren
            methods
            pageId
            AppendBlockChildren {children = chunk, position = Nothing}
      case result of
        Left e -> do
          rethrowAsync e
          let UUID pageIdText = pageId
          TextIO.hPutStrLn stderr $
            "Error: appended "
              <> Text.pack (show (k - 1))
              <> " of "
              <> Text.pack (show totalBatches)
              <> " batches; page "
              <> pageIdText
              <> " ("
              <> pageUrl
              <> ")"
              <> " contains partial content. "
              <> "Re-run with --markdown after deleting it, or append the remaining blocks manually. "
              <> "Cause: "
              <> case fromException e of
                Just ne -> formatNotionError ne
                Nothing -> Text.pack (show e)
          exitFailure
        Right _ -> goBatch (k + 1) rest

-- Do not turn cancellation into a normal append/alias failure.
rethrowAsync :: SomeException -> IO ()
rethrowAsync e = case fromException e :: Maybe SomeAsyncException of
  Just _ -> throwIO e
  Nothing -> pure ()

-- | Resolve the property schema from a page's parent.
fetchParentSchema :: Methods -> Parent -> IO (Maybe (Map.Map Text PropertySchema))
fetchParentSchema methods = \case
  DataSourceParent {dataSourceId = dsId} -> do
    DataSourceObject {properties = dsProps} <- retrieveDataSource methods dsId
    pure (Just dsProps)
  DatabaseParent {databaseId = dbId} -> do
    DatabaseObject {dataSources = dsList} <- retrieveDatabase methods dbId
    case Vector.toList dsList of
      [] -> pure Nothing
      (DataSource {id = dsId} : _) -> do
        DataSourceObject {properties = dsProps} <- retrieveDataSource methods dsId
        pure (Just dsProps)
  _ -> pure Nothing
