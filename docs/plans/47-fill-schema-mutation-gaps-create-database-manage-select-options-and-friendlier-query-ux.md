---
id: 47
slug: fill-schema-mutation-gaps-create-database-manage-select-options-and-friendlier-query-ux
title: "Fill schema-mutation gaps: create database, manage select options, and friendlier query UX"
kind: exec-plan
created_at: 2026-06-15T20:21:54Z
intention: "intention_01kv6fbr3fe9ssfq35p5ew23xq"
---

# Fill schema-mutation gaps: create database, manage select options, and friendlier query UX

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

Today `ntn` can read and query Notion databases and mutate a *few* aspects of an
existing data source's schema, but it cannot create a database, cannot manage the
options of an existing `select`/`multi_select`/`status` property, and has two rough
edges in the query/set UX. This plan closes four concrete gaps that block an
end-to-end "create a tracking database and populate it" workflow entirely from the CLI.

After this change a user can:

1. **Create a database as a subpage of a page** — `ntn database create --page PARENT --title "Reconciliation Tasks" --prop "Status:select" ...` — and get back the new database ID and data-source ID. No external tool required.
2. **Add, rename, or recolor options on an existing `select`/`multi_select`/`status` property** — `ntn datasource add-option DS --prop Chapter --option "Austin TX"` — without destroying and recreating the property (which currently loses all existing cell values).
3. **Set a page's select value and have the option auto-created** when it does not yet exist — `ntn page set PAGE --prop "Chapter=Austin TX" --create-missing-options` — matching what the raw Notion API already does on a page update.
4. **Pass a database alias or ID to `datasource query`** and have a single-source database transparently resolve to its sole data source, instead of being rejected; and get a **helpful error that lists the valid operators** when `--where` is given an unknown operator.

### Why now — the motivating session

This plan was written immediately after a real session that built a "Reconciliation
Tasks" database under a Notion page and populated it from CSV data. Every one of the
four gaps above was hit in sequence and each forced a workaround:

- **Gap 1** forced the database itself to be created with a *different* tool (the
  claude.ai Notion MCP) because `ntn` has no create command at all.
- **Gap 2** forced a destructive `remove-prop` + `add-prop` to get a `Chapter` select
  with the right options (safe only because the column had no data yet).
- **Gap 3** forced querying by raw data-source UUID because the `reconciliation-tasks`
  *database* alias was rejected: `Error: Alias 'reconciliation-tasks' points to a database, but a data-source was expected.`
- **Gap 4** produced `option --where: Unknown filter operator 'equals'` and
  `'is_not_empty'` with no hint that the correct tokens are `eq` and `not_empty`.


## Progress

Use a checklist to summarize granular steps. Every stopping point must be documented here,
even if it requires splitting a partially completed task into two ("done" vs. "remaining").
This section must always reflect the actual current state of the work.

- [x] **M0 — Confirm notion-client capabilities.** (2026-06-16) Both calls already exist in the `Methods` record (`Notion.V1`, notion-client `src/Notion/V1.hs`): `createDatabase :: CreateDatabase -> IO DatabaseObject` (line 168) and `updateDataSource :: DataSourceID -> UpdateDataSource -> IO DataSourceObject` (line 176). No binding extension or raw REST needed. See Surprises & Discoveries for the exact types.
- [x] **M1 — `ntn database create`.** (2026-06-16) Added `DatabaseCreate !DatabaseCreateOpts` to the `database` group. `--page PARENT --title T [--prop NAME:TYPE[:OPTS]]... [--title-prop NAME] [--alias K | --auto-alias] [--json]`. A title property (default name `Name`) is auto-injected unless a `--prop ...:title` is supplied. Prints database ID + data-source ID(s) and optionally creates a `database` alias. Reuses `buildPropertySchema`/`plainTextRichText`. Compiles clean.
- [x] **M2 — Select-option management + non-destructive editing.** (2026-06-16)
  - [x] `ntn datasource add-option DS --prop NAME --option VALUE[:color]` (repeatable) — appends options to an existing `select`/`multi_select`/`status` property. Dedupes by name (idempotent); errors if the prop is missing or not an option-bearing type.
  - [x] Reject option names that contain a comma with a clear error (`parseSelectOption` in `SchemaParse.hs`). Validation lives at the single-`--option` boundary; see Decision Log for why `--options` (comma-separated) cannot.
  - [x] `ntn page set ... --create-missing-options` flag threaded through `handleAssignment`/`parseAndResolve`/`parsePropertyValue`; unknown select/multi_select/status values pass through (Notion auto-creates on update). Default behavior unchanged.
- [x] **M3 — Accept a database alias/ID in `datasource query`.** (2026-06-16) Added a `resolveDataSourceObject` helper that resolves with `allowedTypes = [DataSourceResource, DatabaseResource]` and routes through `retrieveDataSourceSmart`, returning the full `DataSourceObject` (id + schema reused, no double fetch). Applied to `get`, `query`, `views`, `add-prop`, `add-option`, `remove-prop`, `rename-prop`. Multi-source disambiguation error preserved.
- [x] **M4 — Operator-listing `--where` errors.** (2026-06-16) Refactored `parseOp` onto a single-source `operatorTable`; `unknownOperatorError` appends the sorted token list (`Unknown filter operator 'equals'. Valid operators: after, before, ..., eq, ...`). Per-type scoping deferred (schema isn't known at parse time); `Filter.hs` already gives per-type errors at build time and `docs/filtering.md` documents the per-type table. Pure core extracted as `parseFilterExprString` for tests.
- [x] Update `docs/` help topics for the new commands and flags. (2026-06-16) `help/databases.md` (database create, datasource add-option, db-alias acceptance, operator-token note), `help/pages.md` (`--create-missing-options`), `help/filtering.md` (unknown-token error). These are the embedded `ntn help <topic>` sources.
- [x] Update the bundled agent command catalog so agents know the new commands/flags exist. (2026-06-16) `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` — the embedded `ntn agent assist` prompt — now lists `database create`, `datasource add-option`, the db-alias acceptance on `get`/`query`, and `page set --create-missing-options`.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence.

- **`retrieveDataSourceSmart` already auto-resolves single-source databases, but the alias type-guard rejects database aliases *before* it runs.** `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` `retrieveDataSourceSmart` (≈lines 276–309) falls back via `retrieveDatabase` and, for a database with exactly one data source, returns that data source. However `datasource query` passes the alias through `NotionCli.Alias.Resolve` with an `allowedTypes` list that does not include `database`, so resolution fails early with `points to a database, but a data-source was expected` (`notion-cli-core/.../Alias/Resolve.hs` ≈lines 54–66). The fix for Gap 3 is therefore mostly *plumbing* — widen the allowed types and route through the existing smart resolver — not new resolution logic.
- **The comma-split in `add-prop` is not actually wrong for Notion**, because **Notion itself forbids commas in `select`/`multi_select`/`status` option names** (the REST API returns `validation_error: Invalid select option, commas not allowed`). So `--options "a,b"` can never legitimately need an escaped comma. The real defect is the *missing validation*: a user who types `--options "Marin County, CA"` silently gets two bogus options (`Marin County`, `CA`) instead of an error. M2 should add that validation.

- **M0 spike result: both API calls already exist in the plan-42 `Methods` record — no binding work needed.** `Notion.V1.createDatabase :: CreateDatabase -> IO DatabaseObject` and `Notion.V1.updateDataSource :: DataSourceID -> UpdateDataSource -> IO DataSourceObject`. Key types (notion-client):
  - `CreateDatabase { parent :: Parent, title :: Vector RichText, initialDataSource :: Maybe InitialDataSource, icon, cover, description, isInline }` (`src/Notion/V1/Databases.hs` ≈109). The 2025-09-03 schema goes in `initialDataSource`, not a top-level `properties`.
  - `newtype InitialDataSource { properties :: Map Text PropertySchema }`.
  - `UpdateDataSource { title, icon, properties :: Maybe (Map Text (Maybe PropertySchema)), inTrash, parent }` (`src/Notion/V1/DataSources.hs` ≈108) — already used by `add-prop`/`remove-prop`/`rename-prop`. To add options we re-PATCH the whole `SelectSchema`/`StatusSchema`/`MultiSelectSchema` with the appended option list.
  - `SelectOption { id :: Maybe Text, name :: Text, color :: Maybe SelectColor }` (note: the option color type is `SelectColor`, *not* `Notion.V1.Common.Color`). `SelectColor` values: `DefaultColor, Gray, Brown, Orange, Yellow, Green, Blue, Purple, Pink, Red`.
- **`DataSourceObject.id` gives the resolved data-source UUID.** For M3, `retrieveDataSourceSmart` returns a full `DataSourceObject`; its `id :: DataSourceID` (= `UUID`) is the concrete data source to query, so a database alias can be turned into a queryable id by one smart-retrieve.

(Append further findings during implementation.)


## Decision Log

Record every decision made while working on the plan.

- Decision: Scope this plan to all four gaps observed in the motivating session rather than splitting them into separate plans.
  Rationale: They are small, share the same command groups (`database`, `datasource`, `page`), and were discovered together as one workflow's worth of friction; one plan keeps the context in one place.
  Date: 2026-06-15

- Decision: Implement option management as an additive `add-option` subcommand (plus a `--create-missing-options` flag on `page set`) rather than a destructive `remove-prop`+`add-prop` recreate.
  Rationale: Recreating a property drops every existing cell value. The session only got away with the recreate because the column was empty; the general case must preserve data.
  Date: 2026-06-15

- Decision: For Gap 3, reuse the existing `retrieveDataSourceSmart` fallback instead of writing new resolution logic.
  Rationale: The capability already exists (see Surprises); only the alias `allowedTypes` guard needs to admit `database`.
  Date: 2026-06-15

- Decision: Enforce the "no commas in option names" rule at the single-`--option` boundary (`parseSelectOption`), not inside `parseSelectOptions` (the comma-separated `--options`/create `--prop ...:opts` parser).
  Rationale: For `--options "a,b"` the comma *is* the separator, so a literal comma in a name is unexpressible and a post-split piece can never contain one — validation there would be dead code. The only place a whole option name is taken as one unit (and therefore where `"Marin County, CA"` is detectable as a single mistaken name) is `add-option`'s repeatable `--option`. `parseSelectOption` is also where `:color` parsing lives. The plan's M2 acceptance test (`add-option ... --option "Marin County, CA"` → comma error) is satisfied exactly.
  Date: 2026-06-16

- Decision: Apply the database-alias widening to *all* `datasource` subcommands that take a data-source argument (`get`, `query`, `views`, `add-prop`, `add-option`, `remove-prop`, `rename-prop`) via one shared `resolveDataSourceObject` helper, not just `query`.
  Rationale: Every one of these benefits from accepting a single-source database alias/ID, and a single helper removes per-command resolution drift. The helper returns the resolved `DataSourceObject`, so `remove-prop`/`rename-prop`/`query --where` reuse its `properties` instead of issuing a second `retrieveDataSource` — a net simplification, not just an addition. `search` takes a free-text query (no data-source arg) and is untouched.
  Date: 2026-06-16

- Decision: `database create` injects a title property named `Name` (overridable via `--title-prop`) unless the user supplies a `--prop ...:title`.
  Rationale: Notion requires exactly one title property in a data source; a created database with none is invalid. Defaulting to `Name` matches Notion's own default and the plan's stated outcome ("get a `Name`/title property").
  Date: 2026-06-16


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original purpose.

**Completion (2026-06-16).** All four gaps from the motivating session are closed and the end-to-end "create a tracking database and populate it" workflow now runs entirely from `ntn`:

- **Gap 1 (M1):** `ntn database create --page P --title T [--prop NAME:TYPE[:OPTS]]...` creates a database as a subpage and prints the database + data-source IDs. A `Name` title property is auto-injected (overridable). No external tool needed.
- **Gap 2 (M2):** `ntn datasource add-option DS --prop NAME --option VALUE[:color]` appends options non-destructively (deduped, idempotent); `parseSelectOption` rejects commas in a name; `ntn page set --create-missing-options` lets Notion auto-create an unknown option on update.
- **Gap 3 (M3):** a shared `resolveDataSourceObject` helper widens alias resolution to accept `database` aliases/IDs and routes through `retrieveDataSourceSmart`, applied to `get`/`query`/`views`/`add-prop`/`add-option`/`remove-prop`/`rename-prop`. The refactor also removed redundant second retrieves in `query --where`/`remove-prop`/`rename-prop`.
- **Gap 4 (M4):** `parseOp` now sources from one `operatorTable`; unknown tokens yield `Unknown filter operator '<op>'. Valid operators: ...` with the full sorted list.

**Surprises that shaped the work:**
- M0 was a no-op spike: `createDatabase` and `updateDataSource` already existed in the plan-42 `Methods` record, so no binding or raw-REST work was required.
- The "comma validation in `parseSelectOptions`" item in the plan was not literally achievable — for the comma-separated `--options` flag the comma *is* the separator, so a post-split piece can never contain one. The actionable validation lives instead at the single-`--option` boundary (`parseSelectOption`), which is exactly where the motivating-session mistake (`"Marin County, CA"`) is expressible. Recorded in the Decision Log.

**Validation:** `cabal build all` and `cabal test all` are green (162 notion-cli tests, +18 new covering operator-error text, `parseSelectOption` comma/color, and the `--create-missing-options` branch). Offline smoke checks confirmed the new `--help` output and the parse-time operator error listing `eq`. The two write-path commands that need a live workspace (`database create`, `datasource add-option`) and the `--create-missing-options` round trip were not exercised against the real Notion API in this session — they should be smoke-tested per the "Manual end-to-end smoke" block before relying on them in anger.

**Lessons:** Returning the full `DataSourceObject` from the shared resolver (rather than just an ID) turned the M3 plumbing into a net simplification — three handlers dropped a redundant retrieve. Threading a single `Bool` (`createMissing`) through the existing `handleAssignment`/`parseAndResolve`/`parsePropertyValue` chain kept the default behavior byte-for-byte identical, which the new unit tests pin down.


## Context and Orientation

The repository at the root is the `ntn` Notion CLI, split (per `docs/plans/32-split-into-core-and-cli-packages.md`) into two packages:

- **`notion-cli-core`** — library: alias resolution, config, markdown parsing. Source under `notion-cli-core/src/NotionCli/`.
- **`notion-cli-exe`** — library + executable: optparse-applicative command parsers, handlers, dispatch. Source under `notion-cli-exe/src/NotionCli/`.

The optparse-applicative command tree root is `commandsParser` in `notion-cli-exe/src/NotionCli/Cli.hs` (≈line 80). Each command group lives under `notion-cli-exe/src/NotionCli/Commands/<Group>/` with sibling `Types.hs`, `Parser.hs`, and `Handler.hs` modules.

Terms used in this plan:

- **Database** — a Notion container that owns one or more **data sources** (the 2025-09-03 API model). A data source holds the schema (properties) and the rows (pages).
- **Property / schema** — a column definition on a data source (e.g. a `select` named `Chapter`).
- **Option** — one of the allowed values of a `select`/`multi_select`/`status` property.

Current state of the relevant code (verified against the working tree):

- **No create command exists.** `notion-cli-exe/src/NotionCli/Commands/Database/Parser.hs` (`databaseCommandParser`, ≈lines 10–15) wires only `get` and `datasources`. `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs` (`DataSourceCommand`, ≈lines 22–30) has only `DSGet`, `DSQuery`, `DSViews`, `DSSearch`, `DSAddProp`, `DSRemoveProp`, `DSRenameProp` — no `create`, no `update-prop`, no `add-option`.
- **Option parsing for `add-prop`** lives in `notion-cli-exe/src/NotionCli/Commands/DataSource/SchemaParse.hs`, function `parseSelectOptions` (≈lines 102–109): `Vector.fromList [ SelectOption{..} | opt <- Text.splitOn "," raw, not (Text.null (Text.strip opt)) ]`. The `--options` flag is defined in `Commands/DataSource/Parser.hs` (≈line 161).
- **`page set` select/status validation** is in `notion-cli-exe/src/NotionCli/Commands/Page/PropertyParse.hs`, `parsePropertyValue` (≈lines 32–110). The `SelectSchema` branch (≈lines 42–46) and `StatusSchema` branch (≈lines 54–58) reject unknown values with `Invalid select value: <V>. Valid options: <...>`.
- **`--where` operator parsing** is `parseOp` in `notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs` (≈lines 86–111); unknown operators fail at ≈line 79 with `Unknown filter operator '<op>'`. Supported tokens: `eq, neq, contains, not_contains, gt, gte, lt, lte, starts_with, ends_with, empty, not_empty, before, after, on_or_before, on_or_after, past_week, past_month, past_year, this_week, next_week, next_month, next_year`. Per-type validity lives in `Commands/DataSource/Filter.hs` (≈lines 47–127): `select`/`status` accept `eq, neq, empty, not_empty`.
- **Smart data-source resolution** is `retrieveDataSourceSmart` in `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` (≈lines 276–309). The alias type-guard that blocks database aliases is in `notion-cli-core/src/NotionCli/Alias/Resolve.hs` (≈lines 54–66).
- The notion-client effectful wrapper (the `methods` record with `retrieveDatabase`, `retrieveDataSource`, etc.) was introduced in `docs/plans/42-notion-client-effectful-wrapper.md`; new API calls (create database, update data source) must be added there.


## Plan of Work

### Milestone 0 — Confirm the notion-client surface (spike)

Before any command work, confirm whether the underlying `notion-client` binding exposes
the two API calls this plan needs:

- **Create a database** — Notion `POST /v1/databases` (2025-09-03: with `parent.page_id`, `title`, and `initial_data_source.properties`).
- **Update a data source** — Notion `PATCH /v1/data_sources/{id}` to add/modify a property's options (used by M2 `add-option` and by M1 if create cannot set all properties in one call).

Inspect the effectful methods record from plan 42 and the `notion-client` dependency. If
the calls are missing, decide (and record in the Decision Log) whether to extend the
binding or issue the REST call directly through the existing HTTP layer. Acceptance: a
short note in Surprises & Discoveries naming the exact functions/endpoints to use.

### Milestone 1 — `ntn database create`

Add a `DatabaseCreate` variant to the `database` command group:

- `Commands/Database/Types.hs`: add `DatabaseCreate !DBCreateOpts` with fields for the parent page (`--page`), title (`--title`), optional initial-property specs (reuse the property-spec syntax used by `add-prop`), and `--alias`/`--auto-alias` (mirror `page create`, plan 8).
- `Commands/Database/Parser.hs`: add `command "create" ...` to `databaseCommandParser`.
- `Commands/Database/Handler.hs`: build the create payload and call the create-database method from M0. Reuse `Commands/DataSource/SchemaParse.hs` to turn `--prop NAME:TYPE[:options]` specs into Notion property definitions. On success print the database ID and the data-source ID (the same identifiers `database datasources` would show), and create the alias if requested.

At the end: `ntn database create --page PARENT --title "Reconciliation Tasks"` produces a real database with a `Name`/title property and prints both IDs.

### Milestone 2 — Manage select options without data loss

- **`datasource add-option`**: add `DSAddOption !DSAddOptionOpts` to `DataSourceCommand` (`Commands/DataSource/Types.hs`), a `command "add-option" ...` in `Commands/DataSource/Parser.hs`, and a handler that fetches the property, appends the new option(s) (each `VALUE` or `VALUE:color`), and PATCHes the data source. Flags: `--prop NAME` (required) and repeatable `--option VALUE[:color]`. Works for `select`, `multi_select`, and `status`.
- **Comma validation**: in `Commands/DataSource/SchemaParse.hs` `parseSelectOptions` (and the new add-option parser), reject any option whose name contains `,` with `Error: select option names cannot contain commas (Notion restriction): <name>`. This turns today's silent mis-split into an actionable error.
- **`page set --create-missing-options`**: thread a flag from the `page set` parser into `Commands/Page/PropertyParse.hs` `parsePropertyValue`. When set and the value is absent from `SelectSchema`/`StatusSchema` options, emit the value as a new option (Notion auto-creates it on page update) instead of returning `Left "Invalid select value..."`. Without the flag, behavior is unchanged.

At the end: a populated `select` can gain options non-destructively, and `page set` can create an option on the fly.

### Milestone 3 — Accept a database alias/ID in `datasource query`

The capability exists; only the guard blocks it. In the `datasource query` resolution
path, widen the alias `allowedTypes` to include `database` and route resolved
database references through the existing `retrieveDataSourceSmart`
(`Commands/DataSource/Handler.hs` ≈276–309). Preserve its current behavior: zero
data sources → error; one → use it; many → list them and exit. Apply the same widening
to other `datasource` subcommands that take a data-source argument where it makes sense
(`views`, `add-prop`, `add-option`, `remove-prop`, `rename-prop`) — decide per command
and record in the Decision Log.

At the end: `ntn datasource query <database-alias>` works for a single-source database.

### Milestone 4 — Operator-listing `--where` errors

In `Commands/DataSource/Parser.hs` `parseOp`, change the failure branch (≈line 79) from
`Unknown filter operator '<op>'` to also append the sorted list of valid tokens, e.g.
`Unknown filter operator 'equals'. Valid operators: after, before, contains, empty, eq, ...`.
If feasible without a large refactor, scope the listed operators to the target property
type using the validity table in `Commands/DataSource/Filter.hs`; otherwise list all and
note the per-type table in `docs/` help.


## Concrete Steps

Run all commands from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Build and test loop (confirm the exact tool from the repo's `justfile`/cabal before relying on these):

```bash
cabal build all
cabal test all
```

Manual end-to-end smoke once M1–M3 land (replace IDs/aliases with real values):

```bash
# M1: create a database under a page and capture both IDs
ntn database create --page <PARENT_PAGE> --title "EP47 Smoke" --auto-alias

# M2: add an option to an existing select without recreating it
ntn datasource add-prop <DS> --name Chapter --type select --options "Austin TX"
ntn datasource add-option <DS> --prop Chapter --option "San Francisco CA"
ntn datasource get <DS>            # expect: Chapter  select (2 options)

# M2: comma validation should now reject this
ntn datasource add-option <DS> --prop Chapter --option "Marin County, CA"
# expect: Error: select option names cannot contain commas (Notion restriction): Marin County, CA

# M2: auto-create an option when setting a page value
ntn page set <PAGE> --prop "Chapter=Sonoma-Napa CA" --create-missing-options

# M3: query by the *database* alias (single-source) — no longer rejected
ntn datasource query ep47-smoke

# M4: helpful operator error
ntn datasource query <DS> --where "Chapter:equals:Austin TX"
# expect: Unknown filter operator 'equals'. Valid operators: ... eq ...
```

(Expand with real transcripts as each milestone lands.)


## Validation and Acceptance

- **M1**: `ntn database create --page P --title T` exits 0 and prints a database ID and a data-source ID; `ntn database datasources <printed-db-id>` lists the printed data source; the new DB is visible as a subpage of `P`.
- **M2**: After `add-option`, `ntn datasource get <DS>` shows the option count incremented and existing rows retain their values (verify by setting a value on a row, adding an option, then re-reading the row). Comma input is rejected with the new error. `page set --create-missing-options` succeeds for a previously-undefined value and `datasource get` then shows the new option.
- **M3**: `ntn datasource query <single-source-database-alias>` returns rows (does not print `points to a database, but a data-source was expected`). A genuine multi-source database still prints the disambiguation list.
- **M4**: `--where PROP:equals:V` prints an error containing the literal token `eq` in a "Valid operators" list. A valid `--where PROP:eq:V` still works.
- **Automated**: add/extend unit tests next to the existing parser/handler tests (the repo already has pure tests, e.g. the Agent.Config resolver tests referenced in recent commits). Cover `parseOp` error text, `parseSelectOptions` comma rejection, and the `--create-missing-options` branch of `parsePropertyValue`. `cabal test all` is green.


## Idempotence and Recovery

- `database create` is **not** idempotent — re-running creates another database. Mitigation: support `--alias`/`--auto-alias` so a repeated run with an existing alias key can be detected (warn rather than silently duplicate); document that the user should delete a mistaken database in Notion (the API has no hard-delete; it archives).
- `add-option` is **idempotent in effect**: appending an option that already exists should be a no-op (the handler must dedupe by name before PATCHing) — add a test for this.
- `page set --create-missing-options` is idempotent: setting the same value twice yields the same single option.
- M3 and M4 are pure parser/resolution changes with no persistent side effects; safe to iterate.


## Interfaces and Dependencies

- **notion-client effectful methods** (from `docs/plans/42-notion-client-effectful-wrapper.md`): must gain, at minimum, a create-database call and a data-source-update (property patch) call. Name the exact functions during M0. New handlers depend on these.
- **`Commands/DataSource/SchemaParse.hs`**: `parseSelectOptions :: Maybe Text -> Vector SelectOption` gains comma validation; its property-spec helpers are reused by `database create` (M1).
- **`Commands/Database/Types.hs` / `Parser.hs` / `Handler.hs`**: new `DatabaseCreate` variant + `DBCreateOpts` record (fields: parent page ref, title, `[PropertySpec]`, alias options).
- **`Commands/DataSource/Types.hs` / `Parser.hs` / `Handler.hs`**: new `DSAddOption` variant + `DSAddOptionOpts` record (`prop :: Text`, `options :: [(Text, Maybe Color)]`).
- **`Commands/Page/PropertyParse.hs`**: `parsePropertyValue` gains a "create missing options" mode (extra parameter or a `Reader`-style flag threaded from the `page set` parser/handler).
- **`Commands/DataSource/Parser.hs`**: `parseOp` failure branch emits the valid-operator list; the operator table is the single source of truth (consider exposing it as a named list reused by both `parseOp` and the error text).
- **Alias resolution** (`notion-cli-core/src/NotionCli/Alias/Resolve.hs`): the `allowedTypes` guard widens to admit `database` for the affected `datasource` subcommands; downstream resolution reuses `retrieveDataSourceSmart`.
- **Docs/help**: `docs/` help topics, shell completions (plan 3), and the bundled kit/skill command catalog must list the new commands and flags.
