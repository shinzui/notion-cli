---
id: 14
slug: workspace-full-text-search
title: "Add Full-Text Search Across the Workspace"
kind: exec-plan
created_at: 2026-03-31T13:53:07Z
intention: "intention_01kn2206etezdbs084xxaha921"
---


# Add Full-Text Search Across the Workspace

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, a user can run `notion-cli search "meeting notes"` and get back a list of all matching pages and data sources across their entire Notion workspace. Today the only search capability is `notion-cli datasource search`, which is limited to finding data sources by name. The new top-level `search` command searches the full workspace, returns both pages and data sources, supports filtering by object type, supports sort order, supports pagination, and offers both human-readable and JSON output. This is the primary discovery mechanism for finding content across Notion from the command line.


## Progress

- [x] Create `src/NotionCli/Commands/Search/Types.hs` with command and options types. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Search/Parser.hs` with optparse-applicative parsers. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Search/Print.hs` with human and JSON output formatters. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Search/Handler.hs` with search logic using `Notion.V1.Search`. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Search.hs` facade module re-exporting public API. (2026-03-31)
- [x] Wire the `search` command into `src/NotionCli/Cli.hs`. (2026-03-31)
- [x] Register all new modules in `notion-cli.cabal`. (2026-03-31)
- [x] Build successfully with `nix build`. (2026-03-31)
- [x] Run `nix fmt` and verify formatting. (2026-03-31)
- [x] Manually validate with a live workspace: `notion-cli search <query>`. (2026-03-31)
- [x] Validate `--pages` filter shows only pages. (2026-03-31)
- [x] Validate `--datasources` filter shows only data sources. (2026-03-31)
- [x] Validate `--json` output is well-formed JSON. (2026-03-31)
- [x] Validate `--sort ascending` and `--sort descending` affect result order. (2026-03-31)


## Surprises & Discoveries

- Nix git-based flake requires new files to be `git add`-ed before `nix build` can see them. Staging the files before building resolved the initial build failure.


## Decision Log

- Decision: Make `search` a top-level command rather than a subcommand of an existing command.
  Rationale: Search is a cross-cutting workspace operation that does not belong under `page`, `database`, or `datasource`. A top-level command mirrors how users think about search — as a global action.
  Date: 2026-03-31

- Decision: Use `--pages` and `--datasources` flags for object-type filtering rather than a single `--filter` option.
  Rationale: Boolean flags are simpler to use and compose naturally. The Notion API search filter only supports two object types (page and data_source), so a freeform string adds complexity without value.
  Date: 2026-03-31

- Decision: Reuse `Notion.V1.Pagination.paginateAll` for pagination rather than the CLI-local `NotionCli.Pagination.fetchAll`.
  Rationale: The `datasource search` handler already uses `paginateAll` from the client library. This keeps the search command consistent with the existing pattern for search pagination. The CLI-local `fetchAll` has a slightly different signature that expects `Maybe Text -> IO (ListOf a)`, whereas `paginateAll` handles the cursor threading internally via the same signature. Both work, but consistency with the existing search usage is preferred.
  Date: 2026-03-31

- Decision: Display page results with their extracted title, URL, and last-edited time, and data source results with their title and URL.
  Rationale: These are the most useful fields for identifying results in a search listing. The title gives identity, the URL enables navigation, and the last-edited time provides recency context for pages.
  Date: 2026-03-31


## Outcomes & Retrospective

All acceptance criteria pass. The `search` command successfully queries the Notion workspace, returns both pages and data sources, supports `--pages` and `--datasources` filters, `--sort` ordering, and `--json` output. Empty queries correctly show `(no results)`. The implementation required 5 new source files, 2 edits to existing files (Cli.hs, notion-cli.cabal), and followed the established command module pattern exactly. The `notion-client` library's existing search bindings made this straightforward — no library changes were needed.


## Context and Orientation

notion-cli is a Haskell CLI application built with `optparse-applicative` for argument parsing and the `notion-client` library for Notion API access. The project uses Nix for building (`nix build`) and formatting (`nix fmt`).

The CLI entry point is `src/NotionCli/Cli.hs`. It defines a `Command` sum type where each constructor corresponds to a top-level subcommand (e.g., `Page`, `Comment`, `Database`, `DataSource`). The `commandsParser` function registers each subcommand with `optparse-applicative`, and `handleCommand` dispatches to the appropriate handler. Each command module follows a four-file pattern: `Types.hs` (data types), `Parser.hs` (argument parsers), `Handler.hs` (business logic), and `Print.hs` (output formatting), unified by a facade module that re-exports the public surface.

The `notion-client` library (source at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`) already provides full search API bindings in `Notion.V1.Search`. The key types are:

- `SearchRequest`: The request body sent to `POST /v1/search`. Fields: `query` (optional text), `sort` (optional `SearchSort`), `filter` (optional `SearchFilter`), `startCursor` (optional cursor for pagination), `pageSize` (optional page size).
- `_SearchRequest`: A default `SearchRequest` with all fields set to `Nothing`.
- `SearchSort`: Holds a `direction` (`Ascending` or `Descending`) and a `timestamp` field (always `"last_edited_time"` for the Notion search API).
- `SearchFilter`: Holds a `value` (`SearchPage` or `SearchDataSource`) and a `property` field (always `"object"`).
- `pageFilter` / `dataSourceFilter`: Convenience constructors for `SearchFilter`.
- `SearchResult`: A sum type — `PageResult PageObject | DataSourceResult DataSourceObject`.
- `parseSearchResults`: Converts `ListOf Value` into `Vector SearchResult`, silently dropping unparseable results.

The `Methods` record in `Notion.V1` exposes `search :: SearchRequest -> IO (ListOf Value)`. Pagination is handled by `Notion.V1.Pagination.paginateAll`, which takes a `(Maybe Text -> IO (ListOf a))` callback and accumulates all pages into a `Vector a`.

There is already a `datasource search` subcommand in `src/NotionCli/Commands/DataSource/Handler.hs` that uses the search API filtered to data sources only. The existing `printSearchResults` and `printSearchResultsJson` functions in `src/NotionCli/Commands/DataSource/Print.hs` only handle `DataSourceResult` — they silently discard `PageResult` entries. The new top-level search command will need its own print functions that handle both result types.

A `PageObject` (from `Notion.V1.Pages`) has fields: `id`, `createdTime`, `lastEditedTime`, `properties` (a `Map Text PropertyValue`), `url`, `parent`, `inTrash`, and others. The title is extracted from the properties map by finding the `TitleValue` constructor — the helper `NotionCli.Commands.Page.Print.extractTitle` does this, and `NotionCli.RichText.extractTitle` provides a similar helper for `Vector RichText`. A `DataSourceObject` (from `Notion.V1.DataSources`) has fields: `id`, `title` (a `Vector RichText`), `url`, `description`, and others.

The `NotionCli.Pretty` module provides ANSI formatting helpers: `bold`, `dim`, `sectionHeader`, and `putDim`.


## Plan of Work

The work proceeds in a single milestone because the change is straightforward and self-contained: create five new files, wire them into the CLI, and register them in the cabal file.


### Milestone 1: Implement the `search` Command

At the end of this milestone, running `notion-cli search "query text"` will call the Notion search API and display matching pages and data sources. The command supports `--pages` to filter to pages only, `--datasources` to filter to data sources only, `--sort ascending` or `--sort descending` to control result ordering by last-edited time, and `--json` for machine-readable output.

**Types** — Create `src/NotionCli/Commands/Search/Types.hs`. Define `SearchCommand` as a single constructor wrapping `SearchOpts`. `SearchOpts` has fields: `queryText :: !Text` (the search query, required positional argument), `filterPages :: !Bool` (whether `--pages` was passed), `filterDataSources :: !Bool` (whether `--datasources` was passed), `sortDirection :: !(Maybe Text)` (the value of `--sort`, either `"ascending"` or `"descending"`), and `jsonOutput :: !Bool` (whether `--json` was passed).

**Parser** — Create `src/NotionCli/Commands/Search/Parser.hs`. Define `searchCommandParser :: Parser SearchCommand`. The query is a required positional argument (`strArgument` with metavar `QUERY`). The `--pages` and `--datasources` flags are `switch` options. The `--sort` flag is an optional `strOption` with metavar `DIRECTION`. The `--json` flag is a `switch`.

**Print** — Create `src/NotionCli/Commands/Search/Print.hs`. Define `printSearchResults :: Vector SearchResult -> IO ()` for human-readable output and `printSearchResultsJson :: Vector SearchResult -> IO ()` for JSON output. For human output, each result is printed on one line: an icon-style type tag (`[page]` or `[datasource]`), the title in bold, and the URL in dim. For JSON output, emit a JSON array where each element has `"type"`, `"id"`, `"title"`, and `"url"` fields.

**Handler** — Create `src/NotionCli/Commands/Search/Handler.hs`. Define `handleSearchCommand :: Methods -> SearchCommand -> IO ()`. The handler builds a `SearchRequest` from the options: sets `query` to `Just queryText`, sets `filter` based on the flags (if `--pages` is set, use `pageFilter`; if `--datasources` is set, use `dataSourceFilter`; if neither or both, use `Nothing` for no filter), sets `sort` if `--sort` is provided (constructing `SearchSort` with the given direction and timestamp `"last_edited_time"`), and sets `pageSize` to `Just 100`. It then calls `paginateAll` with a closure that calls `search methods` with the request (threading the cursor into `startCursor`). The raw `Vector Value` results are wrapped in a `ListOf` and passed to `parseSearchResults` to get `Vector SearchResult`. Finally, either `printSearchResults` or `printSearchResultsJson` is called based on the `jsonOutput` flag.

**Facade** — Create `src/NotionCli/Commands/Search.hs`. Re-export `SearchCommand`, `searchCommandParser`, and `handleSearchCommand`.

**CLI wiring** — In `src/NotionCli/Cli.hs`, add a `Search !SearchCommand` constructor to the `Command` type. Add `import NotionCli.Commands.Search (SearchCommand, searchCommandParser, handleSearchCommand)`. Add a `command "search"` entry in `commandsParser` with progDesc `"Search across the workspace"`. Add a `Search searchCmd -> handleSearchCommand methods searchCmd` case in `handleCommand`. Note that `handleSearchCommand` does not need `FzfConfig` or `ResolvedConfig` — it only needs `Methods` because there is no alias resolution or FZF selection involved.

**Cabal registration** — Add all five new modules to the `exposed-modules` list in `notion-cli.cabal`: `NotionCli.Commands.Search`, `NotionCli.Commands.Search.Handler`, `NotionCli.Commands.Search.Parser`, `NotionCli.Commands.Search.Print`, `NotionCli.Commands.Search.Types`.

After completing these edits, run:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix build

This should succeed with no errors. Then run:

    nix fmt

To ensure the code is formatted consistently.


## Concrete Steps

All commands are run from the working directory `/Users/shinzui/Keikaku/bokuno/notion-cli`.

1. Create the five source files as described in the Plan of Work above.

2. Edit `src/NotionCli/Cli.hs` to wire in the search command.

3. Edit `notion-cli.cabal` to register the new modules.

4. Build:

        nix build

    Expected: build succeeds with no errors.

5. Format:

        nix fmt

    Expected: exits cleanly (may reformat files).

6. If formatting changed files, rebuild to confirm:

        nix build

7. Test with a live workspace:

        ./result/bin/notion-cli search "test"

    Expected output (human-readable): one line per result showing type tag, title, and URL. Example:

        [page]        Meeting Notes  https://www.notion.so/...
        [datasource]  Project Tasks  https://www.notion.so/...

8. Test with `--json`:

        ./result/bin/notion-cli search "test" --json

    Expected: a JSON array of objects with `type`, `id`, `title`, `url` fields.

9. Test with `--pages`:

        ./result/bin/notion-cli search "test" --pages

    Expected: only `[page]` results appear.

10. Test with `--datasources`:

        ./result/bin/notion-cli search "test" --datasources

    Expected: only `[datasource]` results appear.

11. Test with `--sort`:

        ./result/bin/notion-cli search "test" --sort descending

    Expected: results ordered by last-edited time, most recent first.


## Validation and Acceptance

The feature is accepted when all of the following hold:

1. `nix build` succeeds without errors or warnings.
2. `nix fmt` produces no changes (code is already formatted).
3. `notion-cli search "QUERY"` returns results from the workspace, displaying both pages and data sources with type tags, titles, and URLs.
4. `notion-cli search "QUERY" --pages` returns only page results.
5. `notion-cli search "QUERY" --datasources` returns only data source results.
6. `notion-cli search "QUERY" --json` returns well-formed JSON with `type`, `id`, `title`, `url` fields per result.
7. `notion-cli search "QUERY" --sort ascending` and `--sort descending` change the result order.
8. `notion-cli search "QUERY"` with a query that matches nothing prints `(no results)`.
9. `notion-cli search --help` prints a usage summary showing the `QUERY` argument and all flags.


## Idempotence and Recovery

All steps are additive — they create new files or add lines to existing files. Running the steps multiple times is safe: file creation is idempotent (the content is the same each time), and the cabal/CLI edits are specific insertions that can be verified by reading the file. If the build fails partway through, fix the error and re-run `nix build`; no rollback is needed. If a file was partially created, delete it and recreate it from the plan.


## Interfaces and Dependencies

The following library modules are used (all already available as dependencies of notion-cli):

- `Notion.V1` — provides the `Methods` record with the `search` field.
- `Notion.V1.Search` — provides `SearchRequest`, `_SearchRequest`, `SearchSort`, `SearchSortDirection(..)`, `SearchFilter`, `SearchResult(..)`, `parseSearchResults`, `pageFilter`, `dataSourceFilter`.
- `Notion.V1.Pagination` — provides `paginateAll`.
- `Notion.V1.ListOf` — provides `ListOf(..)` for constructing the wrapper needed by `parseSearchResults`.
- `Notion.V1.Common` — provides `UUID(..)`.
- `Notion.V1.Pages` — provides `PageObject(..)`.
- `Notion.V1.DataSources` — provides `DataSourceObject(..)`.
- `Options.Applicative` — argument parsing.
- `Data.Aeson` / `Data.Aeson.Encode.Pretty` — JSON output.
- `Data.Vector` — result collections.
- `Data.Text` / `Data.Text.IO` — text output.

The following types and functions must exist at the end of the milestone:

In `src/NotionCli/Commands/Search/Types.hs`:

    data SearchCommand = Search !SearchOpts
    data SearchOpts = SearchOpts
        { queryText       :: !Text
        , filterPages     :: !Bool
        , filterDataSources :: !Bool
        , sortDirection   :: !(Maybe Text)
        , jsonOutput      :: !Bool
        }

In `src/NotionCli/Commands/Search/Parser.hs`:

    searchCommandParser :: Parser SearchCommand

In `src/NotionCli/Commands/Search/Print.hs`:

    printSearchResults     :: Vector SearchResult -> IO ()
    printSearchResultsJson :: Vector SearchResult -> IO ()

In `src/NotionCli/Commands/Search/Handler.hs`:

    handleSearchCommand :: Methods -> SearchCommand -> IO ()

In `src/NotionCli/Commands/Search.hs`:

    -- re-exports SearchCommand, searchCommandParser, handleSearchCommand
