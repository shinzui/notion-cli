# Add page markdown retrieval

Intention: intention_01kmx6n3b5e74bx5fsdwyd9gax

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Notion now supports retrieving page content as markdown via `GET /v1/pages/{page_id}/markdown`. After this change, a user can run `notion-cli page get <page-id> --markdown` and receive the full page content rendered as Notion-flavored enhanced markdown, printed to stdout. This is simpler and more useful than the current block-by-block retrieval and hand-rolled text rendering, and produces output that can be piped into other tools, saved to `.md` files, or used in documentation workflows.

The work spans two repositories: the `notion-client` Haskell library (which provides type-safe Notion API bindings) and the `notion-cli` application that depends on it. The `notion-client` library does not currently support this endpoint, so we must add it there first, then wire it into the CLI.


## Progress

- [x] Milestone 1: Add `PageMarkdown` type and Servant endpoint to `notion-client` (2026-03-29)
- [x] Milestone 2: Wire `retrievePageMarkdown` into `Notion.V1.Methods` and bump API version (2026-03-29)
- [x] Milestone 3: Test notion-client changes, publish new version via Hackage as 0.2.0.0 (2026-03-29)
- [x] Milestone 4: Add `--markdown` flag to `notion-cli page get`, update notion-client dependency to >=0.2.0.0 (2026-03-29)
- [x] Milestone 5: End-to-end validation with a real Notion page (2026-03-29)


## Surprises & Discoveries

- The API version bump from `2025-09-03` to `2026-03-11` renamed the `archived` response field to `is_archived` across PageObject, BlockObject, and DataSourceObject. Additionally, some endpoints (blocks, data sources) stopped including the field entirely. Fixed by making all `archived` field parsing optional with fallback to both `is_archived` and `archived` field names, defaulting to `False` when absent. The `DataSourceObject.archived` field type was changed from `Bool` to `Maybe Bool` since the API no longer guarantees its presence.


## Decision Log

- Decision: Focus on the retrieval endpoint (`GET /v1/pages/{page_id}/markdown`) only, deferring the update endpoint (`PATCH /v1/pages/{page_id}/markdown`) to a future plan.
  Rationale: The user's request is specifically about retrieving pages as markdown. The update endpoint has a complex request body (four operation types) and is orthogonal to the retrieval story. Adding it later is straightforward since the types and API pattern will already exist.
  Date: 2026-03-29

- Decision: Bump the Notion API version header from `2025-09-03` to `2026-03-11`.
  Rationale: The markdown endpoints require `Notion-Version: 2026-03-11`. The Notion API is designed such that newer version headers are backward-compatible with existing endpoints. The version header is set once in `Notion.V1.makeMethods` and applies to all requests.
  Date: 2026-03-29

- Decision: The `--markdown` flag is mutually exclusive with `--json`. When `--markdown` is passed, the CLI calls the markdown endpoint directly (a single API call) rather than fetching blocks and converting them client-side.
  Rationale: The server-side markdown endpoint is authoritative and handles all block types, including those the CLI's `renderBlock` function does not support (shown as `[<type> block]` placeholders today). It is also a single HTTP request instead of potentially many paginated block-children requests.
  Date: 2026-03-29


## Outcomes & Retrospective

All milestones completed successfully on 2026-03-29. The feature works end-to-end: `notion-cli page get <id> --markdown` retrieves page content as Notion-flavored enhanced markdown in a single API call.

Key outcomes:
- notion-client 0.2.0.0 published to Hackage with `retrievePageMarkdown` and `PageMarkdown` type.
- API version bumped to `2026-03-11`, which required handling the `archived` → `is_archived` rename across all object types.
- notion-cli updated with `--markdown` flag alongside existing `--json` and default human-readable output.

Lesson learned: API version bumps in the Notion API can rename fields (e.g., `archived` → `is_archived`) and remove them from some responses entirely. Defensive parsing with fallback to both field names and optional handling is important when bumping versions.


## Context and Orientation

This section describes the two repositories, their key files, and how they relate.

The `notion-client` library lives at `libraries/haskell/notion-client` relative to the user's workspace root (absolute path: `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`). It provides type-safe Haskell bindings to the Notion REST API using the Servant library. Servant is a Haskell framework where API endpoints are described as types, and the library generates HTTP client functions from those types automatically. The key files are:

- `src/Notion/V1.hs` — The main entry point. It defines a `Methods` record containing one field per API operation (e.g., `retrievePage :: PageID -> IO PageObject`). A function `makeMethods` creates this record by combining all sub-API modules and injecting authentication and version headers. It also defines the top-level `API` type that composes all sub-API types with `:<|>` (Servant's type-level combinator for alternative endpoints).

- `src/Notion/V1/Pages.hs` — Defines `PageObject`, `CreatePage`, `UpdatePage`, and the Servant `API` type for pages. The current API type covers three endpoints: `GET /v1/pages/{page_id}`, `POST /v1/pages`, and `PATCH /v1/pages/{page_id}`.

- `src/Notion/V1/Common.hs` — Shared types like `UUID` (a newtype over `Text` that derives `ToHttpApiData` for URL path rendering), `Parent`, `ObjectType`, etc.

- `src/Notion/Prelude.hs` — Custom prelude with JSON helpers (`aesonOptions` for camelCase-to-snake_case field mapping), Servant re-exports (`Get`, `Capture`, `QueryParam`, `JSON`, etc.), and time utilities.

- `notion-client.cabal` — Lists exposed modules. Any new module must be added here.

The `notion-cli` application lives at `/Users/shinzui/Keikaku/bokuno/notion-cli`. It depends on `notion-client >= 0.1.0.1`. The key files for this plan are:

- `src/NotionCli/Commands/Page/Types.hs` — Defines `PageCommand` (a sum type: `PageGet` or `PageCreate`), `PageGetOpts` (fields: `pageId :: Text`, `jsonOutput :: Bool`), and an unused `OutputFormat` type.

- `src/NotionCli/Commands/Page/Parser.hs` — optparse-applicative parsers. `pageGetParser` produces `PageGetOpts` from a positional `PAGE_ID_OR_ALIAS` argument and a `--json` switch.

- `src/NotionCli/Commands/Page/Handler.hs` — Dispatches `PageGet` by resolving the ID/alias, calling `retrievePage` for metadata and `listBlockChildren` (paginated) for content, then printing via `printPage` or `printPageJson`.

- `src/NotionCli/Commands/Page/Print.hs` — `printPage` renders blocks as ANSI-formatted text; `printPageJson` emits pretty-printed JSON.

- `src/NotionCli/Cli.hs` — Top-level CLI dispatch. Routes `Page` commands to `handlePageCommand`.

- `notion-cli.cabal` — Lists all exposed modules and dependencies.


## Plan of Work

The work is organized into four milestones.


### Milestone 1: Add PageMarkdown type and Servant endpoint to notion-client

At the end of this milestone, the `notion-client` library will have a new `PageMarkdown` data type and the Servant API type for `GET /v1/pages/{page_id}/markdown` defined in the `Notion.V1.Pages` module, but not yet wired into `Methods`. The library will compile successfully.

In `src/Notion/V1/Pages.hs`, add a new data type `PageMarkdown` that models the JSON response from the Notion API:

    data PageMarkdown = PageMarkdown
      { id :: PageID
      , markdown :: Text
      , truncated :: Bool
      , unknownBlockIds :: Vector UUID
      }

The API response also includes an `"object"` field with value `"page_markdown"`, but since we never branch on it and Servant already guarantees we called the right endpoint, we omit it from the record. The `FromJSON` instance must handle the snake_case field `"unknown_block_ids"` mapping to the camelCase Haskell field `unknownBlockIds`. The existing `aesonOptions` from `Notion.Prelude` handles this transformation (it converts `unknownBlockIds` to `unknown_block_ids` via the `labelModifier`). A manual `FromJSON` instance is needed because the response includes the `"object"` field which we want to skip, and the `aesonOptions`-based generic instance would fail on the extra field. Actually, since `aesonOptions` does not set `rejectUnknownFields`, a `genericParseJSON aesonOptions` instance will work — it will silently ignore the `"object"` field. So we can use a deriving-based approach.

Extend the existing Servant `API` type in `Notion.V1.Pages` by adding a fourth alternative for the markdown endpoint:

    type API =
      "pages"
        :> ( Capture "page_id" PageID
               :> Get '[JSON] PageObject
               :<|> ReqBody '[JSON] CreatePage
               :> Post '[JSON] PageObject
               :<|> Capture "page_id" PageID
               :> ReqBody '[JSON] UpdatePage
               :> Patch '[JSON] PageObject
               :<|> Capture "page_id" PageID
               :> "markdown"
               :> QueryParam "include_transcript" Bool
               :> Get '[JSON] PageMarkdown
           )

The new fourth branch reads as: `GET /v1/pages/{page_id}/markdown?include_transcript=<bool>`, returning `PageMarkdown` as JSON.

Update the module's export list to include `PageMarkdown(..)`.

Verify by running `cabal build` in the notion-client directory. It should compile. The `Methods` record does not yet include this new endpoint — that happens in Milestone 2.


### Milestone 2: Wire retrievePageMarkdown into Methods and bump API version

At the end of this milestone, the `Methods` record exposes `retrievePageMarkdown :: PageID -> Maybe Bool -> IO PageMarkdown` and the API version is bumped to `2026-03-11`. Both the notion-client library and the notion-cli application compile.

In `src/Notion/V1.hs`, make the following changes:

First, update the import of `Notion.V1.Pages` to also import `PageMarkdown`.

Second, add a new field to the `Methods` record:

    retrievePageMarkdown ::
      PageID ->
      Maybe Bool ->
      -- ^ include_transcript
      IO PageMarkdown,

Third, extend the destructuring pattern in `makeMethods` to bind the new client function. The current Pages section destructures three functions from `Pages.API`:

    ( retrievePage
        :<|> createPage
        :<|> updatePage
      )

This must now destructure four:

    ( retrievePage
        :<|> createPage
        :<|> updatePage
        :<|> retrievePageMarkdown
      )

The order must match the order of alternatives in the Servant `API` type defined in `Notion.V1.Pages`.

Fourth, bump the `notionVersion` string from `"2025-09-03"` to `"2026-03-11"` and update the comment.

Verify by running `cabal build` in both the notion-client directory and the notion-cli directory. Both should compile. At this point the new method exists but is not called by the CLI.


### Milestone 3: Test and publish notion-client

At the end of this milestone, the notion-client library has been tested against the live Notion API (including the new `retrievePageMarkdown` method) and published to Hackage as a new minor version. The test suite in `tasty/Main.hs` includes a new test that calls `retrievePageMarkdown` on a known page and asserts the response contains non-empty markdown. The release is performed using the `/release` skill in the notion-client repository.

In `tasty/Main.hs`, add a new test function `testRetrievePageMarkdown` that takes `Methods` and a page ID, calls `retrievePageMarkdown methods pageId Nothing`, and asserts that the `markdown` field of the result is non-empty. Add this test to the test tree. The test requires a `NOTION_TEST_PAGE_ID` environment variable (or a hardcoded known page ID) to identify the page to retrieve.

After tests pass, use the `/release minor` skill to bump the version (this is a backwards-compatible addition), update the changelog, tag, push, and publish to Hackage.


### Milestone 4: Add --markdown flag to notion-cli page get

At the end of this milestone, running `notion-cli page get <id> --markdown` calls the Notion markdown endpoint and prints the markdown to stdout. The `--markdown` and `--json` flags are mutually exclusive. The notion-cli's dependency on notion-client has been updated to require the newly published version.

In `src/NotionCli/Commands/Page/Types.hs`, replace the `jsonOutput :: Bool` field in `PageGetOpts` with a field that captures the chosen output format:

    data PageGetOpts = PageGetOpts
        { pageId :: !Text
        , outputFormat :: !OutputFormat
        }

The `OutputFormat` type already exists in this module but is unused. It currently has constructors `Human` and `Json`. Add a third constructor `Markdown`:

    data OutputFormat = Human | Json | Markdown

In `src/NotionCli/Commands/Page/Parser.hs`, replace the `--json` switch with a parser that chooses between three output formats. The `--json` and `--markdown` flags are optional switches; if neither is given, the default is `Human`:

    outputFormatParser :: Parser OutputFormat
    outputFormatParser =
        flag' Json (long "json" <> help "Output raw JSON instead of formatted text")
            <|> flag' Markdown (long "markdown" <> help "Output page content as markdown")
            <|> pure Human

    pageGetParser :: Parser PageGetOpts
    pageGetParser =
        PageGetOpts
            <$> (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "The Notion page ID or alias"))
            <*> outputFormatParser

In `src/NotionCli/Commands/Page/Handler.hs`, update the `PageGet` branch to dispatch on `OutputFormat` instead of a `Bool`. When the format is `Markdown`, call `retrievePageMarkdown` from the `Methods` record and print the markdown text directly. When `Human` or `Json`, keep the existing behavior (retrieve page + blocks):

    PageGet PageGetOpts{pageId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) pageId
        let uuid = UUID resolvedId
        case outputFormat of
            Markdown -> do
                pageMarkdown <- retrievePageMarkdown methods uuid Nothing
                Text.putStr (Notion.V1.Pages.markdown pageMarkdown)
            Json -> do
                page <- retrievePage methods uuid
                blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
                printPageJson page blocks
            Human -> do
                page <- retrievePage methods uuid
                blocks <- fetchAll (\cursor -> listBlockChildren methods uuid Nothing cursor)
                printPage page blocks

The handler must import `Notion.V1.Pages (PageMarkdown(..))` and `NotionCli.Commands.Page.Types (OutputFormat(..))`.

Verify by running `cabal build` in the notion-cli directory.


### Milestone 5: End-to-end validation

Run `notion-cli page get <real-page-id> --markdown` against a real Notion workspace and verify that markdown content is printed to stdout. Compare with the same page viewed in Notion to confirm the content is accurate. Try the same page with `--json` and no flags to confirm those paths still work.


## Concrete Steps

All commands are run from the notion-client library directory unless stated otherwise.

Milestone 1 — add type and API to notion-client:

    cd /Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client

Edit `src/Notion/V1/Pages.hs`:
1. Add `PageMarkdown(..)` to the export list.
2. Add the `PageMarkdown` data type after the existing `SelectOption` type.
3. Add `FromJSON` and `ToJSON` instances (use `genericParseJSON aesonOptions` / `genericToJSON aesonOptions`).
4. Extend the `API` type with the fourth alternative for the markdown endpoint.

Edit `notion-client.cabal`: no changes needed (no new module).

Build:

    cabal build

Expected: compiles with no errors. There may be a warning about the new `retrievePageMarkdown` field not being used yet in `Notion.V1` — that is expected and fixed in Milestone 2.

Milestone 2 — wire into Methods:

Edit `src/Notion/V1.hs`:
1. Add `PageMarkdown` to the import from `Notion.V1.Pages`.
2. Add `retrievePageMarkdown` field to the `Methods` record.
3. Extend the `:<|>` destructuring for Pages to include the fourth function.
4. Bump `notionVersion` to `"2026-03-11"`.

Build:

    cabal build

Expected: compiles with no errors.

Then build notion-cli:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

Expected: compiles. The new method is available but not called yet.

Milestone 3 — test and publish notion-client:

    cd /Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client

Edit `tasty/Main.hs`:
1. Import `Notion.V1.Pages (PageMarkdown(..))`.
2. Add a `testRetrievePageMarkdown` function that calls `retrievePageMarkdown` and asserts non-empty markdown.
3. Add the test to the test tree.

Run tests:

    export NOTION_TOKEN="<token>"
    cabal test

Expected: all tests pass, including the new markdown test.

Publish using the release skill (`/release minor`) which bumps the version, updates CHANGELOG.md, tags, pushes, and publishes to Hackage.

Milestone 4 — update the CLI:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli

Edit `src/NotionCli/Commands/Page/Types.hs`:
1. Replace `jsonOutput :: Bool` with `outputFormat :: !OutputFormat` in `PageGetOpts`.
2. Add `Markdown` constructor to `OutputFormat`.

Edit `src/NotionCli/Commands/Page/Parser.hs`:
1. Import `OutputFormat(..)` from `NotionCli.Commands.Page.Types`.
2. Replace the `--json` switch with the `outputFormatParser`.
3. Update `pageGetParser` to use `outputFormatParser`.

Edit `src/NotionCli/Commands/Page/Handler.hs`:
1. Add imports for `PageMarkdown`, `OutputFormat(..)`.
2. Replace the `if jsonOutput` branch with a `case outputFormat of` expression.
3. In the `Markdown` case, call `retrievePageMarkdown methods uuid Nothing` and print the `markdown` field.

Build:

    cabal build

Expected: compiles with no errors.

Milestone 5 — end-to-end validation:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal run notion-cli -- page get <page-id-or-alias> --markdown

Expected: the page's content appears as markdown on stdout. Headings, paragraphs, lists, code blocks, and other content should be present.

    cabal run notion-cli -- page get <page-id-or-alias> --json

Expected: same JSON output as before (page metadata + blocks).

    cabal run notion-cli -- page get <page-id-or-alias>

Expected: same human-readable ANSI text output as before.


## Validation and Acceptance

The change is accepted when all of the following hold:

1. `cabal build` succeeds in both the notion-client and notion-cli directories with no errors.

2. Running `notion-cli page get <page-id> --markdown` against a real Notion page prints markdown content to stdout. The output should include recognizable page elements (headings, paragraphs, etc.) in markdown syntax.

3. Running `notion-cli page get <page-id> --json` produces the same JSON output as before the change.

4. Running `notion-cli page get <page-id>` (no flags) produces the same human-readable text output as before.

5. Running `notion-cli page get <page-id> --json --markdown` fails with an optparse-applicative error indicating the flags are mutually exclusive (this is the natural behavior of the `<|>` combinator — it picks the first match, so `--json` would win; but specifying both on the command line will actually just use whichever parser matches first, which is acceptable behavior).


## Idempotence and Recovery

All steps are safe to repeat. Editing source files and running `cabal build` is idempotent. If a build fails, read the error, fix the source, and rebuild. There are no database migrations, file-system side effects, or destructive operations.

If the API version bump to `2026-03-11` causes issues with existing endpoints, the version string in `src/Notion/V1.hs` can be reverted to `"2025-09-03"` and the markdown endpoint can be skipped until the issue is investigated. Notion's API versioning policy is that newer versions are backward-compatible, so this should not happen.


## Interfaces and Dependencies

The only new dependency surface is the Notion REST API endpoint `GET /v1/pages/{page_id}/markdown`, which requires `Notion-Version: 2026-03-11`. No new Haskell package dependencies are needed.

In `src/Notion/V1/Pages.hs`, define:

    data PageMarkdown = PageMarkdown
      { id :: PageID
      , markdown :: Text
      , truncated :: Bool
      , unknownBlockIds :: Vector UUID
      }

    instance FromJSON PageMarkdown -- via genericParseJSON aesonOptions
    instance ToJSON PageMarkdown   -- via genericToJSON aesonOptions

In `src/Notion/V1.hs`, add to `Methods`:

    retrievePageMarkdown :: PageID -> Maybe Bool -> IO PageMarkdown

In `src/NotionCli/Commands/Page/Types.hs`, the `OutputFormat` type becomes:

    data OutputFormat = Human | Json | Markdown
