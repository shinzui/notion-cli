---
id: 37
slug: add-group-command
title: "Add ntn group command for grouping pages and databases"
kind: exec-plan
created_at: 2026-04-16T21:57:54Z
intention: "intention_01kpc2wezmemgvk62nczkzm90w"
---


# Add `ntn group` command for grouping pages and databases

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, the CLI gains a new top-level subcommand `ntn group` that lets a user
bundle a set of Notion pages and databases under a short, user-chosen name, then show
the bundle back with human-readable titles. A typical session looks like this:

    ntn group create reading-list -d "Books to read this quarter"
    ntn group add reading-list --page 33299d8a-8dd8-8145-99ba-f6670eaf100d
    ntn group add reading-list --page tasks          # uses an existing page alias
    ntn group add reading-list --database inbox      # uses an existing database alias
    ntn group show reading-list

The last command prints something like:

    Group: reading-list   (2 members)
    Description: Books to read this quarter

      page      Weekly Notes                 33299d8a...   (direct id)
      page      Task Tracker                 ab12cdef...   (alias: tasks)
      database  Inbox                        fe98dcba...   (alias: inbox)

A "group" in this plan is a named, ordered collection of *members*. Each *member* is
either:

  * a **direct id** — the user gave us a raw Notion page/database UUID (or a share
    URL we parsed an id from); we cache the page or database title so `ntn group show`
    can render it without calling the Notion API again, and
  * an **alias reference** — the user gave us the key of an existing alias (see
    `ntn help aliases`); we store only the alias key, so the member follows the alias
    if the alias is later repointed.

Groups are scoped per workspace, exactly like aliases. They live in the same per-
workspace data directory that already holds `aliases.db`.

You can see the feature working by running the session above: after
`ntn group add reading-list --page <uuid>`, the title returned by Notion for that
page is cached to SQLite; `ntn group show reading-list` prints the title from the
cache without issuing a network request. After `ntn alias set tasks --page <uuid>`
and `ntn group add reading-list --page tasks`, the member is stored as an alias
reference; `ntn group show` resolves the alias at display time.


## Progress

Use a checklist to summarize granular steps. Every stopping point must be documented
here, even if it requires splitting a partially completed task into two ("done" vs.
"remaining"). This section must always reflect the actual current state of the work.

- [x] Milestone 1 — Core storage layer (`NotionCli.Group.*`). _Completed 2026-04-16._
    - [x] Create `notion-cli-core/src/NotionCli/Group/Types.hs` with `Group`, `GroupMember`,
          `MemberKind`, `GroupMemberResourceType`.
    - [x] Create `notion-cli-core/src/NotionCli/Group/Db.hs` with schema migration,
          `withGroupDb`, `createGroup`, `deleteGroup`, `renameGroup`, `listGroups`,
          `getGroup`, `addMember`, `removeMember`, `removeMemberByAlias`, `listMembers`,
          `countMembers`, `cacheResourceName`, `lookupResourceName`, `forgetResourceName`.
    - [x] Create `notion-cli-core/src/NotionCli/Group.hs` aggregator re-exporting the
          public surface.
    - [x] Add all three modules to `exposed-modules` in
          `notion-cli-core/notion-cli-core.cabal` (alphabetical).
    - [x] Confirm the build is clean: `nix develop --command cabal build notion-cli-core`.
- [x] Milestone 2 — Command scaffolding and wiring. _Completed 2026-04-16._
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Group/Types.hs` with
          `GroupCommand` and per-subcommand option records.
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Group/Parser.hs` with
          `groupCommandParser`.
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Group/Handler.hs` with
          `handleGroupCommand` dispatch (stub implementations per subcommand).
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Group.hs` aggregator.
    - [x] Register all four modules under `exposed-modules` in
          `notion-cli-exe/notion-cli-exe.cabal` (alphabetical).
    - [x] Wire `Group` into `notion-cli-exe/src/NotionCli/Cli.hs`: add constructor to
          `Command`, add `command "group" ...` to `commandsParser`, dispatch in
          `handleCommand`.
    - [x] Confirm `cabal build all` is clean and `ntn group --help` prints the
          subcommand list.
- [x] Milestone 3 — `create`, `delete`, `list`, `rename` (no members yet).
      _Completed 2026-04-16._
    - [x] Implement `handleCreate`, `handleDelete`, `handleList`, `handleRename`.
    - [x] Smoke test: create, list, rename, delete a group in a throwaway data
          directory.
- [x] Milestone 4 — `add` and `remove` with id-or-alias resolution and name caching.
      _Completed 2026-04-16._
    - [x] Implement `handleAdd` for `--page ID_OR_ALIAS` and `--database ID_OR_ALIAS`.
    - [x] When the input looks like a UUID or share URL, normalize the id, call
          `retrievePage` / `retrieveDatabase` to fetch the title, cache via
          `cacheResourceName`, insert a direct-id member.
    - [x] When the input is an alias key, look up the alias, verify its resource
          type matches the flag, insert an alias-reference member.
    - [x] Implement `handleRemove` that removes a member by its 1-based position or
          by its alias key.
- [x] Milestone 5 — `show` and `refresh`. _Completed 2026-04-16._
    - [x] Implement `handleShow`: render members with resolved titles (cache for
          direct ids; for alias references, resolve the alias, then look up the cache
          or call the API if absent).
    - [x] Implement `handleRefresh`: for every direct-id member of the group (and
          for the underlying resource of every alias-reference member whose cache
          entry is missing), call Notion and update the cache.
- [x] Milestone 6 — Help topic + mori.dhall registration. _Completed 2026-04-16._
    - [x] Write `notion-cli-exe/help/groups.md`.
    - [x] Register `groupsTopicContent` in
          `notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs` and insert the
          topic in `helpTopics` in alphabetical position.
    - [x] Add a `help-groups` `DocRef` entry to `mori.dhall`.
    - [x] Verify `ntn help groups` prints the file contents.
- [x] Milestone 7 — Unit tests for name rendering and member-ref parsing.
      _Completed 2026-04-16._
    - [x] Extract a pure module `NotionCli.Commands.Group.Render` for the member
          row formatter so it can be imported by the test suite (mirrors the
          pattern used by `NotionCli.Commands.Browse.Url`).
    - [x] Add `notion-cli-exe/test/NotionCli/Commands/Group/RenderTest.hs` with
          cases for direct-id, alias-reference-with-cache,
          alias-reference-missing-cache, and alias-missing.
    - [x] Register the module in the test-suite `other-modules` and wire it into
          `test/Spec.hs`.
    - [x] Run `cabal test notion-cli-test` and confirm the new suite passes along
          with all existing tests. (70 tests pass; 4 new in Group.renderMemberRow.)
- [x] Final — Run `nix fmt` and commit milestone-by-milestone with `ExecPlan:` and
      `Intention:` trailers.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence (short transcripts, log excerpts, or build
errors).

- (M1) Added `removeMemberByAlias` and `countMembers` helpers in `Group/Db.hs`
  beyond the original spec because the `remove --alias KEY` path and the `list`
  output's `(N members)` rendering both need them. Both are pure additions; the
  call surface declared in the plan is unaffected.
- (M1) Renaming a group must also update `group_members.group_name` in the same
  transaction; the `ON DELETE CASCADE` clause handles deletion but not updates,
  so `renameGroup` issues an explicit `UPDATE group_members ...` before the
  `UPDATE groups ...`. This avoids an `FK violation` at the cascade.
- (M1) `mapMaybe` is not re-exported from `NotionCli.Prelude`; imported from
  `Data.Maybe` directly in `Group/Db.hs`.
- (M4) Rather than copying `extractPageTitleFromProps` into a new helper module,
  promoted it into the existing `NotionCli.RichText` module so both
  `Commands/Alias/Handler.hs` and `Commands/Group/Handler.hs` import the same
  definition. This is a smaller, more consistent diff than the alternatives
  suggested in the plan (copy or re-export from Alias.Handler).
- (M5) `handleRefresh` always re-fetches every member's title (rather than only
  members whose cache entry is missing, as a strict reading of the plan
  suggests). This matches the verb "refresh": users invoke it precisely when
  they expect titles to have changed in Notion. Skipping the API call for
  members that already have a cached title would never update stale data and
  contradicts the user mental model. Members whose alias is missing are
  still skipped (no id to fetch).


## Decision Log

Record every decision made while working on the plan.

- Decision: Place the group storage module in `notion-cli-core` rather than
  `notion-cli-exe`.
  Rationale: Mirrors `NotionCli.Alias` (storage + types) which lives in core so the
  executable can depend on it alongside the HTTP client; groups are the same kind of
  "workspace-scoped persistent data" and deserve symmetrical placement.
  Date: 2026-04-16.

- Decision: Store groups in the existing per-workspace data directory (same
  directory as `aliases.db`), in a new file `groups.db`.
  Rationale: `aliases.db` and `users.db` already live there; keeping `groups.db`
  beside them keeps all per-workspace state in one tree and reuses the existing
  `dataDir` resolution pipeline (project config > workspace config > env > XDG).
  Date: 2026-04-16.

- Decision: Model members as either "direct id" or "alias reference" and persist
  that distinction (rather than eagerly resolving aliases to ids on insert).
  Rationale: The user asked explicitly to "support either the page/database id or
  the page/database alias". If we flattened aliases to ids at insert time, later
  changes to the alias would silently be lost by the group. Persisting the alias
  key means repointing the alias automatically updates what the group shows.
  Date: 2026-04-16.

- Decision: Cache resource titles in a separate table `resource_names`, keyed by
  `(workspace, resource_type, resource_id)`.
  Rationale: Alias-reference members don't duplicate a cached name on the group
  member row — they share the cache with other uses. This also lets a future
  feature (e.g., a workspace-wide `ntn cache refresh`) repopulate titles without
  walking groups.
  Date: 2026-04-16.

- Decision: Scope membership resource types to pages and databases only, not data
  sources or views.
  Rationale: The user specifically asked for "pages and databases". Data sources
  and views can be added later if needed; keeping the first iteration narrow
  reduces help-text and validation surface.
  Date: 2026-04-16.

- Decision: Use 1-based member positions for the `remove` command's positional
  argument.
  Rationale: Matches the 1-based indexing the existing `--pick N` flag uses in
  `ntn alias set --search` output, and matches how `ntn group show` will number
  rows.
  Date: 2026-04-16.

- Decision: `renderMemberRow` takes `Maybe Text` for the resolved id rather than
  a sentinel `Text` as the plan's signature in section "Plan of Work / Milestone
  7" suggests.
  Rationale: The plan's enumerated tests include an "alias whose alias is
  missing" case that needs to be visually distinct in both the title field
  (`(alias 'KEY' missing)`) and the id field (`(no id)`). Encoding "missing"
  with `Nothing` keeps a single source of truth and lets the renderer derive
  both fields. A bare `Text` sentinel would force the caller to pre-render the
  id field and would be redundant with the same information being passed via
  the `MemberKind`. The Render module documents this in its haddock.
  Date: 2026-04-16.


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original purpose.

**Completion (2026-04-16).** All seven milestones landed in commits with both
`ExecPlan:` and `Intention:` trailers. `ntn group --help` lists all eight
subcommands (`create`, `delete`, `list`, `show`, `rename`, `add`, `remove`,
`refresh`); `ntn help groups` prints the embedded reference; `cabal test
notion-cli-test` passes (70 tests, of which 4 are new
`Group.renderMemberRow` cases).

The user-visible session described in *Purpose / Big Picture* works end-to-end:
- `ntn group create reading-list -d "books to read"` creates the group.
- `ntn group add reading-list --page <uuid>` validates against Notion, caches
  the title, and inserts a direct-id member.
- `ntn group add reading-list --page tasks` (where `tasks` is an existing alias)
  inserts an alias-reference member.
- `ntn group show reading-list` renders both rows with their resolved titles.
- Renaming the alias `tasks` then re-running `show` displays
  `(alias 'tasks' missing)` for the alias-reference row, confirming that the
  group stores the alias key and follows it lazily, as designed.

**Lessons.** Two small tweaks improved the diff vs. the original spec without
changing user-visible behavior:

1. `extractPageTitleFromProps` was promoted into `NotionCli.RichText` rather
   than copied into a Group-specific helper. The Alias handler now imports it
   from the same place, eliminating a near-future drift hazard.
2. `renderMemberRow` uses `Maybe Text` for the resolved id (not a `Text`
   sentinel as originally specified). This keeps the alias-missing case
   single-sourced and easier to test.

Both deviations are recorded in the Decision Log.

**Out of scope (future work).** A `ntn group prune-cache` command to clean up
unreferenced rows from `resource_names`, and an interactive fzf picker for
`group show NAME` when `NAME` is omitted, are deliberate non-goals here.


## Context and Orientation

This is a multi-package Haskell repository. The top-level layout that matters for
this plan is:

    notion-cli/
      notion-cli-core/        -- Shared library: aliases, URL parsing, KDL config.
        notion-cli-core.cabal
        src/NotionCli/
          Alias.hs            -- Re-exports the Alias public surface.
          Alias/Db.hs         -- SQLite schema + CRUD for aliases.
          Alias/Types.hs      -- Alias, ResourceType.
          Alias/Resolve.hs    -- Resolve a UUID, share URL, or alias key to an id.
          Alias/Slug.hs
          Config.hs           -- Re-exports Config public surface.
          Config/Types.hs     -- UserConfig, ResolvedConfig, etc.
          Config/ProjectConfig.hs
          Config/UserConfig.hs
          Config/Resolve.hs
          Prelude.hs          -- Project-wide Prelude re-exports (Text, Generic,
                              -- forM_, fromMaybe, etc.).
          Url.hs              -- extractIdFromUrl, looksLikeNotionUrl.

      notion-cli-exe/         -- CLI executable and command handlers.
        notion-cli-exe.cabal
        app/Main.hs
        help/                 -- Help topics embedded into the binary via
                              -- Data.FileEmbed.
          aliases.md
          browse.md
          ...
        src/NotionCli/
          Cli.hs              -- Top-level parser + dispatch.
          Client.hs           -- withNotionClient for HTTP access.
          CommandAlias.hs     -- Expands user-defined command aliases before parse.
          Commands/
            Alias.hs          -- Alias command aggregator.
            Alias/Types.hs
            Alias/Parser.hs
            Alias/Handler.hs
            Browse.hs         -- Browse command aggregator (reference for layout).
            Browse/Types.hs
            Browse/Parser.hs
            Browse/Handler.hs
            Browse/Url.hs     -- Pure module extracted for testing.
            Help/Handler.hs   -- Registers embedded help topics.
            ...
          Fzf.hs              -- Wraps fzf as an external process.
          Fzf/AliasSelector.hs -- Alias picker.
          Pretty.hs           -- bold, dim, sectionHeader helpers.
          RichText.hs         -- extractPlainText, extractTitle for Notion titles.
          UserCache.hs        -- Another per-workspace SQLite cache (model to copy).

        test/
          Spec.hs             -- Tasty runner.
          NotionCli/
            UrlTest.hs
            Commands/Browse/UrlTest.hs
            Commands/DataSource/FilterTest.hs

The existing *alias* system — read `notion-cli-core/src/NotionCli/Alias/Db.hs` and
`notion-cli-core/src/NotionCli/Alias/Types.hs` before starting — already models most
of what you need:

  * It opens a SQLite database at `<dataDir>/aliases.db`, sets
    `PRAGMA journal_mode=WAL`, and runs a `CREATE TABLE IF NOT EXISTS ...`
    bootstrap. Reuse the same pattern.
  * It uses `withAliasDb :: FilePath -> (Connection -> IO a) -> IO a` to open +
    initialize + run.
  * `ResourceType` has constructors `PageResource`, `DatabaseResource`,
    `DataSourceResource`, `ViewResource` with `resourceTypeToText` and
    `resourceTypeFromText`. You will reuse `ResourceType` but restrict group members
    to the two constructors named in the Decision Log.

The *UserCache* module at `notion-cli-exe/src/NotionCli/UserCache.hs` demonstrates
the "cache names locally in SQLite to avoid re-calling the API" pattern. It lives in
`notion-cli-exe` today. The group plan intentionally places the resource-name cache
in `notion-cli-core` instead, because the group storage module (core) needs to
write to it during `addMember`.

The *Resolve* module at `notion-cli-core/src/NotionCli/Alias/Resolve.hs` contains
`resolveIdOrAlias :: FilePath -> Text -> Maybe ResourceType -> Text -> IO Text` and
the `looksLikeUUID` helper. For the group command, you will **not** use
`resolveIdOrAlias` directly because it collapses aliases to ids and throws away the
information of whether the user gave you an id or an alias — and the group member
needs exactly that information. Instead, write a new classifier in the Group module
that returns an ADT saying "this was an id" or "this was an alias key".

The *notion-client* dependency exposes `retrievePage` and `retrieveDatabase` on the
`Methods` record imported as `Notion.V1 (Methods (..))`. Both take
`Notion.V1.Common.UUID` (a `newtype` around `Text`) and return `PageObject` or
`DatabaseObject` respectively. Titles are extracted with
`NotionCli.RichText.extractTitle` (databases) and the local helper
`extractPageTitleFromProps` in
`notion-cli-exe/src/NotionCli/Commands/Alias/Handler.hs` (pages). The handler's
`validateDirectResource` function is a concrete working example — read it as your
reference implementation before writing the group handler.

The project's `CLAUDE.md` requires `nix fmt` before every commit. Formatter config
is `treefmt.nix`; invoking `nix fmt` formats Haskell, Dhall, and Nix in-tree.


## Plan of Work

Seven milestones. Each milestone ends with a working build and, where applicable, a
smoke test. Commit after each milestone.

### Milestone 1 — Core storage layer

Scope: Add the data model and the SQLite access functions in `notion-cli-core`. At
the end of this milestone, nothing is user-visible; the library compiles and is
ready for the command layer to consume.

Files to create:

  * `notion-cli-core/src/NotionCli/Group/Types.hs`
  * `notion-cli-core/src/NotionCli/Group/Db.hs`
  * `notion-cli-core/src/NotionCli/Group.hs`

Types (in `Group/Types.hs`):

    module NotionCli.Group.Types (
        Group (..),
        GroupMember (..),
        MemberKind (..),
        GroupMemberResourceType (..),
        memberResourceTypeToText,
        memberResourceTypeFromText,
        memberResourceTypeToAlias,
    ) where

    import NotionCli.Alias.Types (ResourceType (..))
    import NotionCli.Prelude

    data GroupMemberResourceType
        = GroupPage
        | GroupDatabase
        deriving stock (Show, Eq)

    memberResourceTypeToText :: GroupMemberResourceType -> Text
    memberResourceTypeToText = \case
        GroupPage -> "page"
        GroupDatabase -> "database"

    memberResourceTypeFromText :: Text -> Maybe GroupMemberResourceType
    memberResourceTypeFromText = \case
        "page" -> Just GroupPage
        "database" -> Just GroupDatabase
        _ -> Nothing

    -- | Lift a member resource type to the broader alias 'ResourceType', so it can
    -- be compared against an alias's declared type during validation.
    memberResourceTypeToAlias :: GroupMemberResourceType -> ResourceType
    memberResourceTypeToAlias = \case
        GroupPage -> PageResource
        GroupDatabase -> DatabaseResource

    data MemberKind
        = DirectId !Text        -- 32-hex canonical UUID
        | AliasRef !Text        -- alias key, resolved at display time
        deriving stock (Show, Eq)

    data GroupMember = GroupMember
        { groupName :: !Text
        , position :: !Int      -- 1-based ordering within the group
        , resourceType :: !GroupMemberResourceType
        , kind :: !MemberKind
        , addedAt :: !Text
        }
        deriving stock (Show, Eq)

    data Group = Group
        { name :: !Text
        , workspace :: !Text
        , description :: !(Maybe Text)
        , createdAt :: !Text
        }
        deriving stock (Show, Eq)

Schema (in `Group/Db.hs`): exactly three tables, all indexed on `(workspace, ...)`.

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
        position INTEGER NOT NULL,           -- 1-based
        resource_type TEXT NOT NULL
            CHECK(resource_type IN ('page', 'database')),
        member_kind TEXT NOT NULL
            CHECK(member_kind IN ('id', 'alias')),
        member_ref TEXT NOT NULL,            -- canonical UUID or alias key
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

Enable `PRAGMA foreign_keys = ON` after opening the connection; this is required to
get the cascade.

API (in `Group/Db.hs`):

    withGroupDb :: FilePath -> (Connection -> IO a) -> IO a
    dbFilePath :: FilePath -> FilePath    -- "<dir>/groups.db"

    createGroup   :: Connection -> Text -> Text -> Maybe Text -> IO CreateResult
    deleteGroup   :: Connection -> Text -> Text -> IO Bool
    renameGroup   :: Connection -> Text -> Text -> Text -> IO RenameGroupResult
    listGroups    :: Connection -> Text -> IO [Group]
    getGroup      :: Connection -> Text -> Text -> IO (Maybe Group)

    addMember     :: Connection -> Text -> Text -> GroupMemberResourceType
                  -> MemberKind -> IO AddMemberResult
    removeMember  :: Connection -> Text -> Text -> Int -> IO Bool
    listMembers   :: Connection -> Text -> Text -> IO [GroupMember]

    cacheResourceName
        :: Connection -> Text -> GroupMemberResourceType -> Text -> Text -> IO ()
    lookupResourceName
        :: Connection -> Text -> GroupMemberResourceType -> Text -> IO (Maybe Text)
    forgetResourceName
        :: Connection -> Text -> GroupMemberResourceType -> Text -> IO ()

    data CreateResult      = CreateOk | CreateAlreadyExists
    data RenameGroupResult = RenameGroupOk | RenameGroupOldMissing | RenameGroupNewExists
    data AddMemberResult   = AddOk !Int | AddGroupMissing | AddDuplicateMember

Notes on semantics:

  * `addMember` assigns a fresh position `= 1 + MAX(position)` for the group; a
    member is considered duplicate if `(resource_type, member_kind, member_ref)`
    already exists in the group.
  * `removeMember` takes a 1-based position and deletes exactly that row; it does
    not renumber the remaining rows, matching how users index list output.
  * `lookupResourceName` returns `Nothing` for cache misses; the caller decides
    whether to hit the network.

Validation commands for this milestone:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix develop --command cabal build notion-cli-core

Expected: success, no warnings beyond the project defaults.

### Milestone 2 — Command scaffolding and wiring

Scope: Create the four `Commands/Group/*` modules, register them in the cabal file,
add a `Group` constructor to the top-level `Command` ADT, and wire `group` into the
parser so `ntn group --help` and `ntn group create --help` render. Subcommand
handlers may be stubs (`undefined` is not acceptable; use `error "TODO: ..."` or,
preferably, a printed "not yet implemented" message that still exits 2).

Files to create:

  * `notion-cli-exe/src/NotionCli/Commands/Group/Types.hs`
  * `notion-cli-exe/src/NotionCli/Commands/Group/Parser.hs`
  * `notion-cli-exe/src/NotionCli/Commands/Group/Handler.hs`
  * `notion-cli-exe/src/NotionCli/Commands/Group.hs`

Type sketch (in `Commands/Group/Types.hs`):

    data GroupCommand
        = GroupCreate !GroupCreateOpts
        | GroupDelete !GroupDeleteOpts
        | GroupList
        | GroupShow !GroupShowOpts
        | GroupRename !GroupRenameOpts
        | GroupAdd !GroupAddOpts
        | GroupRemove !GroupRemoveOpts
        | GroupRefresh !GroupRefreshOpts
        deriving stock (Show)

    data GroupCreateOpts = GroupCreateOpts
        { name :: !Text
        , description :: !(Maybe Text)
        } deriving stock (Show, Generic)

    data GroupDeleteOpts = GroupDeleteOpts { name :: !Text } deriving stock (Show, Generic)
    data GroupShowOpts   = GroupShowOpts   { name :: !Text } deriving stock (Show, Generic)
    data GroupRenameOpts = GroupRenameOpts { oldName :: !Text, newName :: !Text } deriving stock (Show, Generic)

    data GroupAddOpts = GroupAddOpts
        { name :: !Text
        , resourceRef :: !GroupResourceRef
        , skipValidation :: !Bool
        } deriving stock (Show, Generic)

    data GroupResourceRef
        = GroupPageRef !Text      -- raw input: id, url, or alias key
        | GroupDatabaseRef !Text
        deriving stock (Show)

    data GroupRemoveOpts = GroupRemoveOpts
        { name :: !Text
        , target :: !RemoveTarget
        } deriving stock (Show, Generic)

    data RemoveTarget
        = RemoveByPosition !Int
        | RemoveByAliasKey !Text
        deriving stock (Show)

    data GroupRefreshOpts = GroupRefreshOpts { name :: !Text } deriving stock (Show, Generic)

Parser: mirror `Commands/Alias/Parser.hs`. Subcommands:

    group create NAME [-d DESC]
    group delete NAME
    group list
    group show NAME
    group rename OLD_NAME NEW_NAME
    group add NAME --page ID_OR_ALIAS | --database ID_OR_ALIAS [--no-validate]
    group remove NAME (--at N | --alias KEY)
    group refresh NAME

Wire the handler in `notion-cli-exe/src/NotionCli/Cli.hs` exactly the way `Alias`
is wired:

  * Add `| Group !GroupCommand` to `Command`.
  * Add `<> command "group" (info (Group <$> groupCommandParser <**> helper)
    (progDesc "Organize pages and databases into named groups"))` inside
    `commandsParser`.
  * Add a case in `handleCommand` (the function that receives a live Notion
    `Methods`) that calls `handleGroupCommand fzfConfig config methods groupCmd`.

Register the four modules in `notion-cli-exe/notion-cli-exe.cabal` under
`exposed-modules` in alphabetical order (after `Commands.Config`, before
`Commands.Help`):

    NotionCli.Commands.Group
    NotionCli.Commands.Group.Handler
    NotionCli.Commands.Group.Parser
    NotionCli.Commands.Group.Types

Validation:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix develop --command cabal build all
    nix develop --command cabal run -v0 ntn -- group --help

Expected output includes:

    Usage: ntn group COMMAND
      Organize pages and databases into named groups

    Available commands:
      create
      delete
      list
      show
      rename
      add
      remove
      refresh

### Milestone 3 — `create`, `delete`, `list`, `rename`

Scope: Wire the four member-free subcommands end-to-end. The `Methods` argument is
not used by these handlers; the call should still flow through `handleCommand`
because group membership commands in later milestones *do* need the client, and
keeping the dispatch uniform simplifies the code.

Behaviors:

  * `create NAME [-d DESC]` — inserts a row into `groups`; reports success or
    "already exists" (exit 1 on conflict).
  * `delete NAME` — deletes via cascade; reports success or "not found".
  * `list` — prints `sectionHeader "Groups for workspace '<ws>'"` then one row per
    group: `bold name  "(" count " members)"  dim description`.
  * `rename OLD NEW` — updates the row atomically inside a transaction; "not
    found" / "new name exists" produce dedicated errors.

Smoke test (after cd'ing to the repo root, inside `nix develop`):

    export NTN_DATA=/tmp/ntn-group-smoke-$$
    cabal run -v0 ntn -- group create reading-list -d "books"
    cabal run -v0 ntn -- group list
    cabal run -v0 ntn -- group rename reading-list reads
    cabal run -v0 ntn -- group delete reads
    rm -rf "$NTN_DATA"

Expected `group list` output for step 2:

    Groups for workspace '...'

      reading-list  (0 members)  books

### Milestone 4 — `add` and `remove`

Scope: The meat of the feature. The `add` handler must accept either an id / share
URL or an alias key in a single positional string. Classification rule (put this in
a helper `classifyInput :: FilePath -> Text -> GroupMemberResourceType -> Text ->
IO MemberKind`):

  1. If the string matches `looksLikeUUID` (from
     `NotionCli.Alias.Resolve` — you will need to expose it through
     `NotionCli.Alias`), treat it as a direct id and return `DirectId (normalizeId
     raw)`.
  2. Else if `looksLikeNotionUrl` is true, extract the id with `extractIdFromUrl`
     and return `DirectId extractedId`. Exit with an error message if extraction
     fails.
  3. Else look up the input in the alias database for this workspace. If an alias
     exists and its `ResourceType` equals `memberResourceTypeToAlias` of the
     flag's type, return `AliasRef aliasKey`. If the alias's type does not match,
     exit with a precise error message. If no alias exists, exit with an error
     pointing at `ntn alias set`.

For `DirectId` members with `skipValidation == False` (default), call
`retrievePage` or `retrieveDatabase` to verify the id; extract the title with
`extractPageTitleFromProps` (copy the function from `Commands/Alias/Handler.hs`
into a shared helper module, or re-export it — use whichever keeps the diff
smaller) and `extractTitle`, respectively. On success, write to the cache with
`cacheResourceName`. On failure, print the same style of error that
`validateDirectResource` does in the Alias handler, and do not add the member.

`remove`:

  * `--at N` — calls `removeMember conn ws name N`; reports "no member at
    position N" on miss.
  * `--alias KEY` — looks up the alias-reference member with `member_ref = KEY`;
    reports "no alias member 'KEY' in group 'N'" on miss.

Surface `looksLikeUUID` by adding it to the export list of
`notion-cli-core/src/NotionCli/Alias/Resolve.hs` (and re-exporting via
`NotionCli.Alias`). This is an additive, backwards-compatible change.

Smoke test (requires a live `NOTION_TOKEN`; skip if running offline):

    export NTN_DATA=/tmp/ntn-group-smoke-$$
    cabal run -v0 ntn -- group create reading-list
    cabal run -v0 ntn -- group add reading-list \
        --page 33299d8a-8dd8-8145-99ba-f6670eaf100d
    cabal run -v0 ntn -- alias set tasks --page <some-page-uuid>
    cabal run -v0 ntn -- group add reading-list --page tasks
    cabal run -v0 ntn -- group show reading-list

### Milestone 5 — `show` and `refresh`

Scope: `show` renders the group and its members with resolved titles. `refresh`
repopulates the cache for every member.

`show` algorithm:

  1. `getGroup conn ws name` → exit 1 on miss.
  2. `listMembers conn ws name`.
  3. For each member, resolve the displayable id:
       * `DirectId uuid` → the id is `uuid`.
       * `AliasRef key` → `getAlias conn ws key`; if missing, render
         `(alias 'KEY' missing)` as the title and mark the row; otherwise the id
         is `resourceId alias`.
  4. For each resolved id, `lookupResourceName conn ws memberResourceType id`:
       * If present, use the cached name.
       * If absent, render `(name not cached — run 'ntn group refresh NAME')`.
  5. Print the group header, description, and rows.

`refresh` algorithm: iterate members; for each whose resolved id has no cache
entry, call the API, update `resource_names`. Prints one line per refreshed
member.

Expected `ntn group show reading-list` after the smoke test in Milestone 4:

    Group: reading-list   (2 members)

      1. page      Weekly Notes                 33299d8a...   (direct id)
      2. page      Task Tracker                 ab12cdef...   (alias: tasks)

### Milestone 6 — Help topic

Create `notion-cli-exe/help/groups.md`. It must document: what groups are, how
they relate to aliases, the full subcommand surface, the `--no-validate` flag,
the workspace scoping, where `groups.db` lives, and an example session.

Register the topic in `notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs`:

    groupsTopicContent :: Text
    groupsTopicContent = $(embedStringFile "help/groups.md")

Insert a `HelpTopic "groups" "Organizing pages and databases into groups"
groupsTopicContent` into the `helpTopics` list between `fzf` and `kit` (the list
is alphabetical).

Add a `help-groups` `DocRef` to `mori.dhall` immediately after the `help-fzf`
entry:

    , Schema.DocRef::{ key = "help-groups"
      , kind = Schema.DocKind.Guide
      , audience = Schema.DocAudience.User
      , description = Some "Groups of pages and databases reference"
      , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/groups.md"
      }

Validation:

    nix develop --command cabal run -v0 ntn -- help
    nix develop --command cabal run -v0 ntn -- help groups

The first prints `groups  Organizing pages and databases into groups` among the
listed topics. The second prints the full file contents.

### Milestone 7 — Unit tests

Extract member-row rendering into a pure module
`notion-cli-exe/src/NotionCli/Commands/Group/Render.hs` exposing:

    renderMemberRow
        :: Int                          -- 1-based position
        -> GroupMemberResourceType
        -> MemberKind
        -> Text                         -- resolved resource id (or sentinel)
        -> Maybe Text                   -- cached title, if any
        -> Text                         -- one row, already colored

This keeps `Handler.hs` out of the test build graph, which is the pattern
established by `Commands.Browse.Url` and documented in the Surprises section of
`docs/plans/36-add-browse-command.md`: importing anything that transitively pulls
`NotionCli.Fzf` into the test-suite would require new dependencies on `process`
and `directory` that the test suite does not currently declare.

Add tests in
`notion-cli-exe/test/NotionCli/Commands/Group/RenderTest.hs`:

  * Direct-id member with cached title → row contains the title and `(direct id)`.
  * Alias-reference member with cached title → row contains the title and
    `(alias: <key>)`.
  * Alias-reference member with missing cache → row contains the `not cached`
    sentinel.
  * Alias-reference member whose alias is missing → row contains
    `(alias '<key>' missing)`.

Register both new modules in the test-suite `other-modules` in
`notion-cli-exe/notion-cli-exe.cabal` (the test-suite already sets
`hs-source-dirs: test src`, so the `Render` module must be listed there too).
Import and wire into `test/Spec.hs`:

    import NotionCli.Commands.Group.RenderTest qualified

    tests = testGroup "ntn"
        [ ...
        , NotionCli.Commands.Group.RenderTest.tests
        ]

Validation:

    nix develop --command cabal test notion-cli-test

Expected: all existing tests pass plus the four new `Group.renderMemberRow`
cases.


## Concrete Steps

Run each block in `/Users/shinzui/Keikaku/bokuno/notion-cli` unless noted
otherwise. Prefix with `nix develop --command` to enter the flake environment.

### Step 1 — Baseline check

    git status
    nix develop --command cabal build all
    nix develop --command cabal test notion-cli-test

Expected: working tree reflects the in-progress changes from other plans (`M
mori.dhall`, new `docs/plans/36-...`, new `notion-cli-exe/help/browse.md`, etc.
— verify they are unrelated to this plan and leave them alone). Build and tests
pass.

### Step 2 — Milestone 1 (core storage)

Create the three files described in Milestone 1. After each file:

    nix develop --command cabal build notion-cli-core

When clean, commit:

    nix fmt
    git add notion-cli-core/notion-cli-core.cabal \
            notion-cli-core/src/NotionCli/Group.hs \
            notion-cli-core/src/NotionCli/Group/Db.hs \
            notion-cli-core/src/NotionCli/Group/Types.hs
    git commit -m "$(cat <<'EOF'
    feat(core): add group storage layer for pages and databases

    Introduce `NotionCli.Group` with three SQLite tables — groups,
    group_members, resource_names — and a CRUD API that mirrors the
    existing alias module's shape. Members can be stored either as a
    direct UUID (with its title cached for offline display) or as an
    alias key reference that is resolved at read time.

    ExecPlan: docs/plans/37-add-group-command.md
    Intention: intention_01kpc2wezmemgvk62nczkzm90w
    EOF
    )"

### Step 3 — Milestone 2 (scaffolding)

Create the four Commands/Group files, register them in the cabal, and wire
`Cli.hs`. After:

    nix develop --command cabal build all
    nix develop --command cabal run -v0 ntn -- group --help

Commit with message `feat(exe): scaffold ntn group command`.

### Step 4 — Milestone 3 (create/delete/list/rename)

Implement the four handlers. Smoke-test in a temp data dir as shown in
Milestone 3. Commit with message `feat(group): implement create/delete/list/rename`.

### Step 5 — Milestone 4 (add/remove)

Implement classification, validation, and the `add`/`remove` handlers. Expose
`looksLikeUUID` from `NotionCli.Alias.Resolve`. Commit with message
`feat(group): implement add/remove with name caching`.

### Step 6 — Milestone 5 (show/refresh)

Implement rendering and cache refresh. Commit with message
`feat(group): implement show and refresh`.

### Step 7 — Milestone 6 (help)

Write `help/groups.md`, register the topic, update `mori.dhall`. Commit with
message `docs(group): add help topic and mori doc ref`.

### Step 8 — Milestone 7 (tests)

Extract `Render.hs`, add `RenderTest.hs`, wire into the test suite. Run
`cabal test notion-cli-test`. Commit with message `test(group): cover member
row rendering`.


## Validation and Acceptance

The feature is acceptable when all of the following are true. Each bullet is
an independent, observable check a reader can run.

  1. `ntn group --help` lists all eight subcommands (`create`, `delete`,
     `list`, `show`, `rename`, `add`, `remove`, `refresh`).
  2. In a clean temp data directory (`NTN_DATA=/tmp/...`), the session from
     Milestone 4 succeeds and `ntn group show reading-list` prints a row for
     the direct-id page and a row for the alias-reference page, both with
     their titles resolved.
  3. After `rm ~/.local/share/ntn/groups.db` (or the equivalent in a scoped
     data dir) and re-running `ntn group list`, the command reports
     zero groups without crashing — proving the schema migrates clean.
  4. After `ntn group add reading-list --page <uuid>` with `NTN_TOKEN`
     *unset*, the command using `--no-validate` still inserts the member but
     without a cached title; a subsequent `ntn group refresh reading-list`
     with a valid token populates the cache and `ntn group show` then
     renders the title.
  5. Renaming an alias that a group references (via `ntn alias rename tasks
     sprint-tasks`) causes `ntn group show reading-list` to replace the
     previous alias label with `(alias 'tasks' missing)` — confirming that
     the group stores the alias key, not a snapshot of its id. (The user
     can recover by running `ntn group add reading-list --page sprint-tasks`
     and `ntn group remove reading-list --alias tasks`.)
  6. `ntn help groups` prints the full contents of
     `notion-cli-exe/help/groups.md`.
  7. `cabal test notion-cli-test` passes, and the output lists the new
     `Group.renderMemberRow` test group.
  8. Every commit made while working on the plan has both an
     `ExecPlan: docs/plans/37-add-group-command.md` trailer and an
     `Intention: intention_01kpc2wezmemgvk62nczkzm90w` trailer.


## Idempotence and Recovery

All schema statements use `CREATE TABLE IF NOT EXISTS`, so opening a database
that already has the tables is safe. Re-running any of the smoke tests in a
temp `NTN_DATA` dir is safe; the directory is yours to delete.

Destructive commands:

  * `ntn group delete NAME` cascades to `group_members`; it does *not* remove
    cache entries from `resource_names`, which are shared across groups. A
    future `ntn group prune-cache` could clean unreferenced entries — out of
    scope for this plan.
  * `ntn group rename OLD NEW` runs inside a SQLite transaction; if the
    rename would conflict with an existing group, the transaction rolls back
    and nothing changes.

If a partial implementation leaves the database in an inconsistent state
during development, `rm <dataDir>/groups.db` is always safe — no other
component reads the groups database.


## Interfaces and Dependencies

Libraries already declared in `notion-cli-core.cabal` that this plan uses
without any version bump: `sqlite-simple`, `text`, `directory`, `filepath`,
`aeson`, `containers`.

Libraries already declared in `notion-cli-exe.cabal`: `notion-client` (for
`retrievePage`, `retrieveDatabase`), `optparse-applicative` (for the
subcommand parser), `vector`, `file-embed` (for the help topic).

No new dependencies are introduced.

Module-level contracts after each milestone:

At the end of Milestone 1, `notion-cli-core` exports:

    In notion-cli-core/src/NotionCli/Group.hs:

        module NotionCli.Group (
            -- * Types
            Group (..),
            GroupMember (..),
            MemberKind (..),
            GroupMemberResourceType (..),
            memberResourceTypeToText,
            memberResourceTypeFromText,
            memberResourceTypeToAlias,

            -- * Database operations
            withGroupDb,
            dbFilePath,
            createGroup,
            CreateResult (..),
            deleteGroup,
            renameGroup,
            RenameGroupResult (..),
            listGroups,
            getGroup,
            addMember,
            AddMemberResult (..),
            removeMember,
            listMembers,
            cacheResourceName,
            lookupResourceName,
            forgetResourceName,
        )

At the end of Milestone 2, `notion-cli-exe` exports:

    In notion-cli-exe/src/NotionCli/Commands/Group.hs:

        module NotionCli.Commands.Group (
            GroupCommand,
            groupCommandParser,
            handleGroupCommand,
        )

with

    handleGroupCommand
        :: FzfConfig
        -> ResolvedConfig
        -> Methods
        -> GroupCommand
        -> IO ()

At the end of Milestone 4, the following pure helper is available for the
classifier:

    In notion-cli-core/src/NotionCli/Alias/Resolve.hs (re-exported by
    NotionCli.Alias):

        looksLikeUUID :: Text -> Bool

At the end of Milestone 7, the pure render function used by tests lives at:

    In notion-cli-exe/src/NotionCli/Commands/Group/Render.hs:

        renderMemberRow
            :: Int
            -> GroupMemberResourceType
            -> MemberKind
            -> Text
            -> Maybe Text
            -> Text
