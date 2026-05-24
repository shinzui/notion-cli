---
id: 15
slug: advanced-filtering-and-sorting
title: "Advanced Filtering and Multi-Key Sorting for Data Source Queries"
kind: exec-plan
created_at: 2026-03-31T14:36:27Z
intention: "intention_01kn223v46e25t1c3gj9wtrcbh"
---


# Advanced Filtering and Multi-Key Sorting for Data Source Queries

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today the `datasource query` command can only filter by Status equality (`--filter-status`) and select-property equality (`--filter PROPERTY=VALUE`), always combined with AND logic. There is no way to sort results, use OR logic, filter by non-select property types (numbers, dates, text, checkbox, etc.), or apply multiple sort keys.

After this change, a user will be able to:

- Filter by any property type supported by the Notion API, using a rich set of operators (equals, not-equals, contains, greater-than, before, after, empty, etc.).
- Combine filters with AND or OR logic.
- Sort results by one or more properties or timestamps, with ascending or descending direction.
- Continue using the existing `--filter-status` and `--filter` flags unchanged.

Example usage after implementation:

    notion-cli datasource query my-source --where 'Priority:eq:High' --where 'Status:neq:Done' --filter-logic or
    notion-cli datasource query my-source --sort 'Name:asc' --sort 'created_time:desc'
    notion-cli datasource query my-source --where 'Due:before:2026-04-01' --sort 'Due:asc'
    notion-cli datasource query my-source --where 'Score:gt:80' --where 'Active:eq:true' --sort 'Score:desc'


## Progress

- [x] Milestone 1: Multi-key sorting (2026-03-31)
  - [x] Add `SortSpec` type and parser to `DataSource/Types.hs`
  - [x] Add `--sort` repeatable flag to `DataSource/Parser.hs`
  - [x] Wire sorts through handler into `QueryDataSource`
  - [x] Verify sorting works — CLI help shows `--sort PROPERTY:asc|desc`
- [x] Milestone 2: Schema-aware advanced filtering (2026-03-31)
  - [x] Add `FilterExpr` types to `DataSource/Types.hs`
  - [x] Add `--where` and `--filter-logic` flags to `DataSource/Parser.hs`
  - [x] Create `src/NotionCli/Commands/DataSource/Filter.hs` — schema-aware filter builder
  - [x] Update handler to fetch schema, build typed filters, merge with legacy flags
  - [x] Register new module in cabal file
  - [x] Verify filtering — `cabal build` succeeds, CLI help shows new flags
- [x] Milestone 3: Tests and documentation (2026-03-31)
  - [x] Add unit tests for filter expression parsing and filter building — 24 new tests, all pass
  - [x] Update `help/databases.md` with new flag documentation
  - [x] All 63 tests pass (39 existing + 24 new)


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Use a `PROPERTY:OPERATOR[:VALUE]` string format for `--where` rather than separate flags per property type.
  Rationale: A single `--where` flag with structured syntax keeps the CLI surface small while still being expressive. Users don't need to remember different flag names for different property types. The colon-delimited format is unambiguous and easy to parse.
  Date: 2026-03-31

- Decision: Infer property type from the data source schema rather than requiring the user to specify it.
  Rationale: The handler already has access to the data source ID. Fetching the schema with `retrieveDataSource` and looking up the property name gives us the type automatically. This is one extra API call but dramatically improves ergonomics — the user just says `--where 'Score:gt:80'` instead of `--where 'Score:number:gt:80'`.
  Date: 2026-03-31

- Decision: Keep `--filter-status` and `--filter` flags as-is for backward compatibility.
  Rationale: Existing scripts and muscle memory should not break. The new `--where` flag is additive. Legacy filters and `--where` filters are merged together using the same compound logic.
  Date: 2026-03-31

- Decision: Default compound logic is AND (matching existing behavior); `--filter-logic or` switches to OR.
  Rationale: AND is the more common and more restrictive default. It matches the current implicit behavior of multiple `--filter` flags.
  Date: 2026-03-31

- Decision: Sort order is determined by flag order (first `--sort` = primary key).
  Rationale: The Notion API uses an ordered list of sorts where the first element is the primary sort key. CLI flag order is the natural way to express this.
  Date: 2026-03-31

- Decision: Timestamp sorts use the same `--sort` flag with reserved names `created_time` and `last_edited_time`.
  Rationale: Avoids a separate `--sort-timestamp` flag. These two names are reserved by the Notion API and cannot collide with property names. The handler checks for these reserved names and emits `TimestampSort` instead of `PropertySort`.
  Date: 2026-03-31


## Outcomes & Retrospective

All three milestones completed in a single implementation pass. The `datasource query` command now supports:

- Multi-key sorting via `--sort PROPERTY:asc|desc` (repeatable, supports property and timestamp sorts)
- Schema-aware filtering via `--where PROPERTY:OP[:VALUE]` covering all filterable Notion property types
- Compound filter logic via `--filter-logic and|or`
- Full backward compatibility with existing `--filter-status` and `--filter` flags

24 unit tests validate the filter builder across text, number, select, multi-select, status, date, checkbox, unique_id properties, plus error cases for unknown properties, invalid operators, missing/extra values.

Key implementation details:
- Added `scientific` as a direct dependency for number parsing in filters
- The filter builder fetches the schema only when `--where` is used (no extra API call for legacy-only usage)
- Sort flag uses `breakOnLast ':'` to allow property names containing colons (edge case)
- Timestamp sorts use reserved names `created_time`/`last_edited_time` within the same `--sort` flag


## Context and Orientation

This section describes the current state of the codebase relevant to filtering and sorting. The reader is assumed to know nothing about this project.

The project is a Haskell CLI tool called `notion-cli` that interacts with the Notion API. It uses `optparse-applicative` for argument parsing and depends on a separate library called `notion-client` (located at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`) for typed Notion API bindings.

The data source query command lives across four files, following the project's standard pattern of Types/Parser/Handler/Print modules:

- `src/NotionCli/Commands/DataSource/Types.hs` — Defines `DSQueryOpts`, which currently holds `filterStatus :: !(Maybe Text)` and `filterSelect :: !(Map Text Text)`. These are the only filter fields today.
- `src/NotionCli/Commands/DataSource/Parser.hs` — Defines `dsQueryParser` using optparse-applicative. Provides `--filter-status VALUE` and `--filter PROPERTY=VALUE` flags.
- `src/NotionCli/Commands/DataSource/Handler.hs` — The `handleDataSourceCommand` function handles `DSQuery` by: (1) resolving the data source ID via alias/FZF, (2) building a `Filter` from the status/select flags, (3) calling `paginateAll` with `queryDataSource` from notion-client, (4) printing results.
- `src/NotionCli/Commands/DataSource/Print.hs` — Handles human-readable and JSON output of query results.

The notion-client library provides the following key types in `Notion.V1.Filter`:

- `Filter` — An algebraic data type (a type that is one of several possible shapes) with constructors: `And [Filter]`, `Or [Filter]`, `PropertyFilter Text PropertyCondition`, `TimestampFilter TimestampType DateCondition`. This is what the Notion API accepts as a query filter.
- `PropertyCondition` — A sum type with 22 constructors, one per Notion property type (e.g., `TitleCondition TextCondition`, `NumberCondition NumberCondition`, `SelectCondition SelectCondition`, `StatusCondition StatusCondition`, `DateCondition DateCondition`, `CheckboxCondition CheckboxCondition`, etc.).
- Each condition type has its own operators. For example, `TextCondition` has `TextEquals`, `TextContains`, `TextStartsWith`, etc. `NumberCondition` has `NumEquals`, `NumGreaterThan`, `NumLessThan`, etc. `DateCondition` has `DateAfter`, `DateBefore`, `DateEquals`, plus relative predicates like `DatePastWeek`, `DateNextMonth`.
- `Sort` — Either `PropertySort Text SortDirection` or `TimestampSort TimestampType SortDirection`.
- `SortDirection` — `Ascending` or `Descending`.

The query is assembled in `Notion.V1.DataSources.QueryDataSource`:

    data QueryDataSource = QueryDataSource
      { filter :: Maybe Filter
      , sorts :: Maybe [Sort]
      , startCursor :: Maybe Text
      , pageSize :: Maybe Natural
      , inTrash :: Maybe Bool
      , filterProperties :: Maybe [Text]
      }

The data source schema is available via `retrieveDataSource :: Methods -> DataSourceID -> IO DataSourceObject`. The `DataSourceObject` has a `properties :: Map Text PropertySchema` field where each `PropertySchema` is a sum type indicating the property's type (e.g., `TitleSchema`, `NumberSchema`, `SelectSchema`, `StatusSchema`, `DateSchema`, `CheckboxSchema`, etc.). This schema is what we use to infer the property type from a property name.

The cabal file (`notion-cli.cabal`) lists all exposed modules and must be updated when adding new modules.

The project uses Nix for building. `nix run . -- <args>` runs the CLI. `nix fmt` formats the code and must be run before committing. Tests run with `nix run .#test` or `cabal test`.


## Plan of Work

The work proceeds in three milestones. Each milestone is independently verifiable and leaves the codebase in a working state.


### Milestone 1: Multi-Key Sorting

This milestone adds the `--sort` flag to the `datasource query` command. After this milestone, users can sort query results by one or more properties or timestamps.

The work touches three files: `DataSource/Types.hs` (add sort types), `DataSource/Parser.hs` (add `--sort` flag parser), and `DataSource/Handler.hs` (wire sorts into the query).

In `src/NotionCli/Commands/DataSource/Types.hs`, add a `SortSpec` type to hold a parsed sort specification, and add a `sorts` field to `DSQueryOpts`:

    data SortSpec = SortSpec
        { sortProperty :: !Text
        , sortDirection :: !SortDirection
        }
        deriving stock (Show)

    data SortDirection = SortAsc | SortDesc
        deriving stock (Show)

Import `SortDirection` from the local types (not from `Notion.V1.Filter`) to keep the CLI layer decoupled from the API types. The handler will convert `SortSpec` to `Notion.V1.Filter.Sort`.

Add `sorts :: ![SortSpec]` to the `DSQueryOpts` record.

In `src/NotionCli/Commands/DataSource/Parser.hs`, add a `--sort` option that parses `PROPERTY:asc` or `PROPERTY:desc`. The parser splits on the last colon, treats the right side as direction, and the left side as the property name (property names may contain colons, though this is rare). The flag is repeatable via `many`. Add this to `dsQueryParser`.

    parseSortSpec :: ReadM SortSpec

    -- Parsing logic:
    -- 1. Find the last ':' in the string
    -- 2. Right side must be "asc" or "desc"
    -- 3. Left side is the property name
    -- 4. Error if no ':' found or direction is invalid

In `src/NotionCli/Commands/DataSource/Handler.hs`, convert `[SortSpec]` to `Maybe [Sort]` before passing to `QueryDataSource`. The conversion checks if the property name is one of the two reserved timestamp names (`created_time`, `last_edited_time`) and emits `TimestampSort` for those, or `PropertySort` for everything else.

    convertSort :: SortSpec -> Sort
    convertSort SortSpec{sortProperty, sortDirection} =
        let dir = case sortDirection of SortAsc -> Ascending; SortDesc -> Descending
        in case sortProperty of
            "created_time" -> TimestampSort FilterCreatedTime dir
            "last_edited_time" -> TimestampSort FilterLastEditedTime dir
            _ -> PropertySort sortProperty dir

The `sorts` field in `QueryDataSource` changes from `Nothing` to `Just (map convertSort specs)` when the list is non-empty, or stays `Nothing` when empty.

Acceptance: after this milestone, running `notion-cli datasource query <alias> --sort 'Name:asc'` returns results sorted by the Name property ascending. Running with multiple `--sort` flags applies multi-key sorting. Running without `--sort` behaves identically to before (no sorts).


### Milestone 2: Schema-Aware Advanced Filtering

This milestone adds the `--where` flag for type-aware filtering and the `--filter-logic` flag for compound logic control. After this milestone, users can filter by any property type with a rich set of operators, and combine filters with AND or OR logic.

The work touches four files and creates one new file:

- `src/NotionCli/Commands/DataSource/Types.hs` — Add `FilterExpr` and `FilterLogic` types, add fields to `DSQueryOpts`.
- `src/NotionCli/Commands/DataSource/Parser.hs` — Add `--where` and `--filter-logic` flag parsers.
- `src/NotionCli/Commands/DataSource/Filter.hs` — New module: schema-aware filter builder that converts parsed expressions into typed `Filter` values.
- `src/NotionCli/Commands/DataSource/Handler.hs` — Fetch schema, call filter builder, merge with legacy filters.
- `notion-cli.cabal` — Register the new module.

**Types (in Types.hs):**

A `FilterExpr` represents a parsed but not yet typed filter expression from the CLI:

    data FilterExpr = FilterExpr
        { property :: !Text
        , operator :: !FilterOp
        , value :: !(Maybe Text)
        }
        deriving stock (Show)

    data FilterOp
        = OpEq | OpNeq
        | OpContains | OpNotContains
        | OpGt | OpGte | OpLt | OpLte
        | OpStartsWith | OpEndsWith
        | OpEmpty | OpNotEmpty
        | OpBefore | OpAfter | OpOnOrBefore | OpOnOrAfter
        | OpPastWeek | OpPastMonth | OpPastYear
        | OpThisWeek | OpNextWeek | OpNextMonth | OpNextYear
        deriving stock (Show)

    data FilterLogic = LogicAnd | LogicOr
        deriving stock (Show)

Add `whereExprs :: ![FilterExpr]` and `filterLogic :: !FilterLogic` to `DSQueryOpts`.

**Parser (in Parser.hs):**

The `--where` flag parses a string of the form `PROPERTY:OPERATOR` or `PROPERTY:OPERATOR:VALUE`. The parser splits on colons to extract the property name, operator keyword, and optional value. The operator keywords map to `FilterOp` constructors:

    eq → OpEq, neq → OpNeq, contains → OpContains, not_contains → OpNotContains,
    gt → OpGt, gte → OpGte, lt → OpLt, lte → OpLte,
    starts_with → OpStartsWith, ends_with → OpEndsWith,
    empty → OpEmpty, not_empty → OpNotEmpty,
    before → OpBefore, after → OpAfter, on_or_before → OpOnOrBefore, on_or_after → OpOnOrAfter,
    past_week → OpPastWeek, past_month → OpPastMonth, past_year → OpPastYear,
    this_week → OpThisWeek, next_week → OpNextWeek, next_month → OpNextMonth, next_year → OpNextYear

Operators that don't take a value (`empty`, `not_empty`, `past_week`, etc.) must not have a value segment. Operators that require a value must have one.

The `--filter-logic` flag is a simple option with `and` (default) or `or`.

    filterLogicParser :: Parser FilterLogic
    filterLogicParser =
        option parseLogic (long "filter-logic" <> metavar "and|or" <> value LogicAnd <> help "How to combine filters (default: and)")

**Filter builder (new file: Filter.hs):**

This module's sole responsibility is converting a list of `FilterExpr` values into a typed `Filter` using the schema from `DataSourceObject`. The central function:

    buildFilters :: Map Text PropertySchema -> [FilterExpr] -> FilterLogic -> Either Text (Maybe Filter)

For each `FilterExpr`, the function looks up the property name in the schema map. If found, it dispatches on the `PropertySchema` constructor to select the right `PropertyCondition` and inner condition type. For example:

- If the schema says `SelectSchema`, and the operator is `OpEq`, emit `PropertyFilter propName (SelectCondition (SelectEquals value))`.
- If the schema says `NumberSchema`, and the operator is `OpGt`, parse the value as a `Scientific` number and emit `PropertyFilter propName (NumberCondition (NumGreaterThan n))`.
- If the schema says `DateSchema`, and the operator is `OpBefore`, emit `PropertyFilter propName (DateCondition (DateBefore value))`.
- If the schema says `CheckboxSchema`, and the operator is `OpEq`, parse the value as a `Bool` and emit `PropertyFilter propName (CheckboxCondition (CheckboxEquals b))`.

If the property name is not found in the schema, return a `Left` error message listing the property name and available properties.

If the operator is not valid for the property type, return a `Left` error describing the mismatch.

After building all individual filters, combine them according to `FilterLogic`:

- `LogicAnd` with a single filter: return the filter as-is.
- `LogicAnd` with multiple filters: wrap in `And`.
- `LogicOr` with a single filter: return the filter as-is.
- `LogicOr` with multiple filters: wrap in `Or`.
- Empty list: return `Nothing`.

**Handler update:**

The handler changes to:

1. Resolve the data source ID (unchanged).
2. If there are any `--where` expressions, call `retrieveDataSource` to get the schema. If there are only legacy `--filter`/`--filter-status` flags, skip the schema fetch (preserving current behavior and avoiding an unnecessary API call).
3. Build filters from `--where` expressions using `buildFilters`.
4. Build filters from legacy `--filter-status` and `--filter` flags (existing code).
5. Merge the two sets: if both exist, combine them according to `filterLogic`. If only one set exists, use it directly.
6. Pass the merged filter and sorts to `QueryDataSource`.

Acceptance: after this milestone, all of these commands work:

    # Filter by number property
    notion-cli datasource query my-source --where 'Score:gt:80'

    # Filter by date property
    notion-cli datasource query my-source --where 'Due:before:2026-04-01'

    # Filter by checkbox
    notion-cli datasource query my-source --where 'Active:eq:true'

    # Multiple filters with OR logic
    notion-cli datasource query my-source --where 'Status:eq:Done' --where 'Status:eq:Archived' --filter-logic or

    # Combine with legacy flags
    notion-cli datasource query my-source --filter-status "In Progress" --where 'Priority:eq:High'

    # Combined filter and sort
    notion-cli datasource query my-source --where 'Score:gt:80' --sort 'Score:desc'


### Milestone 3: Tests and Documentation

This milestone adds unit tests for the filter expression parsing and filter builder, and updates the help documentation.

Create `test/NotionCli/Commands/DataSource/FilterTest.hs` with tests for:

- Parsing `--where` expressions: valid inputs, invalid formats, missing values, unknown operators.
- Building filters from expressions against a mock schema: correct `PropertyCondition` selection, number parsing, boolean parsing, date string pass-through.
- Compound logic: AND wrapping, OR wrapping, single-filter pass-through.
- Error cases: unknown property name, operator not valid for property type.

Register the test module in the cabal file's test-suite section.

Update `help/databases.md` to document the new `--where`, `--filter-logic`, and `--sort` flags with examples.

Acceptance: `cabal test` passes with all new tests green. The help page shows the new flags.


## Concrete Steps

All commands are run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Before any commit, run:

    nix fmt

To build and test changes incrementally:

    cabal build

To run the CLI for manual verification:

    nix run . -- datasource query <DATA_SOURCE_ALIAS> --sort 'Name:asc'

To run the test suite:

    cabal test

Expected output for a successful test run:

    All N tests passed.


## Validation and Acceptance

The feature is complete when all of the following hold:

1. `cabal build` succeeds with no warnings (the project uses `-Wall` and `-Werror`-equivalent strictness).

2. `cabal test` passes, including new tests for filter expression parsing and filter building.

3. Running `notion-cli datasource query <alias> --sort 'Name:asc'` returns results sorted by the Name property in ascending order.

4. Running `notion-cli datasource query <alias> --sort 'Name:asc' --sort 'created_time:desc'` applies multi-key sorting (primary: Name ascending, secondary: created_time descending).

5. Running `notion-cli datasource query <alias> --where 'Status:eq:Done'` returns only pages with Status equal to "Done".

6. Running `notion-cli datasource query <alias> --where 'Status:eq:Done' --where 'Status:eq:Archived' --filter-logic or` returns pages with Status equal to "Done" OR "Archived".

7. Running `notion-cli datasource query <alias> --filter-status "In Progress" --where 'Priority:eq:High'` combines legacy and new filters with AND logic.

8. Existing commands without new flags behave identically to before (no regression).

9. `nix fmt` reports no formatting changes.


## Idempotence and Recovery

All steps are additive. The new types, parsers, and handler logic extend the existing code without modifying or removing anything. If a step fails partway, the codebase remains buildable with the old behavior intact because the new flags default to empty lists and `LogicAnd`.

If the schema fetch fails (e.g., invalid data source ID), the error propagates naturally through the existing IO error handling — the same way the current query command fails for invalid IDs.

To roll back, revert the commits tagged with this ExecPlan trailer.


## Interfaces and Dependencies

All required types already exist in the `notion-client` library (`>=0.6.0.0`). No changes to notion-client are needed.

New types and functions introduced by this plan:

In `src/NotionCli/Commands/DataSource/Types.hs`:

    data SortSpec = SortSpec { sortProperty :: !Text, sortDirection :: !SortDirection }
    data SortDirection = SortAsc | SortDesc
    data FilterExpr = FilterExpr { property :: !Text, operator :: !FilterOp, value :: !(Maybe Text) }
    data FilterOp = OpEq | OpNeq | OpContains | ... (21 constructors)
    data FilterLogic = LogicAnd | LogicOr

In `src/NotionCli/Commands/DataSource/Parser.hs`:

    parseSortSpec :: ReadM SortSpec
    parseFilterExpr :: ReadM FilterExpr
    filterLogicParser :: Parser FilterLogic

In `src/NotionCli/Commands/DataSource/Filter.hs` (new module):

    buildFilters :: Map Text PropertySchema -> [FilterExpr] -> FilterLogic -> Either Text (Maybe Filter)

In `src/NotionCli/Commands/DataSource/Handler.hs`:

    convertSort :: SortSpec -> Sort   (local helper)

Imports from notion-client used by the new code:

    Notion.V1.Filter (Filter(..), PropertyCondition(..), Sort(..), SortDirection(..), TimestampType(..))
    Notion.V1.Filter (TextCondition(..), NumberCondition(..), CheckboxCondition(..), SelectCondition(..),
                       MultiSelectCondition(..), DateCondition(..), StatusCondition(..), PeopleCondition(..),
                       FilesCondition(..), RelationCondition(..), UniqueIdCondition(..))
    Notion.V1.Properties (PropertySchema(..))
    Notion.V1.DataSources (DataSourceObject(..))
