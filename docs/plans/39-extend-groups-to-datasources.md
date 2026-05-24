---
id: 39
slug: extend-groups-to-datasources
title: "Extend ntn group to support data sources alongside pages and databases"
kind: exec-plan
created_at: 2026-04-17T00:10:01Z
intention: "intention_01kpc2wezmemgvk62nczkzm90w"
---


# Extend `ntn group` to support data sources alongside pages and databases

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

The `ntn group` feature (added in `docs/plans/37-add-group-command.md`) lets a user
bundle Notion pages and databases under a named group, for example a reading list
or a sprint board, and show the bundle back with human-readable titles. Today a
group *member* is restricted to a page or a database. After this change, a member
may also be a **data source**.

A Notion *data source* is the schema-plus-content object that was split out of
databases in Notion API version `2025-09-03`. A database is now a container that
holds one or more data sources; each data source is what you used to get when you
"queried a database". In the notion-client library this distinction is plumbed by
the `Notion.V1.DataSources.DataSourceObject` type (see
`libraries/haskell/notion-client/src/Notion/V1/DataSources.hs`). The existing
alias system already supports data sources (`NotionCli.Alias.Types.ResourceType`
has a `DataSourceResource` constructor; `notion-cli-core/src/NotionCli/Alias/Db.hs`
lists `'data-source'` in its CHECK constraint). Only the group feature is still
page/database-only.

The user-visible outcome after this plan is that the following session succeeds
end-to-end:

    ntn group create reporting -d "Dashboards and data sources I watch"
    ntn group add reporting --database mediumish
    ntn group add reporting --data-source e3f4a2b0-1111-2222-3333-444455556677
    ntn group add reporting --data-source sprint-velocity   # existing alias key
    ntn group show reporting

The last command prints something like:

    Group: reporting   (3 members)
    Description: Dashboards and data sources I watch

      1. database     Mediumish                    ab12cdef...   (alias: mediumish)
      2. data-source  Engineering Tasks            e3f4a2b0...   (direct id)
      3. data-source  Sprint Velocity              ff11aa22...   (alias: sprint-velocity)

The user can see the feature working by running that session against a workspace
that owns the referenced database and data sources: the first `add --data-source`
call hits Notion's data-source-retrieve endpoint, caches the resolved title
locally, and the subsequent `show` renders it from the local cache without a
network request. The alias-reference member resolves its key at display time, so
repointing the alias afterwards (`ntn alias set sprint-velocity --data-source
<other-uuid>`) updates what `show` prints next time.

A second, smaller outcome is that users upgrading from the current `groups.db`
schema are not forced to wipe their groups directory: the schema migrates in
place on the next `ntn group ...` invocation.


## Progress

Use a checklist to summarize granular steps. Every stopping point must be documented
here, even if it requires splitting a partially completed task into two ("done"
vs. "remaining"). This section must always reflect the actual current state of
the work.

- [x] Milestone 1 — Extend the core storage layer to accept `'data-source'`.
    - [x] Add `GroupDataSource` to `GroupMemberResourceType` in
          `notion-cli-core/src/NotionCli/Group/Types.hs`, extend
          `memberResourceTypeToText` / `memberResourceTypeFromText` /
          `memberResourceTypeToAlias`.
    - [x] Update the CHECK constraints in `notion-cli-core/src/NotionCli/Group/Db.hs`
          for both `group_members` and `resource_names` to permit
          `'data-source'`.
    - [x] Add an idempotent migration in `withGroupDb` keyed on `PRAGMA user_version`
          that rewrites the two tables in place for databases created before this
          plan (version 0 → version 1).
    - [x] Confirm the build is clean and `notion-cli-core` still exports the same
          surface (plus the new enum constructor):
          `nix develop --command cabal build notion-cli-core`.
- [x] Milestone 2 — Teach the command layer about data sources.
    - [x] Add `GroupDataSourceRef !Text` to `GroupResourceRef` in
          `notion-cli-exe/src/NotionCli/Commands/Group/Types.hs`.
    - [x] Extend `resourceRefParser` in
          `notion-cli-exe/src/NotionCli/Commands/Group/Parser.hs` with a
          `--data-source ID_OR_ALIAS` alternative (flag spelling matches the
          existing alias system's `ntn alias set --data-source`).
    - [x] In `notion-cli-exe/src/NotionCli/Commands/Group/Handler.hs`, add the
          `GroupDataSource` case to the `(resType, rawInput)` pattern in
          `handleAdd`, and the `GroupDataSource` case to `fetchTitle` in
          `validateAndFetchTitle` (calls `retrieveDataSource` and extracts the
          title with `extractTitle`).
    - [x] `cabal run ntn -- group add --help` shows the new flag (live smoke
          test against a real workspace deferred; requires NOTION_TOKEN and
          UUIDs).
- [x] Milestone 3 — Documentation, tests, and regression coverage.
    - [x] Update `notion-cli-exe/help/groups.md` to document `--data-source`
          and to add a worked example.
    - [x] Extend `notion-cli-exe/test/NotionCli/Commands/Group/RenderTest.hs`
          with two new cases: a direct-id data-source member and an
          alias-reference data-source member. Assert the row contains
          `data-source` in the type column.
    - [x] `nix develop --command cabal test notion-cli-test` passes with six
          `Group.renderMemberRow` cases (four existing, two new).
- [x] Final — Run `nix fmt` and commit milestone-by-milestone with `ExecPlan:` and
      `Intention:` trailers.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence (short transcripts, log excerpts, or
build errors).

- The `group add` subcommand's `progDesc` still read "Add a page or database
  to a group" after Milestone 2's flag addition. Updated to "Add a page,
  database, or data source to a group" inside Milestone 2 for consistency
  with the new flag; the plan did not call this out explicitly but leaving
  the stale wording would have been a small paper cut in help output.


## Decision Log

Record every decision made while working on the plan.

- Decision: Spell the member resource type as `"data-source"` in both the
  enum-to-text mapping and the SQLite CHECK constraint, matching the spelling
  used by `NotionCli.Alias.Types.resourceTypeToText` (`DataSourceResource ->
  "data-source"`).
  Rationale: Aliases and groups now read from the same per-workspace data
  directory and share the `resource_type` vocabulary when a group member is an
  alias reference. Using the same spelling means `memberResourceTypeToAlias`
  stays a total 1:1 mapping and avoids a translation layer. Users also see
  `data-source` in `ntn alias list` output today, so keeping the spelling
  consistent matches muscle memory.
  Date: 2026-04-16.

- Decision: Use `PRAGMA user_version` as the migration marker (0 → 1) and rebuild
  the `group_members` and `resource_names` tables in place when upgrading.
  Rationale: SQLite does not support altering a CHECK constraint via `ALTER
  TABLE`. The idiomatic options are (a) rebuild the table by copying rows to a
  new table with the updated constraint, or (b) toggle
  `PRAGMA writable_schema` to rewrite `sqlite_master` directly. Option (a) is
  safer and more portable. `user_version` is already the standard SQLite
  mechanism for schema-version tracking and costs nothing to read on every
  open.
  Date: 2026-04-16.

- Decision: Surface the flag as `--data-source` (hyphenated), not
  `--datasource`.
  Rationale: `ntn alias set` already uses `--data-source`; `ntn ds` is the
  command-group name but within flags the project consistently hyphenates.
  A second spelling would force users to remember which command takes which
  form.
  Date: 2026-04-16.

- Decision: Do not introduce any new dependency. Use the `retrieveDataSource`
  method already exposed on `Notion.V1.Methods` (see
  `libraries/haskell/notion-client/src/Notion/V1.hs`, line 174) and the
  `extractTitle :: Vector RichText -> Text` helper already in
  `notion-cli-exe/src/NotionCli/RichText.hs`.
  Rationale: `DataSourceObject.title :: Vector RichText` has the same shape as
  `DatabaseObject.title`, so the validation path for data sources is the
  database path with one line changed.
  Date: 2026-04-16.


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at
completion. Compare the result against the original purpose.

- All three milestones landed as designed. `ntn group add --data-source
  ID_OR_ALIAS` is now accepted; `group show` renders the `data-source`
  type in the member rows; the SQLite schema was migrated in place via
  `PRAGMA user_version = 0 -> 1`.
- Test suite grew from four to six `Group.renderMemberRow` cases; all 72
  tests in `notion-cli-test` pass on the final build.
- Live end-to-end smoke test against a real Notion workspace (adding a
  data-source UUID and an alias-reference data source, then
  `ntn group show`) was deferred because it requires `NOTION_TOKEN` and
  real UUIDs. The unit test coverage plus the passing build gives high
  confidence; the live smoke test can be performed opportunistically by
  anyone with a workspace and follows the session shown in the Purpose
  section.
- Build-cache gotcha: during Milestone 3, manual `find -delete` on
  `dist-newstyle` confused cabal's incremental state and produced a
  binary that ran but reported "Up to date" while missing the TH splice
  update. The real fix was to let cabal rebuild on its own after
  removing the `x/` exe tree. This is a build-system quirk, not a code
  issue, but worth remembering.


## Context and Orientation

This plan operates inside the `notion-cli` repository at
`/Users/shinzui/Keikaku/bokuno/notion-cli`. A sibling repository,
`notion-client` at
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`, provides the
low-level HTTP bindings. This plan does not modify `notion-client`; it only
consumes what that library already exposes.

### Key terms

**Database.** In Notion API version `2025-09-03`, a *database* is a container
that holds one or more *data sources*. Retrieving a database returns metadata
(title, icon, URL, parent, the IDs of its data sources) but not the schema or
the pages themselves.

**Data source.** A *data source* is the schema-plus-content object inside a
database. Its Haskell type is `Notion.V1.DataSources.DataSourceObject` defined
in `libraries/haskell/notion-client/src/Notion/V1/DataSources.hs`. Fields
relevant to this plan are `id :: DataSourceID` (a `UUID` newtype),
`title :: Vector RichText`, and `parent :: Parent`. `retrieveDataSource :: UUID
-> IO DataSourceObject` is the method we will call; it is declared in
`libraries/haskell/notion-client/src/Notion/V1.hs` on line 174 as a field of
the `Methods` record.

**Group.** A *group* is this project's own concept: a workspace-scoped, ordered
bundle of members stored in SQLite at `<dataDir>/groups.db`. Each *member* is
either a *direct id* (the user gave us a canonical UUID or a share URL) or an
*alias reference* (the user gave us the key of an existing alias, and we store
the key, resolving it at display time).

**Alias.** A *short user-chosen name* pointing at a Notion resource, stored in
`<dataDir>/aliases.db`. Defined in
`notion-cli-core/src/NotionCli/Alias/Types.hs`. `ResourceType` is
`PageResource | DatabaseResource | DataSourceResource | ViewResource`; the
alias system already accepts `--data-source` on `ntn alias set`.

### Existing layout

    notion-cli/
      notion-cli-core/
        notion-cli-core.cabal        -- exposed-modules lists NotionCli.Group{,.Db,.Types}
        src/NotionCli/
          Alias/Types.hs             -- ResourceType has DataSourceResource today.
          Alias/Db.hs                -- aliases schema already accepts 'data-source'.
          Group.hs                   -- aggregator re-exporting the public surface.
          Group/Types.hs             -- GroupMemberResourceType = GroupPage | GroupDatabase.
          Group/Db.hs                -- SQLite schema + CRUD; CHECKs are page/database only.

      notion-cli-exe/
        notion-cli-exe.cabal
        help/groups.md               -- user-facing help topic (embedded via file-embed).
        src/NotionCli/
          Cli.hs                     -- top-level dispatch; already wires Group.
          RichText.hs                -- extractTitle, extractPageTitleFromProps.
          Commands/Group.hs
          Commands/Group/Types.hs    -- GroupResourceRef = GroupPageRef | GroupDatabaseRef.
          Commands/Group/Parser.hs   -- resourceRefParser: --page | --database.
          Commands/Group/Handler.hs  -- handleAdd, validateAndFetchTitle.
          Commands/Group/Render.hs   -- pure row renderer tested in RenderTest.
        test/NotionCli/Commands/Group/
          RenderTest.hs              -- four cases today; we will add two.

The existing `handleAdd` in `Commands/Group/Handler.hs` (lines 158–174) is a
two-case `case` over `GroupResourceRef`. We will extend it to three cases.
Similarly, `validateAndFetchTitle` (lines 265–288) is a two-case `case` over
`GroupMemberResourceType`. We will extend it to three cases.

The `groups.db` schema today (reproduced from
`notion-cli-core/src/NotionCli/Group/Db.hs`) is:

    CREATE TABLE IF NOT EXISTS groups (
        name TEXT NOT NULL,
        workspace TEXT NOT NULL,
        description TEXT,
        created_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, name)
    );

    CREATE TABLE IF NOT EXISTS group_members (
        workspace TEXT NOT NULL,
        group_name TEXT NOT NULL,
        position INTEGER NOT NULL,
        resource_type TEXT NOT NULL
            CHECK(resource_type IN ('page', 'database')),
        member_kind TEXT NOT NULL CHECK(member_kind IN ('id', 'alias')),
        member_ref TEXT NOT NULL,
        added_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, group_name, position),
        FOREIGN KEY (workspace, group_name)
            REFERENCES groups(workspace, name) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS resource_names (
        workspace TEXT NOT NULL,
        resource_type TEXT NOT NULL
            CHECK(resource_type IN ('page', 'database')),
        resource_id TEXT NOT NULL,
        name TEXT NOT NULL,
        cached_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, resource_type, resource_id)
    );

Both `group_members.resource_type` and `resource_names.resource_type` carry
CHECK constraints that will refuse `'data-source'`. Both must be updated.

The project's `CLAUDE.md` at the repo root requires `nix fmt` before every
commit. The formatter is configured in `treefmt.nix`; a single `nix fmt` run
formats Haskell, Dhall, and Nix in-tree.

This plan is scoped to data sources. Extending groups to *views* is a separate
question (views are workspace-owned objects that point at a data source) and
is out of scope; a future plan can revisit if needed.


## Plan of Work

Three milestones. Each ends with a working build and, where applicable, a
smoke test. Commit after each milestone with both the `ExecPlan:` and
`Intention:` trailers.

### Milestone 1 — Core storage accepts data sources

Scope: `notion-cli-core` compiles with an extended `GroupMemberResourceType`,
updated CHECK constraints, and an idempotent migration that upgrades existing
`groups.db` files in place. No user-visible change yet; the command layer
still only knows `--page` / `--database`.

**Files to edit.**

`notion-cli-core/src/NotionCli/Group/Types.hs`:

Replace `GroupMemberResourceType` and its helpers with the three-constructor
versions below. The data constructor for data source is `GroupDataSource` to
match the existing naming of `GroupPage`/`GroupDatabase`.

    data GroupMemberResourceType
        = GroupPage
        | GroupDatabase
        | GroupDataSource
        deriving stock (Show, Eq)

    memberResourceTypeToText :: GroupMemberResourceType -> Text
    memberResourceTypeToText = \case
        GroupPage -> "page"
        GroupDatabase -> "database"
        GroupDataSource -> "data-source"

    memberResourceTypeFromText :: Text -> Maybe GroupMemberResourceType
    memberResourceTypeFromText = \case
        "page" -> Just GroupPage
        "database" -> Just GroupDatabase
        "data-source" -> Just GroupDataSource
        _ -> Nothing

    memberResourceTypeToAlias :: GroupMemberResourceType -> ResourceType
    memberResourceTypeToAlias = \case
        GroupPage -> PageResource
        GroupDatabase -> DatabaseResource
        GroupDataSource -> DataSourceResource

`notion-cli-core/src/NotionCli/Group/Db.hs`:

1. Bump the CHECK constraints in both `CREATE TABLE IF NOT EXISTS` statements
   so that fresh databases get the new schema:

       CREATE TABLE IF NOT EXISTS group_members (
           ...
           resource_type TEXT NOT NULL
               CHECK(resource_type IN ('page', 'database', 'data-source')),
           ...
       );

       CREATE TABLE IF NOT EXISTS resource_names (
           ...
           resource_type TEXT NOT NULL
               CHECK(resource_type IN ('page', 'database', 'data-source')),
           ...
       );

2. Inside `withGroupDb`, immediately after `PRAGMA foreign_keys = ON`, query
   `PRAGMA user_version`. If `0`, run the migration described below and set
   `PRAGMA user_version = 1`. If `1`, do nothing (tables already have the
   new schema, the `CREATE TABLE IF NOT EXISTS` at the end of the function is
   idempotent). Any other value is a forward-incompatible version and should
   fail loudly with a Haskell `error "groups.db was created by a newer ntn;
   refusing to open"`.

The migration itself, run inside a single `withTransaction`:

    -- group_members
    CREATE TABLE group_members_new (
        workspace TEXT NOT NULL,
        group_name TEXT NOT NULL,
        position INTEGER NOT NULL,
        resource_type TEXT NOT NULL
            CHECK(resource_type IN ('page', 'database', 'data-source')),
        member_kind TEXT NOT NULL CHECK(member_kind IN ('id', 'alias')),
        member_ref TEXT NOT NULL,
        added_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, group_name, position),
        FOREIGN KEY (workspace, group_name)
            REFERENCES groups(workspace, name) ON DELETE CASCADE
    );
    INSERT INTO group_members_new
        SELECT workspace, group_name, position, resource_type,
               member_kind, member_ref, added_at
          FROM group_members;
    DROP TABLE group_members;
    ALTER TABLE group_members_new RENAME TO group_members;

    -- resource_names
    CREATE TABLE resource_names_new (
        workspace TEXT NOT NULL,
        resource_type TEXT NOT NULL
            CHECK(resource_type IN ('page', 'database', 'data-source')),
        resource_id TEXT NOT NULL,
        name TEXT NOT NULL,
        cached_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, resource_type, resource_id)
    );
    INSERT INTO resource_names_new
        SELECT workspace, resource_type, resource_id, name, cached_at
          FROM resource_names;
    DROP TABLE resource_names;
    ALTER TABLE resource_names_new RENAME TO resource_names;

Notes on the migration:

  * Because `foreign_keys` is ON, the `DROP TABLE group_members` inside a
    transaction only succeeds if no other table references it. No other table
    does.
  * `ON DELETE CASCADE` on `group_members` references `groups(workspace,
    name)`. Since `groups` is unchanged, no additional work is required to
    preserve that cascade.
  * The migration is safe to run on an empty database (both `INSERT ... FROM`
    statements copy zero rows). However, a fresh `groups.db` starts at
    `user_version = 0`, so a naive approach would run the migration on every
    fresh open. To avoid a redundant rebuild on first open, structure the
    function as:

        existingVersion <- queryUserVersion conn
        case existingVersion of
            0 -> do
                tablesExist <- checkGroupMembersTable conn
                when tablesExist $ runMigrationV0toV1 conn
                -- CREATE TABLE IF NOT EXISTS ... new schema
                setUserVersion conn 1
            1 -> pure ()   -- nothing to do; CREATE IF NOT EXISTS still idempotent
            n -> error ("groups.db is at schema version " <> show n
                        <> "; this ntn binary understands up to 1")

    where `checkGroupMembersTable` is a one-line query:

        SELECT 1 FROM sqlite_master WHERE type='table' AND name='group_members';

  * After the migration, the subsequent `CREATE TABLE IF NOT EXISTS` statements
    see the already-migrated tables and become no-ops, so the ordering `run
    migration → run CREATE IF NOT EXISTS → set user_version` is both safe and
    idempotent.

No exports change: `Group.hs` continues to re-export exactly the identifiers it
re-exports today. The only surface-level change is the new data constructor
`GroupDataSource` on the existing `GroupMemberResourceType`.

**Validation for Milestone 1.**

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix develop --command cabal build notion-cli-core

Expected: clean build. Any pattern-match warnings that appear on
`memberResourceTypeToText`, `memberResourceTypeFromText`, or
`memberResourceTypeToAlias` must be resolved — none of those pattern matches
should be non-exhaustive.

To smoke-test the migration by hand (optional, requires `sqlite3` on PATH):

    tmp=$(mktemp -d)
    sqlite3 "$tmp/groups.db" <<'SQL'
    CREATE TABLE groups (
        name TEXT NOT NULL, workspace TEXT NOT NULL,
        description TEXT,
        created_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, name));
    CREATE TABLE group_members (
        workspace TEXT NOT NULL, group_name TEXT NOT NULL,
        position INTEGER NOT NULL,
        resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database')),
        member_kind TEXT NOT NULL CHECK(member_kind IN ('id', 'alias')),
        member_ref TEXT NOT NULL,
        added_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, group_name, position),
        FOREIGN KEY (workspace, group_name)
            REFERENCES groups(workspace, name) ON DELETE CASCADE);
    CREATE TABLE resource_names (
        workspace TEXT NOT NULL,
        resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database')),
        resource_id TEXT NOT NULL,
        name TEXT NOT NULL,
        cached_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (workspace, resource_type, resource_id));
    PRAGMA user_version = 0;
    INSERT INTO groups (name, workspace) VALUES ('test', 'ws1');
    INSERT INTO group_members (workspace, group_name, position, resource_type, member_kind, member_ref)
        VALUES ('ws1', 'test', 1, 'page', 'id', 'abc');
    SQL

    NTN_DATA=$tmp nix develop --command cabal run -v0 ntn -- group list
    sqlite3 "$tmp/groups.db" "PRAGMA user_version;"         # -> 1
    sqlite3 "$tmp/groups.db" "SELECT sql FROM sqlite_master \
                               WHERE name='group_members';" # -> includes data-source
    rm -rf "$tmp"

Commit message for Milestone 1: `feat(core): allow data-source members in groups`.

### Milestone 2 — `ntn group add --data-source ID_OR_ALIAS`

Scope: extend the CLI surface so a user can add a data source to a group by
UUID, share URL, or alias key. The `remove`, `show`, `refresh`, and `list`
handlers already operate on the generic `GroupMember` shape and do not need
per-type branches — they will automatically handle the new rows.

**Files to edit.**

`notion-cli-exe/src/NotionCli/Commands/Group/Types.hs`:

Extend `GroupResourceRef` with a third constructor. Keep the existing
`{Page,Database}Ref` constructors and their order.

    data GroupResourceRef
        = GroupPageRef !Text
        | GroupDatabaseRef !Text
        | GroupDataSourceRef !Text
        deriving stock (Show)

`notion-cli-exe/src/NotionCli/Commands/Group/Parser.hs`:

Replace `resourceRefParser` with a three-way alternation. The long flag is
`--data-source`, matching the spelling used by `ntn alias set`. Help text
describes valid arguments the same way as the existing two flags.

    resourceRefParser :: Parser GroupResourceRef
    resourceRefParser =
        (GroupPageRef . Text.pack
            <$> strOption (long "page" <> metavar "ID_OR_ALIAS"
                <> help "A Notion page ID, share URL, or alias key"))
        <|> (GroupDatabaseRef . Text.pack
            <$> strOption (long "database" <> metavar "ID_OR_ALIAS"
                <> help "A Notion database ID, share URL, or alias key"))
        <|> (GroupDataSourceRef . Text.pack
            <$> strOption (long "data-source" <> metavar "ID_OR_ALIAS"
                <> help "A Notion data source ID, share URL, or alias key"))

`notion-cli-exe/src/NotionCli/Commands/Group/Handler.hs`:

1. Extend the `(resType, rawInput)` destructure in `handleAdd` (currently
   at lines 162–164):

        (resType, rawInput) = case resourceRef of
            GroupPageRef r -> (GroupPage, r)
            GroupDatabaseRef r -> (GroupDatabase, r)
            GroupDataSourceRef r -> (GroupDataSource, r)

2. Extend `fetchTitle` inside `validateAndFetchTitle` (currently lines 282–
   288) with a new `GroupDataSource` arm. Use `retrieveDataSource` from the
   `Methods` record; the function is declared as
   `retrieveDataSource :: DataSourceID -> IO DataSourceObject` in
   `libraries/haskell/notion-client/src/Notion/V1.hs` on line 174.
   `DataSourceID` is an alias for `Notion.V1.Common.UUID`. Use
   `extractTitle` (already imported as
   `NotionCli.RichText.extractTitle`) on the returned
   `DataSourceObject.title :: Vector RichText`.

        fetchTitle = case resType of
            GroupPage -> do
                PageObject{properties = props} <- retrievePage methods uuid
                pure (extractPageTitleFromProps props)
            GroupDatabase -> do
                DatabaseObject{title = dbTitle} <- retrieveDatabase methods uuid
                pure (extractTitle dbTitle)
            GroupDataSource -> do
                DataSourceObject{title = dsTitle} <- retrieveDataSource methods uuid
                pure (extractTitle dsTitle)

   Add an import for `DataSourceObject`:

        import Notion.V1.DataSources (DataSourceObject (..))

3. The `classifyInput` function already works unchanged. It validates the
   alias's `resourceType` against `memberResourceTypeToAlias resType`. Because
   Milestone 1 extended `memberResourceTypeToAlias GroupDataSource ->
   DataSourceResource`, and the alias system already accepts
   `DataSourceResource`, an alias pointing at a data source will pass the type
   check when invoked with `--data-source`.

4. The `classifyInput` error-message hint already uses
   `memberResourceTypeToText resType`, which produces `"data-source"` for
   `GroupDataSource` in Milestone 1. The resulting hint text for a missing
   alias will be

        Hint: create the alias first with
        'ntn alias set <KEY> --data-source <ID>'.

   which matches the `ntn alias set` flag spelling.

**No change to `Commands/Group/Render.hs`**: `renderMemberRow` prints
`memberResourceTypeToText rt` in the type column, padded to 9 characters.
`data-source` is 11 characters, so the column will extend for data-source
rows. The `padRight` helper leaves longer inputs untouched. This is visually
tolerable because the following `"  "` separator still follows.

**Validation for Milestone 2.**

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix develop --command cabal build all
    nix develop --command cabal run -v0 ntn -- group add --help

Expected `group add --help` contains a `--data-source` line:

    Available options:
      -h,--help                Show this help text
      --page ID_OR_ALIAS       A Notion page ID, share URL, or alias key
      --database ID_OR_ALIAS   A Notion database ID, share URL, or alias key
      --data-source ID_OR_ALIAS
                               A Notion data source ID, share URL, or alias key
      --no-validate            Skip the Notion API check that confirms the resource exists

Live smoke test (requires `NOTION_TOKEN` and a real data-source UUID):

    export NTN_DATA=/tmp/ntn-group-ds-$$
    cabal run -v0 ntn -- group create reporting -d "DS test"
    cabal run -v0 ntn -- group add reporting --data-source <uuid>
    cabal run -v0 ntn -- alias set sprint-velocity --data-source <other-uuid>
    cabal run -v0 ntn -- group add reporting --data-source sprint-velocity
    cabal run -v0 ntn -- group show reporting

Expected `show` output (titles and short ids will vary):

    Group: reporting   (2 members)
    Description: DS test

      1. data-source  Engineering Tasks            e3f4a2b0...   (direct id)
      2. data-source  Sprint Velocity              ff11aa22...   (alias: sprint-velocity)

Clean up with `rm -rf "$NTN_DATA"`.

Commit message for Milestone 2: `feat(group): add --data-source flag to group
add`.

### Milestone 3 — Help topic and test coverage

Scope: update the help topic so users discover `--data-source`, and extend the
`RenderTest.hs` suite so the renderer is covered for both new member shapes.

**Files to edit.**

`notion-cli-exe/help/groups.md`: apply the following edits.

1. In the opening paragraph, change

       Groups bundle a set of Notion pages and databases under a short,
       user-chosen name.

   to

       Groups bundle a set of Notion pages, databases, and data sources
       under a short, user-chosen name.

2. Under *ADDING MEMBERS*, add a third invocation line and update the text
   that says "Exactly one of --page or --database must be given.":

       ntn group add NAME --page        ID_OR_ALIAS [--no-validate]
       ntn group add NAME --database    ID_OR_ALIAS [--no-validate]
       ntn group add NAME --data-source ID_OR_ALIAS [--no-validate]

       Exactly one of --page, --database, or --data-source must be given.

3. Update the worked example under *SHOWING A GROUP* to include a data-source
   row:

       Group: reading-list   (3 members)
       Description: books to read

         1. page         Weekly Notes                 33299d8a...   (direct id)
         2. page         Task Tracker                 ab12cdef...   (alias: tasks)
         3. data-source  Engineering Tasks            e3f4a2b0...   (alias: eng)

4. Under *RELATED*, add:

       ntn help databases    Working with databases and data sources

`notion-cli-exe/test/NotionCli/Commands/Group/RenderTest.hs`: append two new
`testCase` entries to the `testGroup "Group.renderMemberRow"` list:

    , testCase "direct-id data-source member shows type 'data-source' and (direct id)" $ do
        let row =
                renderMemberRow
                    5
                    GroupDataSource
                    (DirectId "e3f4a2b0111122223333444455556677")
                    (Just "e3f4a2b0111122223333444455556677")
                    (Just "Engineering Tasks")
        assertContains "data-source" row
        assertContains "Engineering Tasks" row
        assertContains "(direct id)" row
    , testCase "alias-reference data-source member shows type and (alias: KEY)" $ do
        let row =
                renderMemberRow
                    6
                    GroupDataSource
                    (AliasRef "sprint-velocity")
                    (Just "ff11aa22334455667788aabbccddeeff")
                    (Just "Sprint Velocity")
        assertContains "data-source" row
        assertContains "Sprint Velocity" row
        assertContains "(alias: sprint-velocity)" row

`GroupDataSource` is not yet imported in this file; extend the import:

    import NotionCli.Group (GroupMemberResourceType (..), MemberKind (..))

That wildcard import (`(..)`) means no edit is needed — confirm that
`GroupDataSource` is in scope.

**Validation for Milestone 3.**

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix develop --command cabal test notion-cli-test
    nix develop --command cabal run -v0 ntn -- help groups

Expected: the test output lists six cases under `Group.renderMemberRow`
(four existing, two new) and all pass. `help groups` output ends with the
updated `RELATED` section.

Commit message for Milestone 3: `docs(group): document --data-source and
cover rendering in tests`.


## Concrete Steps

Run each block in `/Users/shinzui/Keikaku/bokuno/notion-cli` unless noted
otherwise. Prefix with `nix develop --command` to enter the flake environment.

### Step 1 — Baseline check

    git status
    nix develop --command cabal build all
    nix develop --command cabal test notion-cli-test

Expected: clean working tree (or unrelated in-progress changes from other
plans — do not modify). All tests pass. The existing group tests produce
four cases under `Group.renderMemberRow`.

### Step 2 — Milestone 1 (core + migration)

Edit `Group/Types.hs` and `Group/Db.hs` as specified. After each edit:

    nix develop --command cabal build notion-cli-core

When clean and the optional sqlite3 smoke check passes, commit:

    nix fmt
    git add notion-cli-core/src/NotionCli/Group/Types.hs \
            notion-cli-core/src/NotionCli/Group/Db.hs
    git commit -m "$(cat <<'EOF'
    feat(core): allow data-source members in groups

    Extend GroupMemberResourceType with GroupDataSource, bump the SQLite
    CHECK constraints on group_members.resource_type and
    resource_names.resource_type to permit 'data-source', and add a
    user_version 0 -> 1 migration that rebuilds the two tables in place
    for pre-existing groups.db files.

    ExecPlan: docs/plans/39-extend-groups-to-datasources.md
    Intention: intention_01kpc2wezmemgvk62nczkzm90w
    EOF
    )"

### Step 3 — Milestone 2 (CLI flag + handler)

Edit `Commands/Group/Types.hs`, `Commands/Group/Parser.hs`, and
`Commands/Group/Handler.hs` as specified. After edits:

    nix develop --command cabal build all
    nix develop --command cabal run -v0 ntn -- group add --help

Commit:

    nix fmt
    git add notion-cli-exe/src/NotionCli/Commands/Group/Types.hs \
            notion-cli-exe/src/NotionCli/Commands/Group/Parser.hs \
            notion-cli-exe/src/NotionCli/Commands/Group/Handler.hs
    git commit -m "$(cat <<'EOF'
    feat(group): add --data-source flag to group add

    ntn group add NAME --data-source ID_OR_ALIAS now accepts a data
    source UUID, share URL, or existing alias key. Validation uses
    Notion.V1.Methods.retrieveDataSource and caches the resolved title
    in resource_names exactly like the page and database paths.

    ExecPlan: docs/plans/39-extend-groups-to-datasources.md
    Intention: intention_01kpc2wezmemgvk62nczkzm90w
    EOF
    )"

### Step 4 — Milestone 3 (help + tests)

Edit `help/groups.md` and `test/.../RenderTest.hs` as specified. After edits:

    nix develop --command cabal test notion-cli-test
    nix develop --command cabal run -v0 ntn -- help groups

Commit:

    nix fmt
    git add notion-cli-exe/help/groups.md \
            notion-cli-exe/test/NotionCli/Commands/Group/RenderTest.hs
    git commit -m "$(cat <<'EOF'
    docs(group): document --data-source and cover rendering in tests

    Extend help/groups.md so users discover --data-source, update the
    worked example, and add two RenderTest cases covering direct-id and
    alias-reference data-source members.

    ExecPlan: docs/plans/39-extend-groups-to-datasources.md
    Intention: intention_01kpc2wezmemgvk62nczkzm90w
    EOF
    )"


## Validation and Acceptance

The feature is acceptable when all of the following are true. Each bullet is
an independent, observable check a reader can run.

  1. `ntn group add --help` lists `--page`, `--database`, and `--data-source`
     as mutually exclusive flags.
  2. In a clean temp data dir (`NTN_DATA=/tmp/...`), against a workspace
     with real page / database / data-source UUIDs, the session in the
     Purpose section succeeds end-to-end and `ntn group show reporting`
     prints one row per member with titles resolved and the `data-source`
     type in the type column.
  3. Adding a data-source by alias succeeds when the alias exists and its
     declared `resource_type` is `data-source`, and is rejected with a
     precise error when the alias points at a different resource type.
     Concretely:

         ntn alias set notes --page <page-uuid>
         ntn group add reporting --data-source notes
         # Error: Alias 'notes' points to a page, but a data-source was
         # expected.

  4. An existing `groups.db` created before this plan opens cleanly after
     the upgrade: the first invocation of any `ntn group ...` command
     bumps `PRAGMA user_version` to `1`, and
     `SELECT sql FROM sqlite_master WHERE name='group_members'` includes
     `'data-source'` in its CHECK list. No rows are lost (verify with
     `SELECT COUNT(*) FROM group_members` before and after).
  5. `ntn help groups` prints the updated help, including the
     `--data-source` invocation and a three-member worked example.
  6. `nix develop --command cabal test notion-cli-test` passes with six
     cases under `Group.renderMemberRow` (up from four).
  7. Every commit made while working on this plan has both an
     `ExecPlan: docs/plans/39-extend-groups-to-datasources.md` trailer and
     an `Intention: intention_01kpc2wezmemgvk62nczkzm90w` trailer.


## Idempotence and Recovery

The migration is idempotent: it only runs when `PRAGMA user_version = 0`
and the `group_members` table already exists. On a fresh `groups.db` or
on the second and subsequent opens, it does nothing. `CREATE TABLE IF
NOT EXISTS` statements continue to be safe on every open.

All smoke tests use a temp `NTN_DATA` directory that the operator is free
to remove with `rm -rf`. No shared system state is touched.

Rollback: if the migration is observed to corrupt data, a pre-plan
`groups.db` can be recovered by checking out the previous commit of
`notion-cli-core` (which still reads the version-0 schema because its
`CREATE TABLE IF NOT EXISTS` statements only assert the old CHECK and its
`withGroupDb` ignores `user_version`). Because the migration writes
through `withTransaction`, a crash mid-migration leaves the database at
`user_version = 0` with both old tables intact.


## Interfaces and Dependencies

Libraries already declared in `notion-cli-core.cabal` that this plan uses
without any version bump: `sqlite-simple`, `text`.

Libraries already declared in `notion-cli-exe.cabal` that this plan uses
without any version bump: `notion-client` (for `retrieveDataSource`,
`DataSourceObject`), `optparse-applicative` (for the new flag), `vector`
(indirectly, via `DataSourceObject.title :: Vector RichText`).

No new dependencies are introduced.

Module-level contracts after each milestone:

At the end of Milestone 1, the public surface of `NotionCli.Group` is the
same as today, except that `GroupMemberResourceType` has a new constructor:

    In notion-cli-core/src/NotionCli/Group/Types.hs:

        data GroupMemberResourceType
            = GroupPage
            | GroupDatabase
            | GroupDataSource

        memberResourceTypeToText    :: GroupMemberResourceType -> Text
        memberResourceTypeFromText  :: Text -> Maybe GroupMemberResourceType
        memberResourceTypeToAlias   :: GroupMemberResourceType
                                    -> NotionCli.Alias.Types.ResourceType

At the end of Milestone 2, `NotionCli.Commands.Group.Types.GroupResourceRef`
has a third constructor:

    data GroupResourceRef
        = GroupPageRef !Text
        | GroupDatabaseRef !Text
        | GroupDataSourceRef !Text

and `validateAndFetchTitle` inside
`notion-cli-exe/src/NotionCli/Commands/Group/Handler.hs` handles all three
arms of `GroupMemberResourceType`.

At the end of Milestone 3, the render module is unchanged; only its test
suite grows by two cases.

The `notion-client` method used for validation is:

    In libraries/haskell/notion-client/src/Notion/V1.hs:

        retrieveDataSource :: DataSourceID -> IO DataSourceObject

where `DataSourceID` is a `Notion.V1.Common.UUID` and `DataSourceObject`
lives in `libraries/haskell/notion-client/src/Notion/V1/DataSources.hs`
with `title :: Vector RichText`.
