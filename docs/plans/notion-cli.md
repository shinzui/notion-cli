# Build Haskell CLI for Notion Workspace Interaction

Intention: intention_01khwkz03me9vt8pwjqh95s9rx

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this work, a user can interact with their Notion workspace from the command line. They can download a page and see its content rendered in the terminal, create a new page inside a Notion database with a title and properties, and list the comments on any page. The CLI authenticates via a `NOTION_TOKEN` environment variable and communicates with the Notion API through the `notion-client` Haskell library located at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`.

To see it working after completion, a user runs:

    notion-cli page get <page-id>

and sees the page title, properties, and block content rendered as readable text in the terminal. They run:

    notion-cli page create --database <database-id> --title "My New Page"

and a new page appears in their Notion database. They run:

    notion-cli comment list <page-id>

and see all comments on that page with author names, timestamps, and text.


## Progress

- [x] Milestone 1: Create cabal file with all dependencies (2026-03-28)
- [x] Milestone 1: Create `cabal.project` referencing local `notion-client` (2026-03-28)
- [x] Milestone 1: Create `NotionCli.Prelude` module (2026-03-28)
- [x] Milestone 1: Create `NotionCli.Config` module for token loading (2026-03-28)
- [x] Milestone 1: Create `NotionCli.Cli` module with Command type and top-level parser (2026-03-28)
- [x] Milestone 1: Create `app/Main.hs` entry point (2026-03-28)
- [x] Milestone 1: Verify `cabal build` succeeds and `notion-cli --help` prints usage (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Pretty` module with terminal formatting utilities (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Pagination` helper for exhaustive fetching (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Commands.Page.Types` with `PageCommand` and `PageGetOpts` (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Commands.Page.Parser` with optparse-applicative parsers (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Commands.Page.Print` with block rendering logic (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Commands.Page.Handler` implementing page retrieval (2026-03-28)
- [x] Milestone 2: Create `NotionCli.Commands.Page` re-export module (2026-03-28)
- [x] Milestone 2: Wire page command into `NotionCli.Cli` (2026-03-28)
- [x] Milestone 2: Verify `notion-cli page get <id>` retrieves and renders a page (2026-03-29)
- [x] Milestone 3: Add `PageCreateOpts` to `NotionCli.Commands.Page.Types` (2026-03-28)
- [x] Milestone 3: Add `create` subcommand parser to `NotionCli.Commands.Page.Parser` (2026-03-28)
- [x] Milestone 3: Implement `handlePageCreate` in `NotionCli.Commands.Page.Handler` (2026-03-28)
- [x] Milestone 3: Verify `notion-cli page create --database <id> --title "Test"` creates a page (2026-03-29)
- [x] Milestone 4: Create `NotionCli.Commands.Comment.Types` with `CommentCommand` and `CommentListOpts` (2026-03-28)
- [x] Milestone 4: Create `NotionCli.Commands.Comment.Parser` with optparse-applicative parsers (2026-03-28)
- [x] Milestone 4: Create `NotionCli.Commands.Comment.Print` with comment rendering (2026-03-28)
- [x] Milestone 4: Create `NotionCli.Commands.Comment.Handler` implementing comment listing (2026-03-28)
- [x] Milestone 4: Create `NotionCli.Commands.Comment` re-export module (2026-03-28)
- [x] Milestone 4: Wire comment command into `NotionCli.Cli` (2026-03-28)
- [x] Milestone 4: Verify `notion-cli comment list <id>` lists comments (2026-03-29)


## Surprises & Discoveries

- `OverloadedRecordDot` is not included in GHC2024. Used `NamedFieldPuns` pattern matching instead of `config.field` syntax for record access in `Config.hs`. (2026-03-28)
- `PropertyItem.value` from `notion-client` is always `Nothing` because the generic JSON parser maps `value` to JSON key `"value"`, but the Notion API stores property data under type-specific keys (e.g., `"title"`, `"select"`). Title extraction falls back to the property key name. (2026-03-28)
- `UUID` constructor is not exported from `Notion.V1.Common`. Used `fromString` via the `IsString` instance to convert `Text` to `UUID`. (2026-03-28)
- `PageObject` and `BlockObject` lack `ToJSON` instances. Built JSON output manually from individual fields instead of using `Aeson.toJSON`. (2026-03-28)
- `PropertyValueType` lacks `Eq` instance. Used pattern matching instead of `==` for type comparisons. (2026-03-28)


## Decision Log

- Decision: Use plain IO for effect handling rather than effectful or MTL.
  Rationale: The `notion-client` library exposes all methods as `IO` actions via its `Methods` record. There is no database, no event sourcing, and no complex effect stack needed. Adding an effect system would be unnecessary complexity for a CLI that calls API methods and prints results. This keeps the project minimal and the barrier to contribution low.
  Date: 2026-03-28

- Decision: Use `DatabaseParent` (not `DataSourceParent`) for creating pages.
  Rationale: The user's mental model is "adding a page to a database." The `notion-client` library supports both parent types. `DatabaseParent` maps directly to the `--database` flag. Data source support can be added later if needed.
  Date: 2026-03-28

- Decision: Follow the rei per-command module structure (Types/Parser/Handler/Print) rather than combining into single files.
  Rationale: This matches the haskell-jitsurei patterns and the established convention in the user's other projects. Even though the CLI is small now, the separation keeps each module focused and makes it easy to add commands later.
  Date: 2026-03-28

- Decision: Block content rendering will handle a fixed set of common block types and fall back gracefully for unknown types.
  Rationale: The Notion API has many block types. Handling all of them upfront is unnecessary. We handle the most common ones (paragraph, headings, lists, code, quote, callout, divider, to-do, image) and print a placeholder like `[unsupported block type: <type>]` for others. This is additive — new block types can be supported incrementally.
  Date: 2026-03-28

- Decision: Render block content by extracting `rich_text` from the block's JSON `content` field using Aeson.
  Rationale: The `notion-client` library represents block content as `Value` (raw JSON) because the Notion API uses type-specific schemas per block type. Parsing the `rich_text` array from the JSON and concatenating `plain_text` fields is the simplest approach that works across all text-bearing block types.
  Date: 2026-03-28


## Outcomes & Retrospective

All four milestones are implemented and build cleanly with zero warnings from notion-cli source.

The CLI supports three commands: `page get`, `page create`, and `comment list`, each with `--json` output. The per-command module structure (Types/Parser/Print/Handler) is in place and easy to extend.

Key limitations discovered during implementation:
- `PropertyItem.value` from `notion-client` is always `Nothing` due to a mismatch between the generic parser's field mapping and the Notion API's type-specific JSON keys. Title extraction falls back to the property key name. This should be fixed upstream in notion-client.
- `UUID` constructor, `ToJSON` instances for `PageObject`/`BlockObject`, and `Eq` for `PropertyValueType` are not exported/available from notion-client. The CLI works around these with `fromString`, manual JSON construction, and pattern matching respectively.

End-to-end verification against the live Notion API is pending (requires `NOTION_TOKEN`).


## Context and Orientation

This section describes the current state of the repository and all the pieces involved.

The `notion-cli` project lives at `/Users/shinzui/Keikaku/bokuno/notion-cli`. It is a freshly scaffolded Haskell project with a Nix flake (`flake.nix`) configured for GHC 9.12, code formatting via fourmolu and cabal-fmt, and pre-commit hooks via treefmt. There is no Haskell source code yet — no cabal file, no `src/` directory, no `app/` directory. The flake references `haskellPackages.notion-cli` but the corresponding cabal file does not exist.

The `notion-client` library lives at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`. It is a type-safe Haskell client for the Notion API (version 2025-09-03) built on Servant. Its main entry point is `Notion.V1`, which exports two functions and a record:

- `getClientEnv :: Text -> IO ClientEnv` takes a base URL (e.g., `"https://api.notion.com/v1"`) and returns a Servant client environment configured with TLS.
- `makeMethods :: ClientEnv -> Text -> Methods` takes the client environment and an API token and returns a `Methods` record.
- `Methods` is a record containing all Notion API operations as `IO` actions: `retrievePage`, `createPage`, `listBlockChildren`, `listComments`, `createComment`, `queryDatabase`, `search`, and many more.

For this CLI, the relevant `Methods` fields are:

    retrievePage   :: PageID -> IO PageObject
    createPage     :: CreatePage -> IO PageObject
    listBlockChildren :: ParentID -> Maybe Natural -> Maybe Text -> IO (ListOf BlockObject)
    listComments   :: Maybe BlockID -> Maybe Text -> Maybe Natural -> IO (ListOf CommentObject)

Where `PageID`, `BlockID`, and `ParentID` are all type aliases for `UUID`, which is a newtype over `Text` with an `IsString` instance (so string literals work). `ListOf a` is a pagination wrapper with fields `results :: Vector a`, `nextCursor :: Maybe Text`, and `hasMore :: Bool`.

Key types from `notion-client`:

- `PageObject` has fields: `id`, `createdTime`, `lastEditedTime`, `parent`, `properties` (a `Map Text PropertyItem`), `url`, `archived`, `inTrash`.
- `BlockObject` has fields: `id`, `type_` (a `Text` like `"paragraph"` or `"heading_1"`), `content` (a raw JSON `Value` containing type-specific data), `hasChildren`.
- `CommentObject` has fields: `id`, `parent`, `discussionId`, `createdTime`, `createdBy`, `richText` (a `Vector RichText`).
- `RichText` has fields: `plainText`, `href`, `annotations`, `type_`, `content`.
- `CreatePage` has fields: `parent` (a `Parent` sum type), `properties` (a `Map Text PropertyValue`), `children`, `icon`, `cover`. There is a smart constructor `mkCreatePage :: Parent -> PageProperties -> CreatePage`.
- `Parent` is a sum type with constructors `DatabaseParent { databaseId :: UUID }`, `PageParent { pageId :: UUID }`, `DataSourceParent { dataSourceId :: UUID }`, `BlockParent { blockId :: UUID }`, `WorkspaceParent { workspace :: Bool }`.
- `PropertyValue` has fields: `type_ :: PropertyValueType` and `value :: Maybe Value`.
- `PropertyValueType` is an enum: `Title`, `RichText`, `Number`, `Select`, `Checkbox`, `Url`, `Email`, `Date`, etc.

The `haskell-jitsurei` repository at `/Users/shinzui/Keikaku/bokuno/haskell-jitsurei` documents the Haskell conventions this project must follow:

- Use GHC2024 as the default language.
- Default extensions: `DeriveAnyClass`, `DuplicateRecordFields`, `OverloadedLabels`, `OverloadedStrings`.
- GHC warning flags: `-Wall -Wcompat -Widentities -Wincomplete-uni-patterns -Wincomplete-record-updates -Wredundant-constraints -fhide-source-paths -Wmissing-export-lists -Wpartial-fields -Wmissing-deriving-strategies`.
- Record fields: strict (`!`), no prefixes, use `generic-lens` with `#label` syntax for access, lens operators (`^.`, `.~`, `%~`) instead of record syntax.
- Deriving: explicit strategies (`deriving stock`, `deriving newtype`, `deriving anyclass`).
- Custom prelude: re-export `Generic`, `MonadIO`, `liftIO`, `Text`, Aeson types, lens, and common utilities.
- CLI structure: optparse-applicative with subcommands, command groups, helper on every parser.

The `rei` CLI at `/Users/shinzui/Keikaku/bokuno/rei-project/rei` demonstrates the architecture pattern at scale. Its entry point `app/Main.hs` calls `runCli` from `Rei.Cli`. The `Rei.Cli` module defines a `Command` sum type, a `commandsParser` using optparse-applicative `subparser` combinators, and a `handleCommand` function that pattern-matches on the `Command` and delegates to per-command handlers. Each command entity has a directory under `Commands/` with `Types.hs`, `Parser.hs`, `Handler.hs`, and optionally `Print.hs`. Rei uses the `effectful` library for its effect stack, but that is specific to Rei's database-backed architecture and is not needed here.


## Plan of Work

The work is divided into four milestones. Each milestone produces a working, buildable binary with incrementally more functionality.


### Milestone 1: Project Foundation and CLI Skeleton

This milestone creates all the project infrastructure: the cabal file, the cabal project file referencing the local `notion-client` dependency, the custom prelude, configuration loading, the CLI parser skeleton, and the main entry point. At the end, running `cabal build` produces a `notion-cli` binary and `notion-cli --help` prints a usage summary with the `page` and `comment` command groups listed.

Create the file `notion-cli.cabal` in the project root. The cabal file defines a library (source in `src/`) and an executable (`app/Main.hs`). The library depends on `notion-client`, `optparse-applicative`, `aeson`, `aeson-pretty`, `text`, `bytestring`, `vector`, `containers`, `generic-lens`, and `lens`. The executable depends only on `base` and the `notion-cli` library.

The `common` stanza sets `default-language: GHC2024`, the default extensions listed in the Context section, and the GHC warning flags listed in the Context section.

Create the file `cabal.project` in the project root. It lists two package paths: the current directory (`.`) and the absolute path to the `notion-client` library (`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`). This tells cabal to build both packages together so that `notion-client` is available as a local dependency.

Create `src/NotionCli/Prelude.hs`. This module re-exports common types used across the CLI:

    module NotionCli.Prelude (module X) where

    import GHC.Generics as X (Generic)
    import Control.Monad as X (void, when, unless, forM_)
    import Control.Monad.IO.Class as X (MonadIO, liftIO)
    import Data.Maybe as X (fromMaybe, isJust, isNothing)
    import Data.Text as X (Text)
    import Data.Text qualified as X (pack, unpack)
    import Data.Aeson as X (FromJSON, ToJSON, Value)

Create `src/NotionCli/Config.hs`. This module defines `AppConfig` (a record with fields `notionToken :: !Text` and `notionBaseUrl :: !Text`) and a function `loadConfig :: IO AppConfig` that reads the `NOTION_TOKEN` environment variable (failing with a clear error message if unset) and defaults the base URL to `"https://api.notion.com/v1"`. It also provides `withNotionClient :: AppConfig -> (Methods -> IO a) -> IO a` which calls `getClientEnv` and `makeMethods` from `Notion.V1` and passes the resulting `Methods` to the callback.

Create `src/NotionCli/Cli.hs`. This module defines the `Command` sum type (initially with constructors `Page !PageCommand` and `Comment !CommentCommand`), the `commandsParser :: Parser Command` using optparse-applicative `subparser`, and the `runCli :: IO ()` function. `runCli` loads the config, parses command-line arguments via `execParser`, then pattern-matches on the `Command` to dispatch to the appropriate handler. For now, the handlers will be stubs that print "not implemented yet".

Create `app/Main.hs` with just:

    module Main (main) where

    import NotionCli.Cli (runCli)

    main :: IO ()
    main = runCli

Acceptance: running `cabal build` in the project root succeeds, and running `cabal run notion-cli -- --help` prints help text showing `page` and `comment` as available commands.

    $ cd /Users/shinzui/Keikaku/bokuno/notion-cli
    $ cabal build
    Building library for notion-cli-0.1.0.0..
    Building executable 'notion-cli' for notion-cli-0.1.0.0..

    $ cabal run notion-cli -- --help
    notion-cli - CLI for interacting with a Notion workspace

    Usage: notion-cli COMMAND

    Available commands:
      page                     Manage Notion pages
      comment                  Manage Notion comments


### Milestone 2: Page Get Command

This milestone implements the `page get` command. At the end, running `notion-cli page get <page-id>` retrieves a page and all its blocks from the Notion API and renders them as readable text in the terminal. A `--json` flag outputs raw JSON instead.

Create `src/NotionCli/Pretty.hs`. This module provides terminal formatting functions. Define `bold :: Text -> Text` and `dim :: Text -> Text` using ANSI escape codes (the `ansi-terminal` package is not strictly needed; inline escape sequences suffice for this small CLI). Define `sectionHeader :: Text -> IO ()` which prints a bold, underlined header. Define `putDim :: Text -> IO ()` which prints dimmed text. These are intentionally minimal — more can be added as needed.

Create `src/NotionCli/Pagination.hs`. This module provides a generic pagination helper:

    fetchAll :: (Maybe Text -> IO (ListOf a)) -> IO (Vector a)

This function calls the fetcher with `Nothing` as the initial cursor, collects the `results`, and if `hasMore` is `True`, calls again with `nextCursor`. It concatenates all result vectors and returns them. This is used for both block listing and comment listing.

Create `src/NotionCli/Commands/Page/Types.hs`. Define:

    data PageCommand
      = PageGet !PageGetOpts
      deriving stock (Show)

    data PageGetOpts = PageGetOpts
      { pageId :: !Text
      , jsonOutput :: !Bool
      }
      deriving stock (Show, Generic)

    data OutputFormat = Human | Json
      deriving stock (Show)

Create `src/NotionCli/Commands/Page/Parser.hs`. Define `pageCommandParser :: Parser PageCommand` using a `subparser` with a `get` command. The `get` parser takes a positional argument for the page ID and an optional `--json` flag.

Create `src/NotionCli/Commands/Page/Print.hs`. This module renders page content to the terminal. Define `printPage :: PageObject -> Vector BlockObject -> IO ()` which prints the page title (extracted from the `title` property in `properties`), the page URL, and then each block. Define `renderBlock :: BlockObject -> Text` which pattern-matches on `type_` to handle common block types:

- `"paragraph"` — extract `rich_text` from `content`, concatenate `plain_text` fields, print as-is.
- `"heading_1"` — same extraction, wrap in bold formatting, add a blank line before.
- `"heading_2"` — same, slightly less prominent.
- `"heading_3"` — same.
- `"bulleted_list_item"` — prefix with `"  * "`.
- `"numbered_list_item"` — prefix with `"  1. "` (sequential numbering is not tracked; just use a generic marker).
- `"to_do"` — prefix with `"  [ ] "` or `"  [x] "` depending on `checked` field in content.
- `"code"` — extract text from `rich_text`, indent by 4 spaces, and show the `language` field.
- `"quote"` — prefix each line with `"  > "`.
- `"callout"` — extract icon emoji if present, prefix the text with it.
- `"divider"` — print `"────────────────────────"`.
- `"image"` — print `"[Image: <url>]"` extracting from `file.url` or `external.url`.
- Any other type — print `"[<type_> block]"`.

The rich text extraction logic is a helper `extractPlainText :: Value -> Text` that parses the JSON to find the `rich_text` array and concatenates the `plain_text` fields. If the key is not found or the structure is unexpected, it returns an empty string.

Also define `printPageJson :: PageObject -> Vector BlockObject -> IO ()` which encodes the page and blocks as pretty-printed JSON using `aeson-pretty`.

Create `src/NotionCli/Commands/Page/Handler.hs`. Define `handlePageCommand :: Methods -> PageCommand -> IO ()` which pattern-matches on the command. For `PageGet`, it calls `retrievePage` to get the `PageObject`, then calls `fetchAll` with a partially applied `listBlockChildren` to get all blocks, then calls the appropriate print function based on the `--json` flag.

Create `src/NotionCli/Commands/Page.hs` as a re-export module that exports `PageCommand`, `pageCommandParser`, and `handlePageCommand`.

Wire the page command into `NotionCli.Cli`: update `commandsParser` to use the real `pageCommandParser`, and update the `Page` case in `handleCommand` to call `handlePageCommand` with the `Methods` record.

Acceptance: set `NOTION_TOKEN` and run:

    $ export NOTION_TOKEN="ntn_..."
    $ cabal run notion-cli -- page get <a-real-page-id>

The output shows the page title, URL, and rendered block content. Running with `--json` outputs structured JSON.


### Milestone 3: Page Create Command

This milestone adds the `page create` subcommand. At the end, running `notion-cli page create --database <db-id> --title "My Page"` creates a new page in the specified Notion database with the given title and prints the created page's URL.

Add `PageCreate !PageCreateOpts` to the `PageCommand` type in `Types.hs`. Define:

    data PageCreateOpts = PageCreateOpts
      { databaseId :: !Text
      , title :: !Text
      }
      deriving stock (Show, Generic)

Add the `create` subcommand to `pageCommandParser` in `Parser.hs`. The parser takes `--database` (required, the database UUID) and `--title` (required, the page title text).

Add `handlePageCreate` to `Handler.hs`. This function:

1. Constructs a `CreatePage` value using `mkCreatePage` from `Notion.V1.Pages`. The parent is `DatabaseParent { databaseId = UUID titleText }`. The properties map contains a single entry: the key `"title"` mapped to a `PropertyValue` with `type_ = Title` and `value` set to a JSON array containing a single rich text object with the title text.
2. Calls `createPage methods createPageRequest`.
3. Prints the created page's URL and ID.

The title property value is constructed as:

    import Notion.V1.Pages (PropertyValue(..), PropertyValueType(..))
    import Data.Aeson qualified as Aeson
    import Data.Vector qualified as Vector
    import Data.Map.Strict qualified as Map

    let titleRichText = Aeson.Array $ Vector.singleton $
          Aeson.object [("text", Aeson.object [("content", Aeson.String titleText)])]
        props = Map.fromList
          [("title", PropertyValue { type_ = Title, value = Just titleRichText })]

Acceptance: run:

    $ cabal run notion-cli -- page create --database <db-id> --title "Test from CLI"
    Created page: https://www.notion.so/...
    Page ID: <uuid>

Verify the page appears in the Notion database.


### Milestone 4: Comment List Command

This milestone implements the `comment list` command. At the end, running `notion-cli comment list <page-id>` lists all comments on a page with author, timestamp, and text.

Create `src/NotionCli/Commands/Comment/Types.hs`. Define:

    data CommentCommand
      = CommentList !CommentListOpts
      deriving stock (Show)

    data CommentListOpts = CommentListOpts
      { pageId :: !Text
      , jsonOutput :: !Bool
      }
      deriving stock (Show, Generic)

Create `src/NotionCli/Commands/Comment/Parser.hs`. Define `commentCommandParser :: Parser CommentCommand` with a `list` subcommand. The parser takes a positional page ID argument and an optional `--json` flag.

Create `src/NotionCli/Commands/Comment/Print.hs`. Define `printComments :: Vector CommentObject -> IO ()` which iterates over comments and prints each one. For each comment, print the `createdBy` user reference ID, the `createdTime` formatted as a human-readable timestamp, and the concatenated `plainText` from the `richText` vector. Also define `printCommentsJson` for JSON output.

Create `src/NotionCli/Commands/Comment/Handler.hs`. Define `handleCommentCommand :: Methods -> CommentCommand -> IO ()`. For `CommentList`, use `fetchAll` with a partially applied `listComments` to paginate through all comments on the page, then call the appropriate print function.

The `listComments` method signature is `Maybe BlockID -> Maybe Text -> Maybe Natural -> IO (ListOf CommentObject)`. In the Notion API, pages are blocks, so the page ID is passed as the `BlockID` parameter. The pagination wrapper for `fetchAll` will be:

    fetchAll (\cursor -> listComments methods (Just pageUuid) cursor (Just 100))

Create `src/NotionCli/Commands/Comment.hs` as a re-export module.

Wire the comment command into `NotionCli.Cli`: update the `Comment` case in `handleCommand` to call `handleCommentCommand`.

Acceptance: run:

    $ cabal run notion-cli -- comment list <page-id-with-comments>

The output shows each comment with author, time, and text. Running with `--json` outputs structured JSON. If there are no comments, it prints "No comments found."


## Concrete Steps

All commands are run from the working directory `/Users/shinzui/Keikaku/bokuno/notion-cli` unless otherwise stated.

For Milestone 1, create the files listed in the Plan of Work section. Then run:

    cabal build

Expected output includes lines like:

    Resolving dependencies...
    Build profile: ...
    Building library for notion-cli-0.1.0.0..
    Building executable 'notion-cli' for notion-cli-0.1.0.0..

Then run:

    cabal run notion-cli -- --help

Expected output:

    notion-cli - CLI for interacting with a Notion workspace

    Usage: notion-cli COMMAND

    Available commands:
      page                     Manage Notion pages
      comment                  Manage Notion comments

For Milestone 2, create the page command modules and run:

    export NOTION_TOKEN="ntn_..."
    cabal run notion-cli -- page get <page-id>

Expected output (approximate, depends on page content):

    My Page Title
    https://www.notion.so/...

    This is a paragraph of text.

    # Heading One

    * A bullet item
    * Another bullet item

For Milestone 3, add the create subcommand and run:

    cabal run notion-cli -- page create --database <database-id> --title "Test Page"

Expected output:

    Created page: https://www.notion.so/...
    Page ID: abc123-...

For Milestone 4, add the comment command and run:

    cabal run notion-cli -- comment list <page-id>

Expected output:

    User abc123 (2026-03-15 10:30):
      This is a comment on the page.

    User def456 (2026-03-16 14:00):
      Another comment here.


## Validation and Acceptance

The primary validation is end-to-end: run each command against the live Notion API with a real token and real page/database IDs.

Before running any commands, ensure the `NOTION_TOKEN` environment variable is set to a valid Notion integration token. The integration must have access to the pages and databases used for testing. Create a test page in Notion with some content (headings, paragraphs, lists, a code block) and note its page ID. Create a test database and note its ID. Add a comment to the test page.

Run `cabal build` and verify it succeeds with no errors or warnings (warnings from dependencies are acceptable; warnings from `notion-cli` source are not).

Run `notion-cli page get <test-page-id>` and verify:
- The page title appears at the top.
- The page URL is printed.
- Block content is rendered in readable text.
- Different block types (heading, paragraph, list) are visually distinct.

Run `notion-cli page get <test-page-id> --json` and verify the output is valid JSON containing the page object and blocks array.

Run `notion-cli page create --database <test-db-id> --title "Acceptance Test"` and verify:
- The command prints a URL and page ID.
- The page appears in the Notion database when viewed in the browser.

Run `notion-cli comment list <test-page-id>` and verify:
- Comments are listed with author IDs and timestamps.
- The comment text matches what appears in Notion.

Run `notion-cli comment list <test-page-id> --json` and verify valid JSON output.

Run `notion-cli page get nonexistent-id` and verify the error message is clear (the Notion API returns an error; it should be printed, not a Haskell exception trace).

Run `notion-cli --help`, `notion-cli page --help`, `notion-cli page get --help`, and `notion-cli comment --help` to verify help text is clear and complete.


## Idempotence and Recovery

All read commands (`page get`, `comment list`) are inherently idempotent — they perform GET requests against the Notion API and produce output without side effects.

The `page create` command is not idempotent — each invocation creates a new page. If a create fails partway (network error after the API accepted the request), a duplicate page may exist in Notion. This is acceptable for a CLI tool; the user can delete duplicates manually.

Building (`cabal build`) is idempotent. If a build fails, fix the error and re-run `cabal build`.

If the `NOTION_TOKEN` is invalid or expired, all commands will fail with an HTTP 401 error from the Notion API. The fix is to generate a new token and update the environment variable.


## Interfaces and Dependencies

The `notion-client` library (version 0.1.0.0) at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client` provides all Notion API access. It is referenced as a local package in `cabal.project`. The entry point is `Notion.V1`, which exports `getClientEnv`, `makeMethods`, and `Methods`. Specific types are imported from submodules (`Notion.V1.Pages`, `Notion.V1.Blocks`, `Notion.V1.Comments`, `Notion.V1.Common`, `Notion.V1.RichText`, `Notion.V1.ListOf`).

The `optparse-applicative` library (version 0.19 or later) provides command-line argument parsing. It is used in `NotionCli.Cli` and all `Parser.hs` modules.

The `aeson` library (version 2.2.x) provides JSON encoding and decoding. It is used for parsing block content (which is stored as raw `Value` in `BlockObject.content`) and for JSON output formatting.

The `aeson-pretty` library (version 0.8.x) provides pretty-printed JSON output.

The `generic-lens` library (version 2.2.x) and `lens` library (version 5.3.x) provide the `#label` optic syntax for record access, per haskell-jitsurei conventions.

The `text` library (version 2.1.x) provides the `Text` type used throughout.

The `vector` library (version 0.13.x) provides `Vector`, used in `notion-client` result types.

The `containers` library (version 0.6.x or later) provides `Map`, used for page properties.

The `time` library (version 1.12.x or later) provides `POSIXTime` formatting for comment timestamps.

At the end of each milestone, the following modules and signatures exist:

After Milestone 1:

    In src/NotionCli/Prelude.hs:
        (re-exports only, no new definitions)

    In src/NotionCli/Config.hs:
        data AppConfig = AppConfig { notionToken :: !Text, notionBaseUrl :: !Text }
        loadConfig :: IO AppConfig
        withNotionClient :: AppConfig -> (Methods -> IO a) -> IO a

    In src/NotionCli/Cli.hs:
        data Command = Page !PageCommand | Comment !CommentCommand
        runCli :: IO ()

After Milestone 2, additionally:

    In src/NotionCli/Pagination.hs:
        fetchAll :: (Maybe Text -> IO (ListOf a)) -> IO (Vector a)

    In src/NotionCli/Pretty.hs:
        bold :: Text -> Text
        dim :: Text -> Text
        sectionHeader :: Text -> IO ()

    In src/NotionCli/Commands/Page/Types.hs:
        data PageCommand = PageGet !PageGetOpts
        data PageGetOpts = PageGetOpts { pageId :: !Text, jsonOutput :: !Bool }

    In src/NotionCli/Commands/Page/Parser.hs:
        pageCommandParser :: Parser PageCommand

    In src/NotionCli/Commands/Page/Print.hs:
        printPage :: PageObject -> Vector BlockObject -> IO ()
        printPageJson :: PageObject -> Vector BlockObject -> IO ()

    In src/NotionCli/Commands/Page/Handler.hs:
        handlePageCommand :: Methods -> PageCommand -> IO ()

After Milestone 3, additionally:

    In src/NotionCli/Commands/Page/Types.hs (updated):
        data PageCommand = PageGet !PageGetOpts | PageCreate !PageCreateOpts
        data PageCreateOpts = PageCreateOpts { databaseId :: !Text, title :: !Text }

After Milestone 4, additionally:

    In src/NotionCli/Commands/Comment/Types.hs:
        data CommentCommand = CommentList !CommentListOpts
        data CommentListOpts = CommentListOpts { pageId :: !Text, jsonOutput :: !Bool }

    In src/NotionCli/Commands/Comment/Parser.hs:
        commentCommandParser :: Parser CommentCommand

    In src/NotionCli/Commands/Comment/Print.hs:
        printComments :: Vector CommentObject -> IO ()
        printCommentsJson :: Vector CommentObject -> IO ()

    In src/NotionCli/Commands/Comment/Handler.hs:
        handleCommentCommand :: Methods -> CommentCommand -> IO ()
