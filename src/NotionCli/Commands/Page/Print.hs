module NotionCli.Commands.Page.Print (
    printPage,
    printPageJson,
    printPageProps,
    printPagePropsJson,
    extractTitle,
) where

import Control.Exception (SomeException, try)
import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1 (Methods (..))
import Notion.V1.BlockContent (BlockContent (..), CodeLanguage (..), FileSource (..))
import Notion.V1.Blocks (BlockObject (..))
import Notion.V1.Common (ExternalFile (..), File (..), Icon (..), UUID (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.Properties (PropertySchema (..), SelectOption (..))
import Notion.V1.PropertyValue (FileValue (..), FormulaResult (..), PropertyValue (..), RelationRef (..), RollupResult (..), SelectOptionValue (..), UniqueIdResult (..), VerificationResult (..))
import Notion.V1.RichText (Date (..), RichText (..))
import Notion.V1.Users (UserReference (..))
import NotionCli.Pretty (bold, dim, sectionHeader)

printPage :: PageObject -> Vector BlockObject -> IO ()
printPage PageObject{properties, url} blocks = do
    Text.putStrLn $ bold (extractTitle properties)
    Text.putStrLn $ dim url
    Text.putStrLn ""
    Vector.forM_ blocks $ \block -> do
        let rendered = renderBlock block
        if Text.null rendered
            then pure ()
            else Text.putStrLn rendered

printPageJson :: PageObject -> Vector BlockObject -> IO ()
printPageJson page blocks =
    LBS.putStrLn $
        Aeson.Pretty.encodePretty $
            Aeson.object
                [ ("page", Aeson.toJSON page)
                , ("blocks", Aeson.toJSON blocks)
                ]

-- | Extract the page title from properties.
extractTitle :: Map.Map Text PropertyValue -> Text
extractTitle props =
    case filter isTitleProp (Map.elems props) of
        (TitleValue _ richTexts : _) ->
            let title = richTextsToPlainText richTexts
             in if Text.null title then "(untitled)" else title
        _ -> "(untitled)"
  where
    isTitleProp (TitleValue _ _) = True
    isTitleProp _ = False

-- | Concatenate plain text from a vector of RichText values.
richTextsToPlainText :: Vector RichText -> Text
richTextsToPlainText = Text.concat . Vector.toList . fmap plainText

-- | Display all properties on a page in human-readable format.
printPageProps :: (Text -> IO Text) -> Methods -> Map.Map Text PropertyValue -> Maybe (Map.Map Text PropertySchema) -> IO ()
printPageProps resolveUser methods props mSchema = do
    sectionHeader "Properties"
    if Map.null props
        then Text.putStrLn $ dim "  (none)"
        else mapM_ (printPropEntry resolveUser methods mSchema) (Map.toAscList props)

printPropEntry :: (Text -> IO Text) -> Methods -> Maybe (Map.Map Text PropertySchema) -> (Text, PropertyValue) -> IO ()
printPropEntry resolveUser methods mSchema (propName, pv) = do
    case pv of
        RelationValue _ refs -> do
            let count = Vector.length refs
            Text.putStrLn $ "  " <> bold propName <> "  " <> dim "relation" <> "  (" <> Text.pack (show count) <> ")"
            Vector.forM_ refs $ \RelationRef{id = relId} -> do
                let UUID uid = relId
                mTitle <- fetchRelatedPageTitle methods relId
                let titleText = case mTitle of
                        Just t -> t
                        Nothing -> dim "(inaccessible)"
                Text.putStrLn $ "    " <> dim uid <> "  " <> titleText
        _ -> do
            formatted <- formatPropertyValueM resolveUser pv
            Text.putStrLn $ "  " <> bold propName <> "  " <> dim (propValueTypeName pv) <> "  " <> formatted
            case pv of
                FilesValue _ files | not (Vector.null files) -> printFileValues files
                _ -> pure ()
            case mSchema of
                Just schemaMap -> case Map.lookup propName schemaMap of
                    Just (SelectSchema{selectOptions})
                        | not (Vector.null selectOptions) ->
                            Text.putStrLn $ "    " <> dim ("options: " <> Text.intercalate ", " (Vector.toList (fmap (\SelectOption{name = n} -> n) selectOptions)))
                    Just (StatusSchema{statusOptions})
                        | not (Vector.null statusOptions) ->
                            Text.putStrLn $ "    " <> dim ("options: " <> Text.intercalate ", " (Vector.toList (fmap (\SelectOption{name = n} -> n) statusOptions)))
                    _ -> pure ()
                Nothing -> pure ()

printFileValues :: Vector FileValue -> IO ()
printFileValues = Vector.mapM_ $ \fv -> case fv of
    InternalFileValue{name, file = File{url}} ->
        Text.putStrLn $ "    " <> name <> "  " <> dim "[internal]" <> "  " <> url
    ExternalFileValue{name, external = ExternalFile{url}} ->
        Text.putStrLn $ "    " <> name <> "  " <> dim "[external]" <> "  " <> url
    FileUploadFileValue{name, fileUploadId = UUID uid} ->
        Text.putStrLn $ "    " <> name <> "  " <> dim "[upload]" <> "  " <> uid

-- | Fetch a related page's title, returning Nothing if the page is inaccessible.
fetchRelatedPageTitle :: Methods -> UUID -> IO (Maybe Text)
fetchRelatedPageTitle methods pageId = do
    result <- try @SomeException (retrievePage methods pageId)
    pure $ case result of
        Right PageObject{properties = pageProps} ->
            let title = extractTitle pageProps
             in Just title
        Left _ -> Nothing

propValueTypeName :: PropertyValue -> Text
propValueTypeName = \case
    TitleValue{} -> "title"
    RichTextValue{} -> "rich_text"
    NumberValue{} -> "number"
    SelectValue{} -> "select"
    MultiSelectValue{} -> "multi_select"
    DateValue{} -> "date"
    PeopleValue{} -> "people"
    FilesValue{} -> "files"
    CheckboxValue{} -> "checkbox"
    UrlValue{} -> "url"
    EmailValue{} -> "email"
    PhoneNumberValue{} -> "phone_number"
    FormulaValue{} -> "formula"
    RelationValue{} -> "relation"
    RollupValue{} -> "rollup"
    CreatedTimeValue{} -> "created_time"
    CreatedByValue{} -> "created_by"
    LastEditedTimeValue{} -> "last_edited_time"
    LastEditedByValue{} -> "last_edited_by"
    StatusValue{} -> "status"
    UniqueIdValue{} -> "unique_id"
    PlaceValue{} -> "place"
    ButtonValue{} -> "button"
    VerificationValue{} -> "verification"

formatPropertyValue :: PropertyValue -> Text
formatPropertyValue = \case
    TitleValue _ rts -> richTextsToPlainText rts
    RichTextValue _ rts -> richTextsToPlainText rts
    NumberValue _ (Just n) -> Text.pack (show n)
    NumberValue _ Nothing -> dim "(empty)"
    SelectValue _ (Just SelectOptionValue{name = n}) -> n
    SelectValue _ Nothing -> dim "(empty)"
    MultiSelectValue _ opts ->
        if Vector.null opts
            then dim "(empty)"
            else Text.intercalate ", " (Vector.toList (fmap (\SelectOptionValue{name = n} -> n) opts))
    DateValue _ (Just Date{start = s, end = mEnd}) ->
        s <> maybe "" (\e -> " -> " <> e) mEnd
    DateValue _ Nothing -> dim "(empty)"
    PeopleValue _ refs -> Text.pack (show (Vector.length refs)) <> " people"
    FilesValue _ files
        | Vector.null files -> dim "(empty)"
        | otherwise -> Text.pack (show (Vector.length files)) <> " files"
    CheckboxValue _ b -> if b then "true" else "false"
    UrlValue _ (Just u) -> u
    UrlValue _ Nothing -> dim "(empty)"
    EmailValue _ (Just e) -> e
    EmailValue _ Nothing -> dim "(empty)"
    PhoneNumberValue _ (Just p) -> p
    PhoneNumberValue _ Nothing -> dim "(empty)"
    FormulaValue _ result -> formatFormulaResult result
    RelationValue _ refs -> Text.pack (show (Vector.length refs)) <> " relations"
    RollupValue _ result -> formatRollupResult result
    CreatedTimeValue _ t -> t
    CreatedByValue _ UserReference{id = UUID uid} -> uid
    LastEditedTimeValue _ t -> t
    LastEditedByValue _ UserReference{id = UUID uid} -> uid
    StatusValue _ (Just SelectOptionValue{name = n}) -> n
    StatusValue _ Nothing -> dim "(empty)"
    UniqueIdValue _ UniqueIdResult{number = n, prefix = mPrefix} ->
        maybe "" (<> "-") mPrefix <> Text.pack (show n)
    PlaceValue{} -> dim "(place)"
    ButtonValue{} -> dim "(button)"
    VerificationValue _ (Just VerificationResult{state = s}) -> s
    VerificationValue _ Nothing -> dim "(unverified)"

-- | Effectful version of 'formatPropertyValue' that resolves user UUIDs to names.
formatPropertyValueM :: (Text -> IO Text) -> PropertyValue -> IO Text
formatPropertyValueM resolveUser = \case
    CreatedByValue _ UserReference{id = UUID uid} -> resolveUser uid
    LastEditedByValue _ UserReference{id = UUID uid} -> resolveUser uid
    PeopleValue _ refs
        | Vector.null refs -> pure $ dim "(empty)"
        | otherwise -> do
            names <- mapM (\UserReference{id = UUID uid} -> resolveUser uid) (Vector.toList refs)
            pure $ Text.intercalate ", " names
    other -> pure $ formatPropertyValue other

formatFormulaResult :: FormulaResult -> Text
formatFormulaResult = \case
    FormulaStringResult (Just s) -> s
    FormulaStringResult Nothing -> dim "(empty)"
    FormulaNumberResult (Just n) -> Text.pack (show n)
    FormulaNumberResult Nothing -> dim "(empty)"
    FormulaBooleanResult (Just b) -> if b then "true" else "false"
    FormulaBooleanResult Nothing -> dim "(empty)"
    FormulaDateResult (Just Date{start = s}) -> s
    FormulaDateResult Nothing -> dim "(empty)"

formatRollupResult :: RollupResult -> Text
formatRollupResult = \case
    RollupNumberResult (Just n) _ -> Text.pack (show n)
    RollupNumberResult Nothing _ -> dim "(empty)"
    RollupDateResult (Just Date{start = s}) _ -> s
    RollupDateResult Nothing _ -> dim "(empty)"
    RollupArrayResult arr _ -> Text.pack (show (Vector.length arr)) <> " items"
    RollupIncompleteResult _ -> dim "(incomplete)"
    RollupUnsupportedResult _ -> dim "(unsupported)"

-- | Output properties as JSON.
printPagePropsJson :: Map.Map Text PropertyValue -> IO ()
printPagePropsJson props =
    LBS.putStrLn $ Aeson.Pretty.encodePretty $ Aeson.toJSON props

renderBlock :: BlockObject -> Text
renderBlock BlockObject{content} = case content of
    ParagraphBlock{richText} -> extractBlockText richText
    Heading1Block{richText} -> "\n" <> bold (extractBlockText richText)
    Heading2Block{richText} -> "\n" <> bold (extractBlockText richText)
    Heading3Block{richText} -> "\n" <> bold (extractBlockText richText)
    BulletedListItemBlock{richText} -> "  * " <> extractBlockText richText
    NumberedListItemBlock{richText} -> "  1. " <> extractBlockText richText
    ToDoBlock{richText, checked} ->
        "  " <> (if checked then "[x]" else "[ ]") <> " " <> extractBlockText richText
    CodeBlock{richText, language} ->
        let lang = " (" <> showLanguage language <> ")"
            code = extractBlockText richText
            indented = Text.unlines $ map ("    " <>) (Text.lines code)
         in "  Code" <> lang <> ":\n" <> indented
    QuoteBlock{richText} -> "  > " <> extractBlockText richText
    CalloutBlock{richText, calloutIcon} ->
        let icon = case calloutIcon of
                Just (EmojiIcon{emoji}) -> emoji <> " "
                _ -> ""
         in icon <> extractBlockText richText
    DividerBlock -> "─���──────────────────────"
    ImageBlock{imageSource} -> "[Image: " <> extractFileSourceUrl imageSource <> "]"
    _ -> ""

extractBlockText :: Vector RichText -> Text
extractBlockText = richTextsToPlainText

extractFileSourceUrl :: FileSource -> Text
extractFileSourceUrl = \case
    ExternalSource ExternalFile{url} -> url
    NotionSource File{url} -> url
    _ -> "?"

showLanguage :: CodeLanguage -> Text
showLanguage = \case
    Abap -> "abap"
    Arduino -> "arduino"
    Bash -> "bash"
    Basic -> "basic"
    C -> "c"
    Clojure -> "clojure"
    CoffeeScript -> "coffeescript"
    Cpp -> "c++"
    CSharp -> "c#"
    Css -> "css"
    Dart -> "dart"
    Diff -> "diff"
    Docker -> "docker"
    Elixir -> "elixir"
    Elm -> "elm"
    Erlang -> "erlang"
    Flow -> "flow"
    Fortran -> "fortran"
    FSharp -> "f#"
    Gherkin -> "gherkin"
    Glsl -> "glsl"
    Go -> "go"
    GraphQL -> "graphql"
    Groovy -> "groovy"
    Haskell -> "haskell"
    Html -> "html"
    Java -> "java"
    JavaScript -> "javascript"
    Json -> "json"
    Julia -> "julia"
    Kotlin -> "kotlin"
    LaTeX -> "latex"
    Less -> "less"
    Lisp -> "lisp"
    LiveScript -> "livescript"
    Lua -> "lua"
    Makefile -> "makefile"
    Markdown -> "markdown"
    Markup -> "markup"
    Matlab -> "matlab"
    Mermaid -> "mermaid"
    Nix -> "nix"
    ObjectiveC -> "objective-c"
    OCaml -> "ocaml"
    Pascal -> "pascal"
    Perl -> "perl"
    Php -> "php"
    PlainText -> "plain text"
    PowerShell -> "powershell"
    Prolog -> "prolog"
    Protobuf -> "protobuf"
    Python -> "python"
    R -> "r"
    Reason -> "reason"
    Ruby -> "ruby"
    Rust -> "rust"
    Sass -> "sass"
    Scala -> "scala"
    Scheme -> "scheme"
    Scss -> "scss"
    Shell -> "shell"
    Sql -> "sql"
    Swift -> "swift"
    TypeScript -> "typescript"
    VbNet -> "vb.net"
    Verilog -> "verilog"
    Vhdl -> "vhdl"
    VisualBasic -> "visual basic"
    WebAssembly -> "webassembly"
    Xml -> "xml"
    Yaml -> "yaml"
    JavaCCppCSharp -> "java/c/c++/c#"
