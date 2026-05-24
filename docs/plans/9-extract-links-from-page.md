---
id: 9
slug: extract-links-from-page
title: "Extract links from a Notion page"
kind: exec-plan
created_at: 2026-03-31T03:37:12Z
intention: "intention_01kmzpyfm7ev8bge8cd231hm8r"
---


# Extract links from a Notion page

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can run `notion-cli page links <PAGE_ID_OR_ALIAS>` to extract
every URL found in a Notion page. The command scans block content (paragraphs, headings,
lists, bookmarks, embeds, link previews, images) and page properties (URL properties,
rich text with embedded links) and prints a deduplicated list of URLs with contextual
labels indicating where each link was found. This is useful for auditing external
references, building link inventories, or piping URLs into other tools.

A user who runs `notion-cli page links my-page` will see output like:

    Links in "My Page Title"

    paragraph    https://example.com/article
    bookmark     https://notion.so/some-page
    heading_1    https://docs.example.com/api
    property     https://github.com/org/repo

With `--json`, the output is a JSON array of objects containing `url`, `source` (block
type or "property"), and `text` (the anchor text, if any).


## Progress

- [x] Create `src/NotionCli/Commands/Page/Links.hs` with link extraction logic (2026-03-30)
- [x] Add `PageLinks` constructor to `PageCommand` in `src/NotionCli/Commands/Page/Types.hs` (2026-03-30)
- [x] Add `PageLinksOpts` record to `src/NotionCli/Commands/Page/Types.hs` (2026-03-30)
- [x] Add `links` subcommand parser in `src/NotionCli/Commands/Page/Parser.hs` (2026-03-30)
- [x] Add `PageLinks` case to handler in `src/NotionCli/Commands/Page/Handler.hs` (2026-03-30)
- [x] Register the new module in `notion-cli.cabal` (2026-03-30)
- [x] Update `notion-client` version constraint in `notion-cli.cabal` to `>=0.6.0.0 && <0.7` (2026-03-30)
- [x] Update `Print.hs` to use typed `BlockContent` (required by `notion-client` 0.6.0.0) (2026-03-30)
- [x] Export `extractTitle` from `Print.hs` for use by handler (2026-03-30)
- [x] Build with `cabal build` (2026-03-30)
- [x] Verify help output for `page links` and `page --help` (2026-03-30)
- [x] Manually test against a real Notion page with various link types (2026-03-30)
- [x] Verify `page get` still works after Print.hs typed block changes (2026-03-30)


## Surprises & Discoveries

- **Print.hs required updating for typed blocks.** The `notion-client` 0.6.0.0 upgrade
  changed `BlockObject.content` from `Value` to `BlockContent`, which broke `Print.hs`
  at compile time. Updated `renderBlock` and all helpers to pattern-match on typed
  constructors instead of JSON `Value` traversal. This was not anticipated in the
  original plan but was a prerequisite for building.

- **`notion-client` version constraint needed bumping.** The cabal file constrained
  `notion-client` to `>=0.5.0.0 && <0.6`, but the library is now 0.6.0.0. Updated to
  `>=0.6.0.0 && <0.7`.

- **Ambiguous `url` field selectors.** GHC2024's `DuplicateRecordFields` caused
  ambiguity between `PageLink.url`, `ExternalFile.url`, `File.url`, `BlockContent.url`,
  and `PageObject.url`. Resolved by using record pattern matching (`link@PageLink{url = u}`)
  instead of bare field selectors.


## Decision Log

- Decision: Implement as a `page links` subcommand rather than a flag on `page get`.
  Rationale: Link extraction is a distinct use case from viewing page content. A
  subcommand keeps the output clean and allows its own flags (e.g., `--json`,
  future `--filter`). It follows the existing pattern where `page get` and
  `page create` are separate subcommands.
  Date: 2026-03-30

- Decision: Extract links from typed block content rather than using the markdown endpoint.
  Rationale: The markdown endpoint returns Notion-flavored markdown that may not
  preserve all link types (bookmarks, embeds, link previews). Working with the
  typed `BlockContent` data gives access to every link source with compile-time
  safety. The existing `page get` handler already fetches blocks this way.
  Date: 2026-03-30

- Decision: Deduplicate URLs in the output by default.
  Rationale: Pages often contain the same link multiple times (e.g., in a heading and
  in body text). Users who want all occurrences can use `--json` which includes every
  occurrence with its source context.
  Date: 2026-03-30

- Decision: Use typed `BlockContent` pattern matching instead of JSON `Value` traversal.
  Rationale: `notion-client` 0.6.0.0 replaced the untyped `content :: Value` field on
  `BlockObject` with a fully typed `content :: BlockContent` sum type. Pattern matching
  on constructors is safer (compiler catches missing cases), more readable, and
  eliminates the need for Aeson JSON parsing in the extraction logic. The `Print.hs`
  module still uses the old `Value` approach for rendering, but the Links module should
  use the new typed approach from the start.
  Date: 2026-03-30


## Outcomes & Retrospective

**Build and help output verified.** `cabal build` succeeds cleanly, and `page links`
appears in `page --help` alongside `get` and `create`. The `--help` for `page links`
shows the expected usage with optional `PAGE_ID_OR_ALIAS` and `--json` flag.

**Print.hs upgraded as a side effect.** The `notion-client` 0.6.0.0 upgrade broke
`Print.hs` which was using `Value`-based JSON traversal. It was rewritten to use typed
`BlockContent` pattern matching, which is cleaner and safer. This was unanticipated
scope but necessary for compilation.

**Manual testing passed.** Created a test page (ID `33499d8a-8dd8-8129-8b49-ffa0aab1b750`)
with links in paragraphs, headings, bulleted/numbered lists, quotes, and a duplicate
link. Human output correctly extracted 7 unique URLs with source labels. JSON output
included all 8 occurrences with anchor text. Deduplication in human mode works (the
duplicate `github.com` link appeared only once). `page get` continues to work correctly
after the Print.hs typed block migration.


## Context and Orientation

### Project structure

This is a Haskell CLI tool (`notion-cli`) using GHC2024 with `optparse-applicative` for
argument parsing. Each command follows a four-file pattern: a thin re-export module
(`Commands/Page.hs`), a types module (`Commands/Page/Types.hs`), a parser module
(`Commands/Page/Parser.hs`), and a handler module (`Commands/Page/Handler.hs`). Some
commands have an additional print module for formatting output.

The project uses `notion-client` (a local Haskell library at
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`) which provides
type-safe Notion API bindings. The `Methods` record from `Notion.V1` contains all API
methods, including `retrievePage`, `listBlockChildren`, and
`retrievePageMarkdown`.

### How blocks and links are represented

As of `notion-client` 0.6.0.0, `BlockObject` carries a fully typed `content :: BlockContent`
field instead of a generic Aeson `Value`. The `BlockContent` sum type (defined in
`Notion.V1.BlockContent`) has one constructor per block kind. The `type_` field still holds
the block type name as `Text`, but link extraction should pattern-match on `BlockContent`
constructors directly.

Links appear in several places within block content:

1. **Rich text inline links** — Blocks like `ParagraphBlock`, `Heading1Block`,
   `Heading2Block`, `Heading3Block`, `BulletedListItemBlock`, `NumberedListItemBlock`,
   `ToDoBlock`, `ToggleBlock`, `QuoteBlock`, `CalloutBlock`, and `CodeBlock` carry a
   `richText :: Vector RichText` field. Each `RichText` has an `href :: Maybe Text`
   field. Non-`Nothing` `href` values are URLs.

2. **Bookmark blocks** — `BookmarkBlock { url :: Text, caption :: Vector RichText }`.
   The `url` field is the bookmarked URL.

3. **Embed blocks** — `EmbedBlock { url :: Text }`.

4. **Link preview blocks** — `LinkPreviewBlock { url :: Text }`.

5. **Media blocks (image, video, audio, file, pdf)** — `ImageBlock`, `VideoBlock`,
   `AudioBlock`, `FileBlock`, `PdfBlock` carry a `FileSource` field (`imageSource`,
   `videoSource`, `audioSource`, `fileSource`, `pdfSource`). `FileSource` is a sum
   type with `ExternalSource ExternalFile` (where `ExternalFile` has `url :: Text`)
   and `NotionSource File` (where `File` has `url :: Text`).

6. **Table row cells** — `TableRowBlock { cells :: Vector (Vector RichText) }`. Each
   cell is a `Vector RichText` that may contain `href` links.

Links also appear in page properties (unchanged from previous `notion-client` versions):

1. **URL properties** — `UrlValue` in the `PropertyValue` type contains `Maybe Text`
   with the URL.

2. **Rich text properties** — `RichTextValue` and `TitleValue` contain `Vector RichText`
   where each `RichText` has an `href :: Maybe Text` field.

### Key existing modules

- **`src/NotionCli/Commands/Page/Handler.hs`** — The `PageGet` case shows the pattern
  for resolving a page ID (with FZF fallback), fetching the page object, and fetching
  all child blocks via `fetchAll`. This is the exact same data-fetching pattern the new
  `PageLinks` case will follow.

- **`src/NotionCli/Commands/Page/Print.hs`** — Contains `extractTitle` (not exported)
  for extracting the page title from properties, and `renderBlock` which still uses the
  old `Value`-based approach for block rendering. The Links module will **not** follow
  this pattern — it will pattern-match on typed `BlockContent` constructors directly.

- **`src/NotionCli/RichText.hs`** — Exports `extractTitle :: Vector RichText -> Text`
  and `extractPlainText :: Vector RichText -> Text`. These are useful for converting
  rich text to display strings.

- **`src/NotionCli/Pagination.hs`** — Provides `fetchAll` which auto-paginates
  `listBlockChildren` calls, accumulating all blocks into a single `Vector`.

- **`src/NotionCli/Fzf/AliasSelector.hs`** — Provides `resolveWithFzf` for interactive
  page selection when no page ID is given.

### The `notion-client` library types used

From `Notion.V1.BlockContent` (new in 0.6.0.0):

    data BlockContent
        = ParagraphBlock { richText :: Vector RichText, color :: Color, ... }
        | Heading1Block { richText :: Vector RichText, ... }
        | Heading2Block { richText :: Vector RichText, ... }
        | Heading3Block { richText :: Vector RichText, ... }
        | BulletedListItemBlock { richText :: Vector RichText, ... }
        | NumberedListItemBlock { richText :: Vector RichText, ... }
        | ToDoBlock { richText :: Vector RichText, ... }
        | ToggleBlock { richText :: Vector RichText, ... }
        | QuoteBlock { richText :: Vector RichText, ... }
        | CalloutBlock { richText :: Vector RichText, ... }
        | CodeBlock { richText :: Vector RichText, caption :: Vector RichText, ... }
        | BookmarkBlock { url :: Text, caption :: Vector RichText }
        | EmbedBlock { url :: Text }
        | LinkPreviewBlock { url :: Text }
        | ImageBlock { imageSource :: FileSource, caption :: Vector RichText }
        | VideoBlock { videoSource :: FileSource, caption :: Vector RichText }
        | AudioBlock { audioSource :: FileSource }
        | FileBlock { fileSource :: FileSource, caption :: Vector RichText, ... }
        | PdfBlock { pdfSource :: FileSource, caption :: Vector RichText }
        | TableRowBlock { cells :: Vector (Vector RichText) }
        | ColumnListBlock { children :: Vector BlockContent }
        | ColumnBlock { children :: Vector BlockContent }
        | DividerBlock | BreadcrumbBlock | UnsupportedBlock
        | UnknownBlock Text Value
        | ...  -- other non-link-bearing constructors omitted

    data FileSource
        = ExternalSource ExternalFile
        | NotionSource File
        | FileUploadSource UUID

    newtype ExternalFile = ExternalFile { url :: Text }

    data File = File { url :: Text, expiryTime :: Maybe POSIXTime }

From `Notion.V1.RichText`:

    data RichText = RichText
        { plainText :: Text
        , href :: Maybe Text
        , annotations :: Annotations
        , type_ :: Text
        , content :: RichTextContent
        }

    data MentionContent
        = ...
        | LinkPreviewMention {url :: Text}

From `Notion.V1.Blocks`:

    data BlockObject = BlockObject
        { id :: BlockID
        , type_ :: Text
        , content :: BlockContent   -- was Value, now fully typed
        , hasChildren :: Bool
        , ...
        }

From `Notion.V1.Pages`:

    data PageObject = PageObject
        { id :: PageID
        , properties :: Map Text PropertyValue
        , url :: Text
        , publicUrl :: Maybe Text
        , ...
        }

From `Notion.V1.PropertyValue`:

    data PropertyValue
        = UrlValue Text (Maybe Text)
        | RichTextValue Text (Vector RichText)
        | TitleValue Text (Vector RichText)
        | FilesValue Text (Vector FileValue)
        | ...


## Plan of Work

### Milestone 1: Link extraction module and CLI wiring

This milestone adds a new `page links` subcommand that fetches a page and its blocks,
extracts all URLs, and prints them. At the end, `cabal build` succeeds and
`notion-cli page links --help` shows the expected usage.

The work has three parts: (a) create the link extraction module, (b) wire it into
the existing command types/parser/handler, and (c) verify it builds and runs.

#### Part A: Create `src/NotionCli/Commands/Page/Links.hs`

Create a new module `NotionCli.Commands.Page.Links` that exports two functions:

    extractLinks :: PageObject -> Vector BlockObject -> [PageLink]
    printLinks :: Text -> [PageLink] -> IO ()
    printLinksJson :: [PageLink] -> IO ()

The `PageLink` type is a simple record:

    data PageLink = PageLink
        { url :: Text
        , source :: Text
        , anchorText :: Maybe Text
        }

The `extractLinks` function combines links from two sources:

1. **Page properties** — Iterate over the `properties` map. For `UrlValue` entries,
   extract the URL. For `RichTextValue` and `TitleValue` entries, scan the `RichText`
   vector for non-Nothing `href` fields.

2. **Block content** — For each `BlockObject`, pattern-match on the typed `content`
   field (`BlockContent`):
   - For rich-text-bearing blocks (`ParagraphBlock`, `Heading1Block`, `Heading2Block`,
     `Heading3Block`, `BulletedListItemBlock`, `NumberedListItemBlock`, `ToDoBlock`,
     `ToggleBlock`, `QuoteBlock`, `CalloutBlock`, `CodeBlock`): access the
     `richText :: Vector RichText` field directly and extract non-Nothing `href` values.
     Use `blockContentType content` (from `Notion.V1.BlockContent`) to get the source
     label (e.g., `"paragraph"`, `"heading_1"`).
   - For `BookmarkBlock`, `EmbedBlock`, `LinkPreviewBlock`: access the `url :: Text`
     field directly from the constructor.
   - For `ImageBlock`, `VideoBlock`, `AudioBlock`, `FileBlock`, `PdfBlock`: pattern-match
     the `FileSource` field (`imageSource`, `videoSource`, etc.) to extract the URL from
     either `ExternalSource ExternalFile{url}` or `NotionSource File{url}`.
   - For `TableRowBlock`: iterate over `cells :: Vector (Vector RichText)` and extract
     `href` values from each cell's rich text.
   - For all other constructors (`DividerBlock`, `BreadcrumbBlock`, `UnsupportedBlock`,
     `UnknownBlock`, etc.): skip — no links to extract.

The `printLinks` function prints a human-readable table with the page title as a header,
followed by one line per unique URL with its source type left-aligned. The
`printLinksJson` function outputs a JSON array of all `PageLink` records (including
duplicates, so users can see every occurrence).

#### Part B: Wire into the command structure

In `src/NotionCli/Commands/Page/Types.hs`, add a `PageLinks` constructor to
`PageCommand` and a `PageLinksOpts` record:

    data PageCommand
        = PageGet !PageGetOpts
        | PageCreate !PageCreateOpts
        | PageLinks !PageLinksOpts

    data PageLinksOpts = PageLinksOpts
        { pageId :: !(Maybe Text)
        , jsonOutput :: !Bool
        }

In `src/NotionCli/Commands/Page/Parser.hs`, add a `"links"` subcommand to the
existing `subparser` block, using a parser that accepts an optional positional
`PAGE_ID_OR_ALIAS` argument and a `--json` flag.

In `src/NotionCli/Commands/Page/Handler.hs`, add a `PageLinks` case that follows the
same fetch pattern as `PageGet` — resolve ID, fetch page, fetch blocks — then calls
`extractLinks` and the appropriate print function.

In `src/NotionCli/Commands/Page.hs`, re-export nothing new (the existing exports
of `PageCommand`, `pageCommandParser`, `handlePageCommand` already cover it).

#### Part C: Register and build

Add `NotionCli.Commands.Page.Links` to the `exposed-modules` list in `notion-cli.cabal`.
Run `nix fmt` and then `cabal build`.


## Concrete Steps

All commands run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

### Step 1: Create the Links module

Create `src/NotionCli/Commands/Page/Links.hs` with the `PageLink` type,
`extractLinks`, `printLinks`, and `printLinksJson` functions.

The link extraction uses typed pattern matching on `BlockContent` constructors.

For rich-text-bearing blocks, the pattern is:

    -- Given content :: BlockContent, e.g., ParagraphBlock{richText}:
    -- Access richText :: Vector RichText directly.
    -- For each RichText with href = Just url, emit a PageLink.
    -- Use plainText as the anchor text.

For bookmark/embed/link_preview blocks, the pattern is:

    -- Given BookmarkBlock{url, caption}:
    -- Emit a PageLink with the url directly. Anchor text from caption if available.
    -- EmbedBlock{url} and LinkPreviewBlock{url} follow the same pattern.

For media blocks (image, video, audio, file, pdf), the pattern is:

    -- Given ImageBlock{imageSource}:
    -- Pattern-match imageSource:
    --   ExternalSource ExternalFile{url} -> emit url
    --   NotionSource File{url}           -> emit url
    --   FileUploadSource _               -> skip (no URL)

A helper function `extractRichTextLinks` should factor out the common logic of
scanning a `Vector RichText` for `href` values:

    extractRichTextLinks :: Text -> Vector RichText -> [PageLink]
    extractRichTextLinks source rts =
        [ PageLink{url, source, anchorText = Just (plainText rt)}
        | rt <- Vector.toList rts
        , Just url <- [href rt]
        ]

Similarly, a helper `fileSourceUrl` extracts the URL from a `FileSource`:

    fileSourceUrl :: FileSource -> Maybe Text
    fileSourceUrl (ExternalSource ExternalFile{url}) = Just url
    fileSourceUrl (NotionSource File{url}) = Just url
    fileSourceUrl (FileUploadSource _) = Nothing

### Step 2: Extend Types

Edit `src/NotionCli/Commands/Page/Types.hs`:
- Add `PageLinks !PageLinksOpts` to the `PageCommand` sum type.
- Add the `PageLinksOpts` record with `pageId :: !(Maybe Text)` and `jsonOutput :: !Bool`.
- Add `PageLinksOpts (..)` to the module export list.

### Step 3: Extend Parser

Edit `src/NotionCli/Commands/Page/Parser.hs`:
- Add a `command "links"` entry to the existing `subparser` in `pageCommandParser`.
- Define `pageLinksParser` similar to the existing `pageGetParser`, accepting an optional
  positional argument and a `--json` flag.

### Step 4: Extend Handler

Edit `src/NotionCli/Commands/Page/Handler.hs`:
- Add `import NotionCli.Commands.Page.Links (extractLinks, printLinks, printLinksJson)`.
- Add `import NotionCli.Commands.Page.Types (..., PageLinksOpts (..))` to the existing
  import from Types.
- Add a `PageLinks PageLinksOpts{..}` case to the `handlePageCommand` function. The
  case body follows the same pattern as `PageGet` with `Human` output: resolve ID via
  `resolveWithFzf`, fetch page and blocks, call `extractLinks`, then call `printLinks`
  or `printLinksJson` depending on `jsonOutput`.
- To extract the page title for `printLinks`, use the `extractTitle` function from
  `NotionCli.Commands.Page.Print`. This function is currently not exported — add it to
  the export list of `Print.hs`. Alternatively, define a local helper in the handler
  that pattern-matches `TitleValue` from the properties map.

### Step 5: Register module in cabal file

Edit `notion-cli.cabal`: add `NotionCli.Commands.Page.Links` to `exposed-modules`,
in alphabetical order after `NotionCli.Commands.Page.Handler`.

### Step 6: Format and build

    nix fmt
    cabal build

Expected: no errors, no warnings related to the new module.

### Step 7: Verify help output

    cabal run notion-cli -- page links --help

Expected output includes:

    Usage: notion-cli page links [PAGE_ID_OR_ALIAS] [--json]

      Extract links from a page

    Available options:
      PAGE_ID_OR_ALIAS           The Notion page ID or alias (uses FZF if not provided)
      --json                     Output links as JSON
      -h,--help                  Show this help text

### Step 8: Test against a real page

    notion-cli page links <a-page-alias-with-links>

Expected: a list of URLs extracted from the page, each prefixed by its source type.

    notion-cli page links <a-page-alias-with-links> --json

Expected: a JSON array of `{"url": "...", "source": "...", "text": ...}` objects.


## Validation and Acceptance

### Acceptance 1: Build succeeds

Running `cabal build` produces no errors.

### Acceptance 2: Help output

Running `cabal run notion-cli -- page --help` lists `links` alongside `get` and `create`:

    Available commands:
      get                        Get a page and its content
      create                     Create a new page in a database
      links                      Extract links from a page

### Acceptance 3: Human output against a real page

Running `notion-cli page links <page>` against a page that contains at least one
hyperlink in a paragraph and one bookmark block produces output like:

    Links in "Page Title"

    paragraph    https://example.com/linked-text
    bookmark     https://example.com/bookmarked

Each URL appears at most once in human output. The source column indicates where it
was found.

### Acceptance 4: JSON output

Running `notion-cli page links <page> --json` produces valid JSON:

    [
      {"url": "https://example.com/linked-text", "source": "paragraph", "text": "linked text"},
      {"url": "https://example.com/bookmarked", "source": "bookmark", "text": null}
    ]

### Acceptance 5: FZF fallback

Running `notion-cli page links` without a page ID (and with FZF available) opens the
interactive selector. After selecting a page, links are extracted normally.

### Acceptance 6: Page with no links

Running against a page with no links prints:

    Links in "Page Title"

    No links found.


## Idempotence and Recovery

All edits are additive. No existing behavior is changed. The new `links` subcommand
is entirely new code that reuses existing infrastructure (`resolveWithFzf`, `fetchAll`,
page/block fetching).

The `cabal build` step is idempotent. If the build fails partway (e.g., a type error),
fixing the code and re-running `cabal build` is safe.

There are no destructive operations, no database migrations, and no file system state
beyond source code edits.


## Interfaces and Dependencies

### No new external dependencies

All required functionality comes from existing project modules and the `notion-client`
library which is already a dependency.

### New module

In `src/NotionCli/Commands/Page/Links.hs`, define:

    data PageLink = PageLink
        { url :: Text
        , source :: Text
        , anchorText :: Maybe Text
        }

    extractLinks :: PageObject -> Vector BlockObject -> [PageLink]
    printLinks :: Text -> [PageLink] -> IO ()
    printLinksJson :: [PageLink] -> IO ()

### Modified interfaces

In `src/NotionCli/Commands/Page/Types.hs`:

    data PageCommand
        = PageGet !PageGetOpts
        | PageCreate !PageCreateOpts
        | PageLinks !PageLinksOpts

    data PageLinksOpts = PageLinksOpts
        { pageId :: !(Maybe Text)
        , jsonOutput :: !Bool
        }

### Existing interfaces used

From `Notion.V1.Pages`: `PageObject(..)` — for accessing `properties` and page metadata.

From `Notion.V1.Blocks`: `BlockObject(..)` — for accessing `type_` and `content`.

From `Notion.V1.BlockContent`: `BlockContent(..)`, `FileSource(..)`,
`blockContentType` — for pattern matching on typed block content and getting
the block type label.

From `Notion.V1.Common`: `ExternalFile(..)`, `File(..)` — for extracting URLs from
`FileSource` variants.

From `Notion.V1.PropertyValue`: `PropertyValue(..)` — for pattern matching URL and
rich text property values.

From `Notion.V1.RichText`: `RichText(..)` — for accessing `href` on typed rich text
in properties and block content.

From `NotionCli.Pagination`: `fetchAll` — for paginated block fetching.

From `NotionCli.Fzf.AliasSelector`: `resolveWithFzf` — for interactive page selection.

From `NotionCli.Pretty`: `bold`, `dim` — for formatted output.

From `NotionCli.Commands.Page.Print`: `extractTitle` — for displaying the page title
in human output (must be added to the `Print.hs` export list).


## Revision Log

### Revision 1 — 2026-03-30: Update for typed `BlockContent`

**Trigger:** `notion-client` was updated to 0.6.0.0 which replaces the untyped
`content :: Value` field on `BlockObject` with a fully typed `content :: BlockContent`
sum type.

**Changes across sections:**

- **Context / How blocks and links are represented** — Rewrote to describe typed
  `BlockContent` constructors instead of JSON structure. Added `FileSource`, table row
  cells.
- **Context / Key existing modules** — Updated `Print.hs` description to note it still
  uses `Value`; added `NotionCli.RichText` module. Noted that Links module will use the
  new typed approach.
- **Context / notion-client library types** — Replaced `BlockObject` showing
  `content :: Value` with `content :: BlockContent`. Added full `BlockContent` sum type,
  `FileSource`, `ExternalFile`, `File` types.
- **Plan of Work / Part A** — Replaced JSON `Value` traversal approach with typed
  pattern matching on `BlockContent` constructors. Added `extractRichTextLinks` and
  `fileSourceUrl` helper patterns.
- **Concrete Steps / Step 1** — Replaced Aeson JSON parsing examples with typed
  pattern matching examples and helper function signatures.
- **Concrete Steps / Step 4** — Added note about exporting `extractTitle` from
  `Print.hs` or defining a local helper.
- **Decision Log** — Added decision about using typed `BlockContent` pattern matching.
- **Interfaces and Dependencies** — Added `Notion.V1.BlockContent` and
  `Notion.V1.Common` imports.
