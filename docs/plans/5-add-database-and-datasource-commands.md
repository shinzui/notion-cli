---
id: 5
slug: add-database-and-datasource-commands
title: "Add Database and Data Source Commands to the CLI"
kind: exec-plan
created_at: 2026-03-30T05:26:19Z
intention: "intention_01kmyd8ahae85t3yb4vxejyv8d"
---


# Add Database and Data Source Commands to the CLI

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users of `notion-cli` will be able to interact with Notion databases and data sources directly from the command line. Today the CLI only supports pages, comments, aliases, config, completions, and help. This plan adds two new top-level command groups — `database` and `datasource` — that expose the core CRUD, query, search, and view-listing operations available through the Notion API. It also upgrades the `notion-client` dependency from 0.3.1.0 to 0.5.0.0, which introduces typed property values (`PropertyValue` sum type replacing untyped `PropertyItem`), typed filters/sorts, typed property schemas, auto-pagination helpers, typed error handling, and a views API.

After implementation, a user can run commands like:

    notion-cli database get <ID_OR_ALIAS>
    notion-cli database get <ID_OR_ALIAS> --json
    notion-cli datasource get <ID_OR_ALIAS>
    notion-cli datasource query <ID_OR_ALIAS>
    notion-cli datasource query <ID_OR_ALIAS> --json
    notion-cli datasource query <ID_OR_ALIAS> --filter-status "Done"
    notion-cli datasource views <ID_OR_ALIAS>
    notion-cli datasource search "meeting notes"

and see human-readable or JSON output of database metadata, data source schemas, query results (pages), and view listings.


## Progress

- [x] Milestone 1: Upgrade notion-client to 0.5.0.0 and fix all compilation breakage (2026-03-29)
  - [x] Update `notion-cli.cabal` dependency bound from `>=0.3.1.0 && <0.4` to `>=0.5.0.0 && <0.6`
  - [x] Update `flake.nix` notion-client-src input to point to latest commit (20b17f2a)
  - [x] Add `cabal.project` optional-packages entry for local notion-client source
  - [x] Fix `src/NotionCli/Commands/Page/Print.hs`: replace `PropertyItem`/`PropertyValueType` usage with `PropertyValue` pattern matching and `RichText.plainText`
  - [x] Fix `src/NotionCli/Commands/Page/Handler.hs`: replace old `PropertyValue`/`PropertyValueType` with `titleValue` smart constructor and `RichText` type
  - [x] Verify build compiles: `cabal build`
- [x] Milestone 2: Add `database` command group (2026-03-29)
  - [x] Create `src/NotionCli/Commands/Database/Types.hs`
  - [x] Create `src/NotionCli/Commands/Database/Parser.hs`
  - [x] Create `src/NotionCli/Commands/Database/Handler.hs`
  - [x] Create `src/NotionCli/Commands/Database/Print.hs`
  - [x] Create `src/NotionCli/Commands/Database.hs` (re-export module)
  - [x] Wire `Database` command into `src/NotionCli/Cli.hs`
  - [x] Register all new modules in `notion-cli.cabal`
  - [x] Verify build compiles: `cabal build`
- [x] Milestone 3: Add `datasource` command group (2026-03-29)
  - [x] Create `src/NotionCli/Commands/DataSource/Types.hs`
  - [x] Create `src/NotionCli/Commands/DataSource/Parser.hs`
  - [x] Create `src/NotionCli/Commands/DataSource/Handler.hs`
  - [x] Create `src/NotionCli/Commands/DataSource/Print.hs`
  - [x] Create `src/NotionCli/Commands/DataSource.hs` (re-export module)
  - [x] Wire `DataSource` command into `src/NotionCli/Cli.hs`
  - [x] Register all new modules in `notion-cli.cabal`
  - [x] Verify build compiles: `cabal build`
- [x] Milestone 4: Add help topic and final validation (2026-03-29)
  - [x] Add help topic `help/databases.md` documenting the database and datasource commands
  - [x] Register help topic in `src/NotionCli/Commands/Help/Handler.hs`
  - [x] Verify `notion-cli help databases` works
  - [x] Verify all CLI help output for new commands


## Surprises & Discoveries

- `DatabaseObject` has no `ToJSON` instance in notion-client 0.5.0.0, so JSON output for `database get --json` required manual `Aeson.object` construction from record fields.
- `DuplicateRecordFields` extension caused extensive ambiguity issues with field accessors like `id`, `url`, `filter`, `title`, `description`, `properties` when multiple record types were imported in the same module. Resolved by using record pattern matching at binding sites instead of field accessors.
- The notion-client 0.5.0.0 library was not yet on Hackage, requiring an `optional-packages` entry in `cabal.project` pointing to the local source path for development builds.


## Decision Log

- Decision: Upgrade directly from 0.3.1.0 to 0.5.0.0, skipping 0.3.0.0 and 0.4.0.0.
  Rationale: The CLI was pinned to 0.3.1.0. Version 0.5.0.0 is the latest release and includes all the typed property, filter, sort, and view features needed for database/datasource support. Intermediate versions have no independent value for the CLI.
  Date: 2026-03-29

- Decision: Use `datasource` (one word) as the CLI command name, not `data-source`.
  Rationale: CLI convention in this project uses single-word subcommands (`page`, `comment`, `alias`, `config`). `datasource` follows that pattern. The Notion API uses `data_source` but CLI naming should optimize for typing convenience.
  Date: 2026-03-29

- Decision: Model the `database` command as a thin retrieval layer (get, list-datasources) and put query/views/search under `datasource`, because the Notion API routes queries and views through data sources rather than databases in API version 2025-09-03+.
  Rationale: The Notion API has moved schema and query operations to data sources. Databases are a container for data sources. The CLI should reflect the API's actual routing to avoid confusion.
  Date: 2026-03-29

- Decision: Use the library's `paginateAll` from `Notion.V1.Pagination` instead of the CLI's own `NotionCli.Pagination.fetchAll` for new commands.
  Rationale: The 0.5.0.0 library provides auto-pagination helpers that are more robust. Existing commands will continue to use `fetchAll` to minimize churn; new commands will use the library's helpers. Migrating old commands to the library's pagination can be done as a follow-up.
  Date: 2026-03-29

- Decision: Provide simple convenience filters (--filter-status, --filter-select) as CLI flags that construct `PropertyFilter` values, rather than exposing the full filter DSL.
  Rationale: The full filter DSL is complex (compound And/Or with 22 condition types). Exposing common filters as flags covers the majority of use cases and keeps the CLI ergonomic. Power users can use `--json` output and pipe to `jq` for complex filtering.
  Date: 2026-03-29


## Outcomes & Retrospective

All four milestones completed. The CLI now supports:
- `database get` and `database datasources` commands for viewing databases
- `datasource get`, `datasource query`, `datasource views`, and `datasource search` commands
- Typed property value support via notion-client 0.5.0.0 upgrade
- Convenience filter flags (`--filter-status`, `--filter PROP=VALUE`) for querying
- Help topic `databases` documenting all new commands

Remaining work for future plans:
- Migrate existing `NotionCli.Pagination.fetchAll` usage in page/comment commands to library's `paginateAll`
- Add `ToJSON` instance upstream to notion-client for `DatabaseObject` and `DataSourceObject`
- Add more filter types (date, number, checkbox) as convenience flags if needed
- Add sort flags (`--sort PROPERTY`, `--sort-direction asc/desc`)


## Context and Orientation

The project is a Haskell CLI application (`notion-cli`) that interacts with the Notion API. It is structured as a library (`src/`) and an executable (`app/Main.hs`). The library contains the core logic, organized by command group.

Key terms:
- **Database**: A Notion container that holds structured data, similar to a spreadsheet. It has metadata (title, icon, cover) and contains one or more data sources.
- **Data Source**: A schema-and-content unit within a database. It defines the property columns (schema) and contains pages (rows). In API version 2025-09-03+, most operations (query, views, schema) route through data sources rather than databases directly.
- **Property Schema**: The definition of a database column (e.g., "Status" is a select property with options "Done", "In Progress"). Defined in `Notion.V1.Properties.PropertySchema`.
- **Property Value**: The actual data in a page's column (e.g., the Status column has value "Done"). Defined in `Notion.V1.PropertyValue.PropertyValue` — a sum type with 23 variants.
- **View**: A saved configuration (filters, sorts, layout) for displaying data source contents. Types include table, board, list, calendar, timeline, gallery, form, chart, map, dashboard.
- **Methods**: A record of functions in `Notion.V1.Methods` that wraps each API endpoint. The CLI creates this via `makeMethods` in `NotionCli.Config.withNotionClient`.
- **Alias**: A short name (e.g., "tasks") that maps to a Notion resource UUID, stored in a local SQLite database. Aliases resolve to IDs transparently in commands.

File structure relevant to this plan:

    notion-cli.cabal             — Package definition, dependency bounds, module list
    cabal.project                — Project-level cabal configuration (currently just "packages: .")
    flake.nix                    — Nix build, references notion-client-src input
    nix/haskell-overlay.nix      — Nix overlay that builds notion-client from source
    src/NotionCli/Cli.hs         — CLI entry point, command parser, dispatch
    src/NotionCli/Config.hs      — Re-exports config types, provides withNotionClient
    src/NotionCli/Config/Types.hs — ResolvedConfig and related types
    src/NotionCli/Pagination.hs  — fetchAll helper for cursor-based pagination
    src/NotionCli/Pretty.hs      — Terminal formatting helpers (bold, dim, sectionHeader)
    src/NotionCli/Prelude.hs     — Common imports re-exported
    src/NotionCli/Alias/Types.hs — ResourceType (Page, Database, DataSource), Alias
    src/NotionCli/Alias/Resolve.hs — resolveIdOrAlias for UUID-or-alias resolution
    src/NotionCli/Commands/Page/  — Existing page command (model to follow for new commands)
    src/NotionCli/Commands/Comment/ — Existing comment command
    help/                        — Help topic markdown files

The current `notion-client` dependency is pinned to `>=0.3.1.0 && <0.4`. The library is built from source via a nix flake input `notion-client-src` pointing to git commit `6b7c1c255b201a0f3611c83bc9299fe790efd330`. The latest commit on the library is `20b17f2a77afef8d2580f73a928082cc637cc3a9` (version 0.5.0.0).

The existing command pattern is:
1. A `Types.hs` module defines the command ADT and option records
2. A `Parser.hs` module defines optparse-applicative parsers
3. A `Handler.hs` module implements the command logic using `Methods`
4. A `Print.hs` module handles formatting output (human-readable and JSON)
5. A top-level module (e.g., `Commands/Page.hs`) re-exports everything
6. `Cli.hs` adds the command to the `Command` ADT, parser, and dispatch


## Plan of Work

The work is divided into four milestones. Each builds on the previous and leaves the codebase in a compilable, working state.


### Milestone 1: Upgrade notion-client to 0.5.0.0

This milestone updates the dependency and fixes all compilation breakage caused by the breaking changes in versions 0.3.0.0, 0.4.0.0, and 0.5.0.0. At the end, `cabal build` succeeds and the existing `page` and `comment` commands continue to work.

The major breaking change affecting existing code is that `PageObject.properties` changed from `Map Text PropertyItem` (with `PropertyItem { type_ :: PropertyValueType, value :: Maybe Value }`) to `Map Text PropertyValue` (a proper sum type). This impacts `Page/Print.hs` (which reads properties) and `Page/Handler.hs` (which creates pages).

In `notion-cli.cabal`, change line 89 from `notion-client >=0.3.1.0 && <0.4` to `notion-client >=0.5.0.0 && <0.6`.

In `flake.nix`, change the `notion-client-src` URL to reference the new commit hash `20b17f2a77afef8d2580f73a928082cc637cc3a9`.

In `src/NotionCli/Commands/Page/Print.hs`, the function `extractTitle` currently filters on `PropertyItem{type_} -> type_ == Title` and then extracts the value via `PropertyItem{value = Just v}`. With the new library, `properties` is `Map Text PropertyValue`. The function should pattern-match on `TitleValue _ richTexts` to extract the title. The helper `extractRichTextArray` which operates on raw `Value` should be replaced with a function that concatenates `plainText` fields from the `Vector RichText`. The `PropertyItem` and `PropertyValueType` imports from `Notion.V1.Pages` must be replaced with `PropertyValue(..)` from `Notion.V1.PropertyValue` and `RichText(..)` from `Notion.V1.RichText`.

In `src/NotionCli/Commands/Page/Handler.hs`, the page creation code constructs `PropertyValue{type_ = Title, value = Just titleRichText}` and builds `props = Map.fromList [("title", ...)]`. This needs to use the new smart constructor `titleValue` from `Notion.V1.PropertyValue`. The import of `PropertyValue(..)`, `PropertyValueType(..)` from `Notion.V1.Pages` is replaced with an import of `titleValue` from `Notion.V1.PropertyValue`. The title rich text construction using raw `Aeson.object`/`Aeson.Array` should be replaced with a `Vector RichText` using the `RichText` type from `Notion.V1.RichText`, or kept as a simple plain-text approach using the library's smart constructors. Since `mkCreatePage` now takes `Map Text PropertyValue` (where `PropertyValue` is the new sum type), the construction becomes `Map.fromList [("title", titleValue richTexts)]`.

After these edits, run `cabal build` from the project root. Expected: clean compilation with possible warnings but no errors.

Acceptance: `cabal build` succeeds. Running `notion-cli page get <any-page-id>` still works (displays page title and content). Running `notion-cli page create --database <id> --title "test"` still works.


### Milestone 2: Add `database` command group

This milestone adds the `database` top-level command with two subcommands: `get` (retrieve database metadata) and `datasources` (list the data sources within a database). At the end, `notion-cli database get <ID>` displays database metadata and `notion-cli database datasources <ID>` lists data source names and IDs.

Create the following files following the established pattern from `Commands/Page/`:

`src/NotionCli/Commands/Database/Types.hs` defines the command ADT:

    DatabaseCommand = DatabaseGet DatabaseGetOpts | DatabaseListDataSources DatabaseListDSOpts

`DatabaseGetOpts` has fields `databaseId :: Text` and `outputFormat :: OutputFormat`. `DatabaseListDSOpts` has field `databaseId :: Text`.

`src/NotionCli/Commands/Database/Parser.hs` defines optparse-applicative parsers for the subcommands. The `get` subcommand takes a positional DATABASE_ID_OR_ALIAS argument and optional `--json` flag. The `datasources` subcommand takes a positional DATABASE_ID_OR_ALIAS argument.

`src/NotionCli/Commands/Database/Print.hs` provides human-readable and JSON printing for `DatabaseObject`. The human-readable output shows: title (bold), URL (dim), description (if any), property count and names from data sources (if the database has data sources). It also provides printing for data source listings, showing each data source's title, ID, and property count.

`src/NotionCli/Commands/Database/Handler.hs` implements the command dispatch. For `DatabaseGet`, it resolves the alias, calls `retrieveDatabase methods (UUID resolvedId)`, and prints the result. For `DatabaseListDataSources`, it retrieves the database and prints each data source entry from `DatabaseObject.dataSources`.

`src/NotionCli/Commands/Database.hs` re-exports the public types and functions.

In `src/NotionCli/Cli.hs`, add `Database !DatabaseCommand` to the `Command` ADT, add a `command "database"` entry to `commandsParser`, import from `NotionCli.Commands.Database`, and add a `Database dbCmd -> handleDatabaseCommand config methods dbCmd` case to `handleCommand`.

Register all five new modules in `notion-cli.cabal` under `exposed-modules`.

After these edits, run `cabal build`. Expected: clean compilation.

Acceptance: `notion-cli database get <database-id> --json` returns the full database JSON. `notion-cli database get <database-id>` displays a human-readable summary. `notion-cli database datasources <database-id>` lists data sources with names and IDs. Using an alias instead of an ID also works (if an alias of type `database` exists).


### Milestone 3: Add `datasource` command group

This milestone adds the `datasource` top-level command with four subcommands: `get` (retrieve data source metadata and schema), `query` (query pages within a data source), `views` (list views on a data source), and `search` (search for data sources by name using the Notion search API).

`src/NotionCli/Commands/DataSource/Types.hs` defines:

    DataSourceCommand
      = DSGet DSGetOpts
      | DSQuery DSQueryOpts
      | DSViews DSViewsOpts
      | DSSearch DSSearchOpts

`DSGetOpts` has `dataSourceId :: Text` and `outputFormat :: OutputFormat`. `DSQueryOpts` has `dataSourceId :: Text`, `outputFormat :: OutputFormat`, `filterStatus :: Maybe Text`, and `filterSelect :: Map Text Text` (property name to value). `DSViewsOpts` has `dataSourceId :: Text` and `jsonOutput :: Bool`. `DSSearchOpts` has `queryText :: Text` and `jsonOutput :: Bool`.

`src/NotionCli/Commands/DataSource/Parser.hs` defines parsers. The `query` subcommand supports `--filter-status VALUE` and repeatable `--filter PROPERTY=VALUE` for select property filters. The `search` subcommand takes a positional QUERY argument.

`src/NotionCli/Commands/DataSource/Print.hs` provides:
- `printDataSource`: human-readable display of a `DataSourceObject` — title, URL, description, and a table of property schemas (name, type, and configuration summary like select options or number format).
- `printDataSourceJson`: JSON output of a `DataSourceObject`.
- `printQueryResults`: human-readable tabular display of query result pages. For each page, extract and display key property values (title, select/status values, dates, checkboxes, etc.) using `PropertyValue` pattern matching.
- `printQueryResultsJson`: JSON output of query results.
- `printViews`: human-readable listing of views (name, type, data source ID).
- `printViewsJson`: JSON output of views.
- `printSearchResults`: human-readable listing of found data sources (title, ID, URL).

`src/NotionCli/Commands/DataSource/Handler.hs` implements:
- `DSGet`: resolves alias, calls `retrieveDataSource methods (UUID id)`, prints result.
- `DSQuery`: resolves alias, constructs a `QueryDataSource` with optional `Filter` from the convenience flags, calls `queryDataSource methods (UUID id) query`, auto-paginates with `Notion.V1.Pagination.paginateAll`, and prints results. The `--filter-status VALUE` flag constructs `PropertyFilter "Status" (StatusCondition (StatusEquals VALUE))`. The `--filter PROP=VALUE` flag constructs `PropertyFilter PROP (SelectCondition (SelectEquals VALUE))`. Multiple filters are combined with `And`.
- `DSViews`: resolves alias, calls `listViews methods Nothing (Just (UUID id)) Nothing Nothing` to list views for the data source, and prints results.
- `DSSearch`: calls `search methods` with `SearchRequest { query = Just queryText, filter = Just dataSourceFilter, ... }`, parses results via `parseSearchResults`, and prints data source results.

`src/NotionCli/Commands/DataSource.hs` re-exports the public types and functions.

Wire into `Cli.hs` following the same pattern as Milestone 2: add `DataSource !DataSourceCommand` to `Command`, add parser entry, add handler dispatch.

Register all five new modules in `notion-cli.cabal`.

After these edits, run `cabal build`. Expected: clean compilation.

Acceptance: `notion-cli datasource get <id>` displays data source info with schema. `notion-cli datasource query <id>` lists pages from the data source. `notion-cli datasource query <id> --filter-status "Done"` filters by status. `notion-cli datasource views <id>` lists views. `notion-cli datasource search "meeting"` finds matching data sources. All commands support `--json` output.


### Milestone 4: Help topic and final validation

Add a help topic file `help/databases.md` that documents the new `database` and `datasource` commands, their subcommands, flags, and usage examples. This mirrors the existing `help/pages.md` pattern.

Perform end-to-end validation of all new commands against a live Notion workspace to ensure correct behavior.

Acceptance: `notion-cli help databases` displays the help topic. All commands from Milestones 2 and 3 work against a real workspace.


## Concrete Steps

All commands are run from the project root `/Users/shinzui/Keikaku/bokuno/notion-cli` unless otherwise stated.

**Milestone 1 — dependency upgrade:**

    cabal build

Expected: compilation succeeds after edits to `notion-cli.cabal`, `flake.nix`, `Page/Handler.hs`, and `Page/Print.hs`.

**Milestone 2 — database commands:**

    cabal build

Expected: compilation succeeds with five new modules. Then:

    cabal run notion-cli -- database get <known-database-id> --json

Expected: JSON output of the database object.

    cabal run notion-cli -- database datasources <known-database-id>

Expected: list of data source names and IDs.

**Milestone 3 — datasource commands:**

    cabal build

Expected: compilation succeeds with five additional new modules. Then:

    cabal run notion-cli -- datasource get <known-datasource-id>
    cabal run notion-cli -- datasource query <known-datasource-id>
    cabal run notion-cli -- datasource query <known-datasource-id> --filter-status "Done"
    cabal run notion-cli -- datasource views <known-datasource-id>
    cabal run notion-cli -- datasource search "meeting notes"

Expected: appropriate output for each.

**Milestone 4 — help and validation:**

    cabal run notion-cli -- help databases

Expected: displays the help topic content.


## Validation and Acceptance

The overall acceptance criteria are:

1. `cabal build` compiles cleanly with no errors.
2. Existing commands (`page get`, `page create`, `comment list`) continue to work unchanged.
3. `notion-cli database get <id>` and `notion-cli database get <id> --json` display database metadata.
4. `notion-cli database datasources <id>` lists data sources within a database.
5. `notion-cli datasource get <id>` displays data source schema and metadata.
6. `notion-cli datasource query <id>` lists pages from a data source.
7. `notion-cli datasource query <id> --filter-status "Done"` filters results.
8. `notion-cli datasource views <id>` lists views.
9. `notion-cli datasource search "query"` finds data sources matching the query.
10. `notion-cli help databases` displays the help topic.
11. All commands support alias resolution (e.g., `notion-cli database get my-tasks-db`).
12. All commands support `--json` flag where applicable.

To validate, use the alias system to create aliases for a test database and data source:

    notion-cli alias set test-db database <database-uuid> -d "Test database"
    notion-cli alias set test-ds data-source <datasource-uuid> -d "Test data source"

Then run all commands using both raw UUIDs and aliases to verify resolution.


## Idempotence and Recovery

All steps are safe to repeat. Editing files is idempotent — the same content written twice produces no change. `cabal build` is idempotent. If a build fails partway, fix the issue and re-run `cabal build`.

The dependency upgrade does not affect any persistent state. The new command modules are purely additive — no existing code is deleted, only modified to work with new types.

If the `flake.nix` input update causes nix build issues, the old commit hash can be restored to revert. The cabal dependency bound change only affects local builds and is easily reverted.


## Interfaces and Dependencies

The `notion-client` library (version 0.5.0.0) provides all API types and client methods. Key modules and types used by the new commands:

    Notion.V1.Methods:
        retrieveDatabase :: DatabaseID -> IO DatabaseObject
        retrieveDataSource :: DataSourceID -> IO DataSourceObject
        queryDataSource :: DataSourceID -> QueryDataSource -> IO (ListOf PageObject)
        listViews :: Maybe UUID -> Maybe UUID -> Maybe Text -> Maybe Natural -> IO (ListOf ViewObject)
        search :: SearchRequest -> IO (ListOf Value)

    Notion.V1.Databases:
        DatabaseObject (..)  — id, title, description, properties, dataSources, url, ...

    Notion.V1.DataSources:
        DataSourceObject (..)  — id, title, description, properties (Map Text PropertySchema), url, ...
        QueryDataSource (..)  — filter, sorts, startCursor, pageSize, inTrash, filterProperties

    Notion.V1.PropertyValue:
        PropertyValue (..)  — TitleValue, SelectValue, StatusValue, NumberValue, CheckboxValue, ...
        titleValue :: Vector RichText -> PropertyValue

    Notion.V1.Properties:
        PropertySchema (..)  — TitleSchema, SelectSchema, StatusSchema, ...

    Notion.V1.Filter:
        Filter (..)  — And, Or, PropertyFilter, TimestampFilter
        PropertyCondition (..)  — SelectCondition, StatusCondition, ...
        SelectCondition (..)  — SelectEquals, ...
        StatusCondition (..)  — StatusEquals, ...

    Notion.V1.Views:
        ViewObject (..)  — id, name, type_, dataSourceId, url, ...
        ViewType (..)  — TableView, BoardView, ...

    Notion.V1.Search:
        SearchRequest (..), _SearchRequest, dataSourceFilter
        SearchResult (..), parseSearchResults

    Notion.V1.Pagination:
        paginateAll :: (Maybe Text -> IO (ListOf a)) -> IO (Vector a)

    Notion.V1.RichText:
        RichText (..)  — plainText, href, annotations, type_, content

    Notion.V1.Common:
        UUID (..), Parent (..)

At the end of each milestone, these module-level interfaces must exist:

Milestone 2:

    In src/NotionCli/Commands/Database/Types.hs:
        data DatabaseCommand = DatabaseGet !DatabaseGetOpts | DatabaseListDataSources !DatabaseListDSOpts
        data DatabaseGetOpts = DatabaseGetOpts { databaseId :: !Text, outputFormat :: !OutputFormat }
        data DatabaseListDSOpts = DatabaseListDSOpts { databaseId :: !Text }

    In src/NotionCli/Commands/Database/Handler.hs:
        handleDatabaseCommand :: ResolvedConfig -> Methods -> DatabaseCommand -> IO ()

    In src/NotionCli/Commands/Database/Parser.hs:
        databaseCommandParser :: Parser DatabaseCommand

Milestone 3:

    In src/NotionCli/Commands/DataSource/Types.hs:
        data DataSourceCommand = DSGet !DSGetOpts | DSQuery !DSQueryOpts | DSViews !DSViewsOpts | DSSearch !DSSearchOpts
        data DSGetOpts = DSGetOpts { dataSourceId :: !Text, outputFormat :: !OutputFormat }
        data DSQueryOpts = DSQueryOpts { dataSourceId :: !Text, outputFormat :: !OutputFormat, filterStatus :: !(Maybe Text), filterSelect :: !(Map Text Text) }
        data DSViewsOpts = DSViewsOpts { dataSourceId :: !Text, jsonOutput :: !Bool }
        data DSSearchOpts = DSSearchOpts { queryText :: !Text, jsonOutput :: !Bool }

    In src/NotionCli/Commands/DataSource/Handler.hs:
        handleDataSourceCommand :: ResolvedConfig -> Methods -> DataSourceCommand -> IO ()

    In src/NotionCli/Commands/DataSource/Parser.hs:
        dataSourceCommandParser :: Parser DataSourceCommand
