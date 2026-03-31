module NotionCli.Commands.Page.Print (
    printPage,
    printPageJson,
    extractTitle,
) where

import Data.Aeson qualified as Aeson
import Data.Aeson.Encode.Pretty qualified as Aeson.Pretty
import Data.ByteString.Lazy.Char8 qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Text.IO qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (BlockContent (..), CodeLanguage (..), FileSource (..))
import Notion.V1.Blocks (BlockObject (..))
import Notion.V1.Common (ExternalFile (..), File (..), Icon (..))
import Notion.V1.Pages (PageObject (..))
import Notion.V1.PropertyValue (PropertyValue (..))
import Notion.V1.RichText (RichText (..))
import NotionCli.Pretty (bold, dim)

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
