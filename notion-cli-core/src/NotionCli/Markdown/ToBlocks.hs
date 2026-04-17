{- | Translate CommonMark/GFM markdown into a vector of Notion 'BlockContent'
values suitable for the @children@ field of a @CreatePage@ request.
-}
module NotionCli.Markdown.ToBlocks (
    markdownToBlocks,
) where

import CMarkGFM (
    ListAttributes (..),
    ListType (..),
    Node (..),
    NodeType (..),
    commonmarkToNode,
    extAutolink,
    extStrikethrough,
    extTable,
    optFootnotes,
 )
import Data.Maybe (maybeToList)
import Data.Text (Text)
import Data.Text qualified as Text
import Data.Vector (Vector)
import Data.Vector qualified as Vector
import Notion.V1.BlockContent (
    BlockContent (..),
    CodeLanguage (..),
    FileSource (..),
    bulletedListItemBlock,
    calloutBlock,
    codeBlock,
    dividerBlock,
    headingBlock,
    numberedListItemBlock,
    paragraphBlock,
    quoteBlock,
    toDoBlock,
    withChildren,
 )
import Notion.V1.Common (ExternalFile (..), Icon (..))
import Notion.V1.RichText (
    Annotations (..),
    Link (..),
    RichText (..),
    RichTextContent (..),
    TextContent (..),
    defaultAnnotations,
 )

{- | Parse a markdown document and translate it to Notion block content.

Always succeeds at parsing — cmark-gfm is a total parser — but the result
is wrapped in 'Either' so future validation passes can reject inputs
without changing the signature.
-}
markdownToBlocks :: Text -> Either Text (Vector BlockContent)
markdownToBlocks src =
    let Node _ _ topLevel = commonmarkToNode opts exts (stripFrontMatter src)
     in Right (Vector.fromList (concatMap blockNode topLevel))
  where
    opts = [optFootnotes]
    -- Note: @extTaskList@ is intentionally omitted. The 0.2.6 Haskell
    -- binding silently strips the @[ ]@/@[x]@ marker when the extension
    -- is enabled but does not expose the task-list state on the AST, so
    -- we detect tasks ourselves in 'taskListState' by pattern-matching on
    -- the leading TEXT child of a list item.
    exts = [extStrikethrough, extTable, extAutolink]

{- | Strip a leading YAML front-matter block of the shape

>    ---\n<body>\n---\n

from the source text. Returns the input unchanged if the document does
not begin with @---\\n@, or if no closing @\\n---\\n@ (or @\\n---@ at
EOF) is found.

Matching is deliberately narrow: only a contiguous @---@ fence at the
very start of the document is stripped. An interior @---@ that happens
to be a thematic break is left alone.
-}
stripFrontMatter :: Text -> Text
stripFrontMatter src
    | Just rest <- Text.stripPrefix "---\n" src =
        case findClose rest of
            Just remainder -> remainder
            Nothing -> src
    | otherwise = src
  where
    -- Locate the closing @---@ fence. It must appear at the start of a
    -- line, either followed by a newline (body continues) or at EOF.
    -- Skips past occurrences of @\\n---@ that are not a line by themselves
    -- (e.g., @\\n---foo@).
    findClose t =
        case Text.breakOn "\n---" t of
            (_, "") -> Nothing
            (_, after) ->
                let afterFence = Text.drop 4 after -- drop "\n---"
                 in case Text.uncons afterFence of
                        Just ('\n', r) -> Just r
                        Nothing -> Just ""
                        Just _ ->
                            -- Not a closing fence; skip past this "\n"
                            -- and keep looking in what remains.
                            findClose (Text.drop 1 after)

-- ---------------------------------------------------------------------------
-- Block-level translation
-- ---------------------------------------------------------------------------

{- | Convert a single block-level node into one or more 'BlockContent' values.
Most nodes produce exactly one block; 'LIST' expands to one block per item.
-}
blockNode :: Node -> [BlockContent]
blockNode (Node _ nt children) = case nt of
    PARAGRAPH -> paragraphFromChildren children
    HEADING level ->
        [headingBlock (clampHeadingLevel level) (inlineNodes children)]
    BLOCK_QUOTE -> [blockQuote children]
    CODE_BLOCK info body ->
        [codeBlock (codeRichText body) (codeLanguage info)]
    LIST attrs -> concatMap (listItem attrs) children
    ITEM -> blockItemFallback children
    THEMATIC_BREAK -> [dividerBlock]
    TABLE aligns -> [tableBlock aligns children]
    HTML_BLOCK raw -> maybeToList (htmlBlock raw)
    FOOTNOTE_DEFINITION -> [footnoteDefinition children]
    CUSTOM_BLOCK _ _ -> paragraphFromChildren children
    DOCUMENT -> concatMap blockNode children
    -- Nodes that are not block-level but may appear; treat as paragraph.
    TEXT _ -> [paragraphBlock (inlineNodes [Node Nothing nt []])]
    _ -> []

{- | Produce paragraph blocks from a list of children. If the paragraph
contains a single block-level IMAGE and no other meaningful content,
produce an image block instead.

Paragraphs whose rich text is entirely empty or whitespace are dropped;
Notion does not need a \"blank line\" block to produce visual spacing.
-}
paragraphFromChildren :: [Node] -> [BlockContent]
paragraphFromChildren children = case children of
    [Node _ (IMAGE url title) altChildren] ->
        [imageBlockFrom url title altChildren]
    _ -> maybeToList (nonEmptyParagraph (inlineNodes children))

{- | Build a paragraph block unless the given rich text is effectively
empty (no runs, or all runs contain only whitespace). Returns 'Nothing'
when the paragraph would add nothing visible.
-}
nonEmptyParagraph :: Vector RichText -> Maybe BlockContent
nonEmptyParagraph rts
    | Vector.null rts = Nothing
    | all isWhitespaceRun (Vector.toList rts) = Nothing
    | otherwise = Just (paragraphBlock rts)
  where
    isWhitespaceRun RichText{plainText = t} =
        Text.all isSpaceOrBreak t
    isSpaceOrBreak c = c == ' ' || c == '\t' || c == '\n' || c == '\r'

{- | A list item with its parent list's attributes. Recognises GitHub task
list syntax (@[ ]@ / @[x]@) on the leading paragraph and emits a to_do
block in that case.
-}
listItem :: ListAttributes -> Node -> [BlockContent]
listItem attrs (Node _ _ itemChildren) =
    case taskListState itemChildren of
        Just (checked, stripped) ->
            [withChildren (toDoBlock (inlineNodes stripped) checked) (subChildren (drop 1 itemChildren))]
        Nothing -> [plainItem itemChildren]
  where
    plainItem cs =
        let (rt, rest) = splitLeadingParagraph cs
            subs = subChildren rest
         in case listType attrs of
                BULLET_LIST -> withChildren (bulletedListItemBlock rt) subs
                ORDERED_LIST -> withChildren (numberedListItemBlock rt) subs

{- | When a list item has no children at all, emit an empty bulleted item.
Shouldn't happen for well-formed markdown but guards against surprise.
-}
blockItemFallback :: [Node] -> [BlockContent]
blockItemFallback cs = [bulletedListItemBlock (inlineNodes cs)]

{- | Split an item's children into (leading rich text, remaining blocks).
The first PARAGRAPH's inlines become the item's rich text; everything
after it becomes nested children.
-}
splitLeadingParagraph :: [Node] -> (Vector RichText, [Node])
splitLeadingParagraph [] = (Vector.empty, [])
splitLeadingParagraph (Node _ PARAGRAPH pChildren : rest) =
    (inlineNodes pChildren, rest)
splitLeadingParagraph all_@(Node _ nt _ : _)
    | isBlockNode nt = (Vector.empty, all_)
    | otherwise = (inlineNodes all_, [])

-- | Convert the non-leading children of a list item into nested blocks.
subChildren :: [Node] -> Vector BlockContent
subChildren = Vector.fromList . concatMap blockNode

{- | Detect whether an ITEM encodes a GFM task list entry. Returns the
checked state and a rewritten first-paragraph inline list with the
@[ ]@/@[x]@ prefix stripped when it does.
-}
taskListState :: [Node] -> Maybe (Bool, [Node])
taskListState (Node mp PARAGRAPH pChildren : _) = do
    (checked, rewritten) <- stripTaskMarker pChildren
    pure (checked, [Node mp PARAGRAPH rewritten])
taskListState _ = Nothing

{- | Match the leading inline of a paragraph's children against a task-list
checkbox (@[ ]@, @[x]@, @[X]@). Returns the checked state and the inline
list with the marker stripped.
-}
stripTaskMarker :: [Node] -> Maybe (Bool, [Node])
stripTaskMarker (Node mp (TEXT t) [] : rest)
    | Just (checked, t') <- matchTaskPrefix t =
        let stripped = Text.stripStart t'
            head_ =
                if Text.null stripped
                    then []
                    else [Node mp (TEXT stripped) []]
         in Just (checked, head_ <> rest)
stripTaskMarker _ = Nothing

{- | Match a leading @[ ] @ / @[x] @ / @[X] @ checkbox. Returns the checked
state and the remainder of the text.
-}
matchTaskPrefix :: Text -> Maybe (Bool, Text)
matchTaskPrefix t
    | Just rest <- Text.stripPrefix "[ ] " t = Just (False, rest)
    | Just rest <- Text.stripPrefix "[x] " t = Just (True, rest)
    | Just rest <- Text.stripPrefix "[X] " t = Just (True, rest)
    -- Zero-content item: just the checkbox with no trailing space.
    | t == "[ ]" = Just (False, "")
    | t == "[x]" = Just (True, "")
    | t == "[X]" = Just (True, "")
    | otherwise = Nothing

{- | Is this NodeType a block-level construct? Used to decide whether an
item whose first child is a non-paragraph block should still have its
leading rich text pulled up.
-}
isBlockNode :: NodeType -> Bool
isBlockNode = \case
    PARAGRAPH -> True
    HEADING _ -> True
    BLOCK_QUOTE -> True
    CODE_BLOCK _ _ -> True
    LIST _ -> True
    ITEM -> True
    THEMATIC_BREAK -> True
    TABLE _ -> True
    HTML_BLOCK _ -> True
    FOOTNOTE_DEFINITION -> True
    CUSTOM_BLOCK _ _ -> True
    DOCUMENT -> True
    _ -> False

-- ---------------------------------------------------------------------------
-- Block quote / callout
-- ---------------------------------------------------------------------------

{- | Convert a BLOCK_QUOTE. Detects GitHub-style admonition syntax
(@> [!NOTE]@ / TIP / WARNING / IMPORTANT / CAUTION) on the first
paragraph and promotes the block to a 'CalloutBlock' with an emoji
icon chosen by keyword.
-}
blockQuote :: [Node] -> BlockContent
blockQuote children = case children of
    (Node _ PARAGRAPH pChildren : rest)
        | Just (keyword, rewritten) <- stripAdmonition pChildren ->
            let icon = EmojiIcon (admonitionEmoji keyword)
                leadingPara = paragraphBlock (inlineNodes rewritten)
                restBlocks = concatMap blockNode rest
                (firstRichText, nested) =
                    case leadingPara of
                        ParagraphBlock{richText} -> (richText, restBlocks)
                        _ -> (Vector.empty, restBlocks)
             in withChildren (calloutBlock firstRichText (Just icon)) (Vector.fromList nested)
    _ ->
        let rt = firstParagraphRichText children
            rest = dropFirstParagraph children
         in withChildren (quoteBlock rt) (Vector.fromList (concatMap blockNode rest))

{- | Extract the first paragraph's inlines as the block's rich text.
Remaining blocks become children. This preserves multi-paragraph quotes.
-}
firstParagraphRichText :: [Node] -> Vector RichText
firstParagraphRichText (Node _ PARAGRAPH ps : _) = inlineNodes ps
firstParagraphRichText _ = Vector.empty

dropFirstParagraph :: [Node] -> [Node]
dropFirstParagraph (Node _ PARAGRAPH _ : rest) = rest
dropFirstParagraph ns = ns

{- | Recognise @[!NOTE]@ / @[!TIP]@ / @[!WARNING]@ / @[!IMPORTANT]@ /
@[!CAUTION]@ at the start of a paragraph's inlines. Returns the
keyword and the remaining inlines with the marker stripped.
-}
stripAdmonition :: [Node] -> Maybe (Text, [Node])
stripAdmonition (Node mp (TEXT t) [] : rest) = do
    keyword <- matchAdmonition t
    let afterMarker = Text.drop (Text.length keyword + 3) t -- "[!" + keyword + "]"
        stripped = dropLeadingBreak afterMarker
        head_ =
            if Text.null stripped
                then []
                else [Node mp (TEXT stripped) []]
        rest' = dropLeadingBreak' rest
    pure (keyword, head_ <> rest')
stripAdmonition _ = Nothing

-- | Match the five GitHub admonition keywords. Case-insensitive.
matchAdmonition :: Text -> Maybe Text
matchAdmonition t =
    let lowered = Text.toLower t
     in firstMatch lowered ["note", "tip", "warning", "important", "caution"]
  where
    firstMatch _ [] = Nothing
    firstMatch s (k : ks)
        | ("[!" <> k <> "]") `Text.isPrefixOf` s = Just k
        | otherwise = firstMatch s ks

{- | Strip a single leading newline from a text, leaving other whitespace
alone. The admonition marker is followed by a newline in the AST.
-}
dropLeadingBreak :: Text -> Text
dropLeadingBreak t = case Text.uncons t of
    Just ('\n', rest) -> rest
    _ -> t

-- | Drop a leading SOFTBREAK or LINEBREAK node, if present.
dropLeadingBreak' :: [Node] -> [Node]
dropLeadingBreak' (Node _ SOFTBREAK _ : rest) = rest
dropLeadingBreak' (Node _ LINEBREAK _ : rest) = rest
dropLeadingBreak' ns = ns

-- | Emoji icon for each GitHub admonition type.
admonitionEmoji :: Text -> Text
admonitionEmoji = \case
    "note" -> "\x1F4A1" -- 💡
    "tip" -> "\x1F4A1" -- 💡
    "warning" -> "\x26A0\xFE0F" -- ⚠️
    "important" -> "\x2757" -- ❗
    "caution" -> "\x1F6D1" -- 🛑
    _ -> "\x1F4A1"

-- ---------------------------------------------------------------------------
-- Heading
-- ---------------------------------------------------------------------------

{- | Clamp a markdown heading level to the range supported by Notion
('Heading1Block' through 'Heading4Block'). H5 and H6 collapse to H4.
-}
clampHeadingLevel :: Int -> Int
clampHeadingLevel n
    | n < 1 = 1
    | n > 4 = 4
    | otherwise = n

-- ---------------------------------------------------------------------------
-- Code block
-- ---------------------------------------------------------------------------

{- | Construct a rich text vector from a raw code block body. Code block
content is always a single plain-text run.
-}
codeRichText :: Text -> Vector RichText
codeRichText body =
    let stripped = Text.dropWhileEnd (== '\n') body
     in Vector.singleton
            RichText
                { plainText = stripped
                , href = Nothing
                , annotations = defaultAnnotations
                , type_ = "text"
                , content = TextContentWrapper TextContent{content = stripped, link = Nothing}
                }

{- | Map a fenced-code info string to a Notion 'CodeLanguage'. Falls back
to 'PlainText' for empty or unknown strings.
-}
codeLanguage :: Text -> CodeLanguage
codeLanguage info =
    let token = Text.toLower (Text.takeWhile (/= ' ') (Text.strip info))
     in case token of
            "" -> PlainText
            "abap" -> Abap
            "arduino" -> Arduino
            "bash" -> Bash
            "basic" -> Basic
            "c" -> C
            "c++" -> Cpp
            "cpp" -> Cpp
            "c#" -> CSharp
            "cs" -> CSharp
            "csharp" -> CSharp
            "clojure" -> Clojure
            "clj" -> Clojure
            "coffeescript" -> CoffeeScript
            "coffee" -> CoffeeScript
            "css" -> Css
            "dart" -> Dart
            "diff" -> Diff
            "docker" -> Docker
            "dockerfile" -> Docker
            "elixir" -> Elixir
            "ex" -> Elixir
            "exs" -> Elixir
            "elm" -> Elm
            "erlang" -> Erlang
            "erl" -> Erlang
            "f#" -> FSharp
            "fs" -> FSharp
            "fsharp" -> FSharp
            "flow" -> Flow
            "fortran" -> Fortran
            "gherkin" -> Gherkin
            "glsl" -> Glsl
            "go" -> Go
            "golang" -> Go
            "graphql" -> GraphQL
            "groovy" -> Groovy
            "haskell" -> Haskell
            "hs" -> Haskell
            "html" -> Html
            "java" -> Java
            "javascript" -> JavaScript
            "js" -> JavaScript
            "json" -> Json
            "julia" -> Julia
            "kotlin" -> Kotlin
            "kt" -> Kotlin
            "latex" -> LaTeX
            "tex" -> LaTeX
            "less" -> Less
            "lisp" -> Lisp
            "livescript" -> LiveScript
            "lua" -> Lua
            "makefile" -> Makefile
            "make" -> Makefile
            "markdown" -> Markdown
            "md" -> Markdown
            "markup" -> Markup
            "matlab" -> Matlab
            "mermaid" -> Mermaid
            "nix" -> Nix
            "objective-c" -> ObjectiveC
            "objectivec" -> ObjectiveC
            "objc" -> ObjectiveC
            "ocaml" -> OCaml
            "ml" -> OCaml
            "pascal" -> Pascal
            "perl" -> Perl
            "pl" -> Perl
            "php" -> Php
            "plain text" -> PlainText
            "plaintext" -> PlainText
            "text" -> PlainText
            "txt" -> PlainText
            "powershell" -> PowerShell
            "ps" -> PowerShell
            "ps1" -> PowerShell
            "prolog" -> Prolog
            "protobuf" -> Protobuf
            "proto" -> Protobuf
            "python" -> Python
            "py" -> Python
            "r" -> R
            "reason" -> Reason
            "ruby" -> Ruby
            "rb" -> Ruby
            "rust" -> Rust
            "rs" -> Rust
            "sass" -> Sass
            "scala" -> Scala
            "scheme" -> Scheme
            "scss" -> Scss
            "sh" -> Shell
            "shell" -> Shell
            "zsh" -> Shell
            "sql" -> Sql
            "swift" -> Swift
            "typescript" -> TypeScript
            "ts" -> TypeScript
            "tsx" -> TypeScript
            "vb.net" -> VbNet
            "vbnet" -> VbNet
            "verilog" -> Verilog
            "vhdl" -> Vhdl
            "visual basic" -> VisualBasic
            "vb" -> VisualBasic
            "webassembly" -> WebAssembly
            "wasm" -> WebAssembly
            "xml" -> Xml
            "yaml" -> Yaml
            "yml" -> Yaml
            _ -> PlainText

-- ---------------------------------------------------------------------------
-- Table
-- ---------------------------------------------------------------------------

{- | Build a TableBlock from the parsed TABLE node. The first TABLE_ROW is
treated as the header row; Notion tables always carry an explicit
@has_column_header@ flag.

Note: Notion tables have no per-column alignment, so the @aligns@ input
is only used to compute the column count. This loss is recorded in the
limitation inventory as "best-effort".
-}
tableBlock :: [a] -> [Node] -> BlockContent
tableBlock aligns rows =
    let rowBlocks = fmap tableRow rows
        width = fromIntegral (length aligns)
     in TableBlock
            { tableWidth = width
            , hasColumnHeader = not (null rows)
            , hasRowHeader = False
            , children = Vector.fromList rowBlocks
            }

-- | Convert a TABLE_ROW's TABLE_CELL children into a TableRowBlock.
tableRow :: Node -> BlockContent
tableRow (Node _ _ cells) = TableRowBlock{cells = Vector.fromList (fmap cellRichText cells)}

cellRichText :: Node -> Vector RichText
cellRichText (Node _ _ inlines) = inlineNodes inlines

-- ---------------------------------------------------------------------------
-- HTML block
-- ---------------------------------------------------------------------------

{- | Render a raw HTML block as a paragraph with a @[!html]@ marker. The
exact HTML is preserved as literal text so the operator can see what
was dropped and correct it after the fact.

HTML blocks that contain only an HTML comment (possibly surrounded by
whitespace) are dropped entirely: they are invisible in every other
markdown renderer and authors typically use them as section markers
or TODOs that should not appear in the rendered page.
-}
htmlBlock :: Text -> Maybe BlockContent
htmlBlock raw
    | isHtmlCommentOnly raw = Nothing
    | otherwise =
        let marker =
                RichText
                    { plainText = "[!html] "
                    , href = Nothing
                    , annotations = defaultAnnotations{italic = True}
                    , type_ = "text"
                    , content = TextContentWrapper TextContent{content = "[!html] ", link = Nothing}
                    }
            body =
                RichText
                    { plainText = Text.stripEnd raw
                    , href = Nothing
                    , annotations = defaultAnnotations{code = True}
                    , type_ = "text"
                    , content = TextContentWrapper TextContent{content = Text.stripEnd raw, link = Nothing}
                    }
         in Just (paragraphBlock (Vector.fromList [marker, body]))

{- | Is the given HTML block body entirely a single HTML comment (with
optional surrounding whitespace)? Handles multi-line comments.
-}
isHtmlCommentOnly :: Text -> Bool
isHtmlCommentOnly raw =
    let trimmed = Text.strip raw
     in case Text.stripPrefix "<!--" trimmed of
            Nothing -> False
            Just afterOpen -> case Text.stripSuffix "-->" afterOpen of
                Nothing -> False
                Just inner ->
                    -- Reject if the inner text contains another @-->@, which
                    -- would mean the block has multiple comments or trailing
                    -- content after a comment. Rare in practice; err on the
                    -- side of preserving such blocks as @[!html]@.
                    not ("-->" `Text.isInfixOf` inner)

-- ---------------------------------------------------------------------------
-- Footnotes
-- ---------------------------------------------------------------------------

{- | Render a footnote definition as a paragraph prefixed with a marker.
Footnotes have no native Notion equivalent, so this is "best-effort"
rendering that keeps the content visible.
-}
footnoteDefinition :: [Node] -> BlockContent
footnoteDefinition cs =
    let rtList =
            Vector.cons
                RichText
                    { plainText = "[!footnote] "
                    , href = Nothing
                    , annotations = defaultAnnotations{italic = True}
                    , type_ = "text"
                    , content = TextContentWrapper TextContent{content = "[!footnote] ", link = Nothing}
                    }
                (inlineNodes cs)
     in paragraphBlock rtList

-- ---------------------------------------------------------------------------
-- Image block
-- ---------------------------------------------------------------------------

{- | Build an ImageBlock from a block-level image. The alt text is captured
as the caption.
-}
imageBlockFrom :: Text -> Text -> [Node] -> BlockContent
imageBlockFrom url _title altChildren =
    ImageBlock
        { imageSource = ExternalSource (ExternalFile{url = url})
        , caption = inlineNodes altChildren
        }

-- ---------------------------------------------------------------------------
-- Inline translation
-- ---------------------------------------------------------------------------

{- | Convert a list of inline nodes into a rich text vector under the
default annotation set. Nested emphasis/strong/code/strikethrough/link
compose by OR-ing annotations.

After inline-node walking, 'mergeBreaks' folds adjacent runs together
when their annotations and link state agree, and absorbs pure-@\\n@
runs into a neighbouring run. This keeps the per-block @rich_text@
array well under Notion's 100-entry cap on paragraphs with many soft
breaks.
-}
inlineNodes :: [Node] -> Vector RichText
inlineNodes = mergeBreaks . Vector.fromList . concatMap (inlineNode defaultAnnotations Nothing)

{- | Fold a rich text vector so that consecutive runs which share
annotations, link state, @href@, and type are concatenated into a
single run. A pure-@\\n@ break run is always merged into an adjacent
run (the preceding one if it matches, otherwise the following one).

Before:

>    [ "hello"                              -- plain
>    , "\\n"                                -- plain
>    , "world"                              -- plain
>    ]

After:

>    [ "hello\\nworld" ]

The resulting document renders identically in Notion but consumes one
entry in the block's @rich_text@ array instead of three.
-}
mergeBreaks :: Vector RichText -> Vector RichText
mergeBreaks = Vector.fromList . go . Vector.toList
  where
    go [] = []
    go (x : rest) = goAccum x rest

    goAccum acc [] = [acc]
    goAccum acc (y : ys)
        | canMerge acc y = goAccum (concatRuns acc y) ys
        | isNewlineRun y =
            -- Fold this break into the following run if it is compatible.
            case ys of
                (z : zs) | canMerge y z -> goAccum acc (concatRuns y z : zs)
                _ -> acc : goAccum y ys
        | otherwise = acc : goAccum y ys

    isNewlineRun RichText{plainText = t} = t == "\n"

    canMerge a@RichText{content = ca} b@RichText{content = cb} =
        annotations a == annotations b
            && href a == href b
            && type_ a == type_ b
            && sameTextLink ca cb

    sameTextLink ca cb = case (ca, cb) of
        (TextContentWrapper TextContent{link = la}, TextContentWrapper TextContent{link = lb}) ->
            la == lb
        _ -> False

    concatRuns a@RichText{content = ca} b =
        let t = plainText a <> plainText b
            link' = case ca of
                TextContentWrapper TextContent{link = l} -> l
                _ -> Nothing
         in RichText
                { plainText = t
                , href = href a
                , annotations = annotations a
                , type_ = type_ a
                , content = TextContentWrapper TextContent{content = t, link = link'}
                }

{- | Walk an inline node, threading the current annotation set and any
ambient link. Unsupported nodes fall back to plain text.
-}
inlineNode :: Annotations -> Maybe Link -> Node -> [RichText]
inlineNode ann mLink (Node _ nt children) = case nt of
    TEXT t -> [mkRun ann mLink t]
    CODE t ->
        [mkRun (ann{code = True}) mLink t]
    EMPH ->
        concatMap (inlineNode (ann{italic = True}) mLink) children
    STRONG ->
        concatMap (inlineNode (ann{bold = True}) mLink) children
    STRIKETHROUGH ->
        concatMap (inlineNode (ann{strikethrough = True}) mLink) children
    LINK url _title ->
        let lnk = Just (Link{url = url})
         in case children of
                [] -> [mkRun ann lnk url]
                _ -> concatMap (inlineNode ann lnk) children
    IMAGE url _title ->
        let altText = plainTextFromNodes children
            body = if Text.null altText then url else altText
         in [mkRun ann (Just (Link{url = url})) body]
    SOFTBREAK -> [mkRun ann mLink "\n"]
    LINEBREAK -> [mkRun ann mLink "\n"]
    HTML_INLINE t -> [mkRun ann mLink t]
    CUSTOM_INLINE _ _ -> concatMap (inlineNode ann mLink) children
    FOOTNOTE_REFERENCE -> [mkRun ann mLink (plainTextFromNodes children)]
    _ -> concatMap (inlineNode ann mLink) children

{- | Flatten inline children to plain text, dropping all formatting. Used
for contexts where only text is meaningful (e.g., image alt text).
-}
plainTextFromNodes :: [Node] -> Text
plainTextFromNodes = Text.concat . fmap plainTextNode

plainTextNode :: Node -> Text
plainTextNode (Node _ nt cs) = case nt of
    TEXT t -> t
    CODE t -> t
    HTML_INLINE t -> t
    SOFTBREAK -> " "
    LINEBREAK -> "\n"
    _ -> plainTextFromNodes cs

{- | Build a single RichText run from a text payload plus the current
annotation/link state.
-}
mkRun :: Annotations -> Maybe Link -> Text -> RichText
mkRun ann mLink t =
    RichText
        { plainText = t
        , href = fmap (\l -> case l of Link u -> u) mLink
        , annotations = ann
        , type_ = "text"
        , content = TextContentWrapper TextContent{content = t, link = mLink}
        }
