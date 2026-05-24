---
id: 38
slug: filter-linked-db-views-from-datasource-views
title: "Filter linked database views from ntn datasource views output"
kind: exec-plan
created_at: 2026-04-16T22:06:47Z
intention: "intention_01kpc3r64qe7t8kevk8jtacwtn"
---


# Filter linked database views from `ntn datasource views` output

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, running `ntn datasource views <DS>` against a well-used data source prints
dozens of near-identical rows — mostly pairs of generically named "Board" and
"Tasks" entries with different IDs. The list is accurate in one sense (every row
is a real `ViewObject` returned by the Notion API), but it is practically
useless for discovering the views that users actually care about: the ones
defined on the database that owns the data source.

The noise comes from Notion's view model. Every time someone embeds a data
source via a `linked_db` block on another page, Notion records an auxiliary
`view` that references that data source. The list-views endpoint
(`GET /v1/views?data_source_id=...`) returns **all** such views across the
workspace, not only the primary ones. For the `tan-os-tasks` data source
currently in use, that is 68 views — of which only 3 live on the owning
database.

After this change, `ntn datasource views <DS>` will print, by default, just the
small number of views that belong to the data source's owning database. A new
`--include-linked` flag restores the previous behaviour for users who want to
inspect every view that references a data source (for example, to audit where a
database is embedded). The JSON output path gains the same flag and keeps its
current shape.

User-visible behaviour after the change:

    $ ntn datasource views tan-os-tasks
    Views
      All         table  fc334168-ee96-4206-9d89-f5963b948d7c
      By project  table  5e060527-cdd0-4e74-b7b3-29db2d60bba5
      Board       board  1b7ed256-fcd5-4e5f-a3b5-3dc0f3ad4a92

    $ ntn datasource views tan-os-tasks --include-linked
    Views
      Board  board  04d80043-e449-4964-9c3c-d5c84745bd17
      Tasks  table  0ee0aff9-1dcf-4ef6-b89c-ea6aa871a5f6
      ... (65 more)


## Progress

- [x] Confirm the fix approach compiles against the current `notion-client`
      pin (Milestone 1 prework). (2026-04-16)
- [x] Milestone 1: add `--include-linked` flag plumbing through
      `DSViewsOpts` and `dsViewsParser`. (2026-04-16)
- [x] Milestone 2: rework the `DSViews` handler in
      `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` so
      the default path queries by the data source's owning database ID and
      filters by `data_source_id`. (2026-04-16)
- [x] Milestone 2: keep the existing `data_source_id` path as the
      `--include-linked` behaviour. (2026-04-16)
- [x] Milestone 3: update the user-visible help copy in
      `notion-cli-exe/help/databases.md`. (2026-04-16)
- [x] Run `nix fmt`. (2026-04-16)
- [x] Run `nix build` and confirm success. (2026-04-16)
- [x] Manual verification against `tan-os-tasks` (primary-only default,
      `--include-linked`, `--json`, `--json --include-linked`). (2026-04-16)


## Surprises & Discoveries

- The existing implementation was delivered by `docs/plans/25-fix-datasource-views-unnamed.md`
  (2026-04-02). That plan correctly fixed the "(unnamed)" problem by enriching
  each listed view with a `retrieveView` call. It did not address the fact that
  the underlying list endpoint returns linked-database views as well.

- Investigating the `tan-os-tasks` data source directly against the API
  (`curl .../v1/views/<id>`) shows that all 68 listed views have
  `data_source_id = e483454a-89cc-437f-b814-542796f7b702`, but only 3 have
  `parent.database_id = be58ac52-cf7f-44b4-be98-9363f3566ffa` (the owning
  database). The other 65 have parent database IDs distributed across many
  different embedding databases. This is the evidence the default filter must
  key on.

- `GET /v1/views?database_id=<owning-db>` returns exactly those 3 views without
  client-side filtering, which reduces the number of follow-up `retrieveView`
  calls from 68 to 3 for this data source. Using that query as the default
  path is both correct and much cheaper.

- During implementation (2026-04-16) the `tan-os-tasks` "All" view ID had
  shifted from `fc334168-…` (recorded in the plan's transcript) to
  `2ea3eb64-ff1b-4fdb-8e4b-abbcbba6a7d3`. View IDs can apparently change when
  a view is recreated or replaced; the contract that matters is the trio of
  names (`All`, `By project`, `Board`) appearing exactly once each, which
  remained true. Future verification should key on names rather than IDs.


## Decision Log

- Decision: Default behaviour filters out linked-database views; a
  `--include-linked` flag opts back into the previous full list.
  Rationale: User workflow evidence (transcript, 2026-04-16) shows the default
  list is dominated by linked-db noise that the user cannot visually
  disambiguate (many identically named "Board"/"Tasks" entries). Restricting
  the default to the owning database matches the mental model of "views on
  this data source". Keeping a flag preserves the power-user path of auditing
  embedded references.
  Date: 2026-04-16

- Decision: Implement the default path by querying
  `listViews methods (Just ownerDbId) Nothing cursor Nothing` and filtering
  the enriched results by `dataSourceId == Just givenDsId`, rather than
  querying by `data_source_id` and filtering by parent database ID.
  Rationale: Using the database ID query asks the API to do the filtering,
  which collapses 68 follow-up `retrieveView` calls into 3 for the real-world
  test case. It also keeps the semantics correct for multi-source databases
  (the extra `data_source_id` match filters out views owned by sibling data
  sources of the same database).
  Date: 2026-04-16

- Decision: Keep the existing display code in
  `NotionCli.Commands.DataSource.Print` unchanged for this plan.
  Rationale: The noise being fixed here is in the **selection** of views, not
  in how each view is rendered. Adding parent-database columns only helps
  users of `--include-linked`, and can be added in a follow-up once we know
  whether the flag sees real use. Minimising the blast radius makes the core
  fix easier to review.
  Date: 2026-04-16


## Outcomes & Retrospective

Implemented on 2026-04-16. The change behaves as designed:

- `ntn -w tan datasource views tan-os-tasks` now prints exactly the three
  primary views on the owning `TAN Tasks` database (`All`, `By project`,
  `Board`), matching the user-visible behaviour described in Purpose / Big
  Picture.
- `--include-linked` reproduces the pre-fix listing (68 views for
  `tan-os-tasks`), which we verified by JSON length.
- `--json` and `--json --include-linked` respectively return arrays of
  length 3 and 68, confirming the human-readable and JSON paths agree.
- The unrelated `shinzui` workspace returned 3 views in both modes for
  the `Test Integration Database` data source — no regression on a data
  source that has no linked-db embeds.
- The `--help` text exposes the new flag with its description.

Net behaviour matches the plan exactly; no scope creep was needed. The
`_ ->` fallback in the handler was retained as a safety net but did not
trigger during verification (every Notion data source observed has a
`DatabaseParent`).

Lessons learned:

- The view IDs called out in the plan's transcript were stale (the "All"
  view ID changed between transcript capture and verification). Future
  acceptance copy should anchor on view names rather than UUIDs whenever
  possible.


## Context and Orientation

This repository is a Haskell CLI named `ntn` that wraps the Notion v1 API via
the local `notion-client` package (shared across workspaces, registered in
mori as `shinzui/notion-client`). The codebase is organised into two packages
under `/Users/shinzui/Keikaku/bokuno/notion-cli/`:

- `notion-cli-core/` — shared library: alias store, URL parsing, KDL config.
- `notion-cli-exe/` — the actual CLI surface: command parsers, handlers,
  FZF glue, HTTP wiring.

This plan only touches `notion-cli-exe`. The relevant files in full
repository-relative paths:

- `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs` — option
  records for each `datasource` subcommand. The `DSViewsOpts` record at
  lines 50–54 currently holds only `dataSourceId :: Maybe Text` and
  `jsonOutput :: Bool`.
- `notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs` — the
  optparse-applicative parsers. `dsViewsParser` at lines 139–143 builds
  `DSViewsOpts`.
- `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` — the
  command dispatcher. The `DSViews` case is at lines 108–117. It already
  calls `retrieveView` on each listed view to populate the `name` field (this
  was added in plan 25).
- `notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs` — the rendering
  helpers. `printViews` and `printViewsJson` operate on `Vector ViewObject`
  and do not need to change for this plan.

The upstream client is at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`,
pinned via the flake. The bits relevant to this plan:

- `src/Notion/V1/Views.hs` — defines `ViewObject` with fields
  `id :: ViewID`, `parent :: Maybe Value`, `name :: Maybe Text`,
  `type_ :: Maybe ViewType`, and critically
  `dataSourceId :: Maybe UUID`. The list-views endpoint returns **minimal**
  objects (just `id` and `object`); full fields appear only after a
  per-view `retrieveView`. That is why the handler already enriches every
  listed view.
- `src/Notion/V1/DataSources.hs` — `DataSourceObject` has a `parent :: Parent`
  field. For the `tan-os-tasks` data source this is
  `DatabaseParent { databaseId = be58ac52-cf7f-44b4-be98-9363f3566ffa }`.
- `src/Notion/V1/Common.hs` — `Parent` is a sum type with constructors
  `DatabaseParent`, `DataSourceParent`, `PageParent`, `BlockParent`, and
  `WorkspaceParent`. We only need to pattern-match `DatabaseParent` for this
  plan.
- `src/Notion/V1.hs` — the `Methods` record. `listViews` (lines 261–270) has
  the signature
  `Maybe UUID -> Maybe UUID -> Maybe Text -> Maybe Natural -> IO (ListOf ViewObject)`.
  The first `UUID` is `database_id`, the second is `data_source_id`. Today
  the handler passes `Nothing` for `database_id` and `Just (UUID resolvedId)`
  for `data_source_id`; after this plan the default path will pass the owning
  database ID as the first argument and `Nothing` as the second.

**Term glossary**

- **Data source**: Notion's post-2025-09 name for what was once called a
  "database collection". Each database (the "container") holds one or more
  data sources (each with its own schema and rows).
- **View**: a saved configuration (filter, sort, layout) over a data source.
  Lives under a database. Types include `table`, `board`, `list`, `calendar`,
  `timeline`, `gallery`, `form`, `chart`, `map`, `dashboard`.
- **Linked database** (or `linked_db` block): a block that embeds an existing
  data source on another page. Notion implements this as a fresh database
  containing its own views that reference the target data source. These
  "linked" views are what flood the current output.
- **Owning database** (of a data source): the database whose `data_sources`
  list contains that data source, and whose `id` appears as the `parent`
  on the data source object.

To confirm the owning-database distinction at any time:

    curl -s "https://api.notion.com/v1/data_sources/<DS_ID>" \
      -H "Authorization: Bearer $NOTION_TOKEN" \
      -H "Notion-Version: 2025-09-03" \
      | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['parent'])"

For a view,

    curl -s "https://api.notion.com/v1/views/<VIEW_ID>" \
      -H "Authorization: Bearer $NOTION_TOKEN" \
      -H "Notion-Version: 2025-09-03" \
      | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['parent'], d.get('data_source_id'))"

The tokens per workspace live in
`/Users/shinzui/.config/ntn/config.kdl` under `workspace "<name>" { token "..." }`.
For verification against the `tan` workspace, use the token under
`workspace "tan"`.


## Plan of Work

The change is naturally split into three milestones. Each one ends with a
codebase that compiles; the manual verification steps bring the user-visible
behaviour from "works like before" to "fixed and flagged".


### Milestone 1: Extend `DSViewsOpts` with `includeLinked` and wire the flag

At the end of this milestone the type model understands the new option and the
parser accepts `--include-linked`, but the handler still behaves as before
(treating the flag as no-op). This milestone is independently verifiable by
running `ntn datasource views --help` and confirming the flag appears, and by
running `nix build` to check everything still compiles.

Edits:

1. In `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs`, extend
   `DSViewsOpts` from two fields to three:

        data DSViewsOpts = DSViewsOpts
            { dataSourceId :: !(Maybe Text)
            , jsonOutput :: !Bool
            , includeLinked :: !Bool
            }
            deriving stock (Show, Generic)

2. In `notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs`, expand
   `dsViewsParser` accordingly:

        dsViewsParser :: Parser DSViewsOpts
        dsViewsParser =
            DSViewsOpts
                <$> optional (Text.pack <$> strArgument (metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "A Notion data source ID, alias, or share URL (uses FZF if not provided)"))
                <*> switch (long "json" <> help "Output raw JSON")
                <*> switch
                    ( long "include-linked"
                        <> help "Include views from linked_db blocks on other pages (off by default)"
                    )

3. In `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`, update
   the record pattern for `DSViews` so the new field binds cleanly (even
   though it is not yet used for branching):

        DSViews DSViewsOpts{dataSourceId = mDataSourceId, jsonOutput, includeLinked = _} -> do
            ...

This is the minimal wiring required to compile and to allow Milestone 2 to
branch on the flag cleanly.

**Acceptance for Milestone 1:**

    $ nix build
    $ ./result/bin/ntn datasource views --help
    ...
    Available options:
      --json                    Output raw JSON
      --include-linked          Include views from linked_db blocks on other
                                pages (off by default)
      -h,--help                 Show this help text

The default behaviour is unchanged at this milestone.


### Milestone 2: Teach the handler to query by the owning database

At the end of this milestone, `ntn datasource views <DS>` prints only the
primary views by default, and `--include-linked` reproduces the old full list.
Both paths continue to populate the human-readable and JSON outputs correctly.

**Handler changes** in
`notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`.

1. Add `import Notion.V1.Common (Parent (..), UUID (..))` (the module is
   already imported for `UUID`; extend the import list to bring `Parent` and
   its `DatabaseParent` / `DataSourceParent` constructors into scope).

2. Replace the current `DSViews` case (lines 108–117 at the time of writing)
   with the flagged version below. The default branch queries the owning
   database and filters by data source; the `--include-linked` branch
   preserves the current `data_source_id`-scoped query.

        DSViews DSViewsOpts{dataSourceId = mDataSourceId, jsonOutput, includeLinked} -> do
            let ResolvedConfig{dataDir = dir} = config
            resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
            let dsUuid = UUID resolvedId
            views <-
                if includeLinked
                    then do
                        partialViews <-
                            paginateAll $ \cursor ->
                                listViews methods Nothing (Just dsUuid) cursor Nothing
                        Vector.mapM (\ViewObject{id = vid} -> retrieveView methods vid) partialViews
                    else do
                        ds <- retrieveDataSource methods dsUuid
                        let DataSourceObject{parent = dsParent} = ds
                        case dsParent of
                            DatabaseParent{databaseId = ownerDbId} -> do
                                partialViews <-
                                    paginateAll $ \cursor ->
                                        listViews methods (Just ownerDbId) Nothing cursor Nothing
                                enriched <-
                                    Vector.mapM
                                        (\ViewObject{id = vid} -> retrieveView methods vid)
                                        partialViews
                                pure $
                                    Vector.filter
                                        ( \ViewObject{dataSourceId = mDsId} ->
                                            mDsId == Just dsUuid
                                        )
                                        enriched
                            _ -> do
                                TextIO.hPutStrLn
                                    stderr
                                    "Warning: data source parent is not a database; falling back to linked-inclusive listing."
                                partialViews <-
                                    paginateAll $ \cursor ->
                                        listViews methods Nothing (Just dsUuid) cursor Nothing
                                Vector.mapM
                                    (\ViewObject{id = vid} -> retrieveView methods vid)
                                    partialViews
            if jsonOutput
                then printViewsJson views
                else printViews views

   The `_ ->` fallback ensures we never fail silently if Notion returns a
   parent shape we did not anticipate (for example, a future
   `DataSourceParent` or a page parent). In that case, we emit a warning on
   stderr and degrade to the previous "show everything" behaviour. This is a
   belt-and-braces safety net; in practice data sources always carry
   `DatabaseParent`.

3. Verify that `Notion.V1.DataSources (DataSourceObject (..))` is already
   imported at the top of `Handler.hs` — it is, via line 14, so no new import
   is required for the pattern match on `parent`.

**Acceptance for Milestone 2**, executed from the repository root:

    $ nix build
    $ ./result/bin/ntn -w tan datasource views tan-os-tasks
    Views
      All         table  fc334168-ee96-4206-9d89-f5963b948d7c
      By project  table  5e060527-cdd0-4e74-b7b3-29db2d60bba5
      Board       board  1b7ed256-fcd5-4e5f-a3b5-3dc0f3ad4a92

    $ ./result/bin/ntn -w tan datasource views tan-os-tasks --include-linked | wc -l
    # Roughly 69 (one section header + 68 view rows), matching the pre-fix
    # behaviour within ±a few as the workspace evolves.

    $ ./result/bin/ntn -w tan datasource views tan-os-tasks --json | python3 -c \
        "import sys,json; print(len(json.load(sys.stdin)))"
    3

    $ ./result/bin/ntn -w tan datasource views tan-os-tasks --json --include-linked \
        | python3 -c "import sys,json; print(len(json.load(sys.stdin)))"
    68

Ordering note: the exact ordering of rows is not contractually guaranteed by
this plan; the API returns views in an unspecified order and the handler does
not sort. If a reviewer requests stable ordering, add a `Vector.modify`
sort-by-name at the end of the default branch; it is a local change and
should not be bundled into this fix.


### Milestone 3: Update help copy

The generated help text is surfaced via `--help` on each subcommand. The
project also keeps curated Markdown guides under
`notion-cli-exe/help/`. There is currently no `datasources.md` in that folder
(the directory contains `aliases.md`, `browse.md`, `command-aliases.md`,
`config.md`, `databases.md`, `filtering.md`, `fzf.md`, `kit.md`, `pages.md`,
`users.md`). Search `notion-cli-exe/help/` for any existing mention of the
`datasource views` command and update it to mention the new flag. If no such
file exists, do **not** create one for this plan — the `--help` text from
Milestone 1 is sufficient for discovery, and creating a standalone guide is
out of scope.

Concrete check:

    $ Grep 'datasource views' notion-cli-exe/help/

If that returns any file, edit the matching paragraph to mention
`--include-linked`. Otherwise, there is nothing to do in this milestone and
you can mark it complete.


## Concrete Steps

All commands assume the working directory is
`/Users/shinzui/Keikaku/bokuno/notion-cli`.

1. Create a working branch (optional, but matches the project cadence):

        git switch -c fix/datasource-views-linked-db

2. Apply the edits described in Milestones 1–3 using the `Edit` tool rather
   than hand-patching. Touch only these files:

   - `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs`
   - `notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs`
   - `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`
   - (Milestone 3 only) any file under `notion-cli-exe/help/` that already
     mentions `datasource views`.

3. Format:

        nix fmt

4. Build:

        nix build

   Expected: the command exits with status 0 and produces
   `result/bin/ntn`. If compilation fails, the most likely cause is a
   missing import for `Parent(..)` from `Notion.V1.Common`. Fix the import
   and retry.

5. Run the manual verification listed under Milestone 2's acceptance. The
   `tan-os-tasks` alias is already configured for the `tan` workspace
   (confirmed via `ntn -w tan alias list`); if it ever moves, update the
   alias first with `ntn -w tan alias set tan-os-tasks <uuid>`.

6. Stage and commit, including **both** trailers required by this plan and
   by the session's intention:

        git add notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs \
                notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs \
                notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs
        git commit -m "$(cat <<'EOF'
        fix: filter linked-db views from `ntn datasource views` by default

        The Notion list-views endpoint (`GET /v1/views?data_source_id=...`)
        returns every view that references a data source, including those
        auto-created by `linked_db` blocks on other pages. For busy data
        sources that floods the CLI output with dozens of generically named
        rows. Switch the default path to query by the owning database and
        filter by data_source_id; add `--include-linked` for the old full
        list.

        ExecPlan: docs/plans/38-filter-linked-db-views-from-datasource-views.md
        Intention: intention_01kpc3r64qe7t8kevk8jtacwtn
        EOF
        )"

7. Update the Progress section of this plan (check off the completed items
   with a date) and amend the Decision Log or Surprises & Discoveries if the
   work surfaces anything new.


## Validation and Acceptance

The change is effective when all of the following hold:

- `nix build` produces a fresh `result/bin/ntn` without warnings beyond the
  baseline.
- `./result/bin/ntn -w tan datasource views tan-os-tasks` prints exactly
  three rows — named `All` (table), `By project` (table), `Board` (board) —
  matching the primary views on the `TAN Tasks` database
  (`be58ac52-cf7f-44b4-be98-9363f3566ffa`). The row ordering is not
  contractually fixed; presence of all three real names is what counts.
- `./result/bin/ntn -w tan datasource views tan-os-tasks --json` prints a
  JSON array of length 3 and every entry has a non-null `name`.
- `./result/bin/ntn -w tan datasource views tan-os-tasks --include-linked`
  prints a much longer list that includes the generically named "Board" /
  "Tasks" entries observed in the original bug report screenshot.
- `./result/bin/ntn -w tan datasource views --help` lists the new
  `--include-linked` flag with its description.
- `./result/bin/ntn -w shinzui datasource views <any-DS>` continues to work.
  A second, unrelated workspace is exercised specifically to make sure the
  handler does not regress on data sources whose owning database happens to
  host multiple data sources.

Any failure above is a blocker. Any divergence between the JSON array length
and the human-readable row count (e.g. 3 vs 4) indicates a bug in the
client-side filter and must be investigated before merging.


## Idempotence and Recovery

Every edit in this plan is purely source-level and can be reverted with
`git checkout -- <file>` per file, or by discarding the branch entirely with
`git switch master && git branch -D fix/datasource-views-linked-db`. The
`nix build` step is side-effect-free apart from the `result` symlink, and
rerunning it is always safe. No migrations or external side effects occur.

If the default-path code path throws an exception for a data source whose
parent is an unexpected shape, the `_ ->` fallback in the handler degrades
gracefully to the previous behaviour and prints a warning to stderr; users
can then rerun with `--include-linked` explicitly.


## Interfaces and Dependencies

All required functions and types already exist in the pinned `notion-client`
library; this plan neither vendors new code nor bumps the pin. The
endpoints/types the handler uses at the end of the plan are:

In `Notion.V1` (re-exported via `Methods`):

    listViews ::
      Maybe UUID ->   -- database_id
      Maybe UUID ->   -- data_source_id
      Maybe Text ->   -- start_cursor
      Maybe Natural -> -- page_size
      IO (ListOf ViewObject)

    retrieveView :: ViewID -> IO ViewObject

    retrieveDataSource :: DataSourceID -> IO DataSourceObject

In `Notion.V1.Views`:

    data ViewObject = ViewObject
      { id :: ViewID
      , parent :: Maybe Value
      , name :: Maybe Text
      , type_ :: Maybe ViewType
      , dataSourceId :: Maybe UUID
      , ...
      }

In `Notion.V1.DataSources`:

    data DataSourceObject = DataSourceObject
      { id :: DataSourceID
      , parent :: Parent
      , ...
      }

In `Notion.V1.Common`:

    data Parent
      = DatabaseParent { databaseId :: UUID }
      | DataSourceParent { dataSourceId :: UUID, parentDatabaseId :: Maybe UUID }
      | PageParent { pageId :: UUID }
      | BlockParent { blockId :: UUID }
      | WorkspaceParent { workspace :: Bool }

The CLI-side modules touched by this plan are:

- `NotionCli.Commands.DataSource.Types` — add `includeLinked :: !Bool` to
  `DSViewsOpts`.
- `NotionCli.Commands.DataSource.Parser` — add the `--include-linked`
  `switch` to `dsViewsParser`.
- `NotionCli.Commands.DataSource.Handler` — import `Parent (..)` from
  `Notion.V1.Common` and replace the `DSViews` case as specified.

No test module currently covers `DSViews` (the test suite is
`notion-cli-exe/test/NotionCli/Commands/DataSource/FilterTest.hs`, which
exercises the `--where` expression layer only). This plan does not add
automated tests for the new branch: the fix is observable only against a
live Notion workspace that exhibits the linked-db pattern, and the existing
codebase uses manual verification for such paths. If a reviewer asks for
test coverage, the follow-up would be to stub `Methods` with a fake and
assert the filter behaviour against hand-crafted `ViewObject`s — but that
refactor is out of scope for this plan.
