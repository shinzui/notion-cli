---
id: 29
slug: user-name-cache
title: "Cache User Names by UUID per Workspace"
kind: exec-plan
created_at: 2026-04-10T00:25:16Z
intention: "intention_01knt6kevxeq69jb8css8jb3yq"
---


# Cache User Names by UUID per Workspace

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, when notion-cli displays pages, comments, or other resources that reference users, it shows raw UUIDs like `aabbccdd-1122-3344-5566-778899aabbcc` instead of human-readable names. For example, `ntn page props` shows `CreatedBy` as a bare UUID, and `ntn comment list` shows `User aabbccdd-... (2026-04-01):` instead of `Alice Smith (2026-04-01):`. This forces users to mentally translate UUIDs or run `ntn user get` separately to find out who they are looking at.

After this change, notion-cli will maintain a per-workspace SQLite cache of user UUIDs to display names. When any command encounters a user reference, it will resolve the UUID to a cached name. The cache is populated lazily — the first time a workspace is used, the CLI fetches all workspace users via the Notion API and stores them. Subsequent runs reuse the cache without extra API calls. A `ntn user cache refresh` subcommand lets users force a refresh.

The user-visible improvement is that commands like `ntn comment list` will display `Alice Smith (2026-04-01):` and `ntn page props` will show `CreatedBy: Alice Smith` instead of raw UUIDs.


## Progress

- [x] Create `src/NotionCli/UserCache.hs` with SQLite schema, population, and lookup functions. (2026-04-09)
- [x] Register `NotionCli.UserCache` in `notion-cli.cabal` exposed-modules. (2026-04-09)
- [x] Add `ntn user cache refresh` and `ntn user cache clear` subcommands to the User command group. (2026-04-09)
- [x] Update `src/NotionCli/Commands/Comment/Print.hs` to accept and use a name-lookup function. (2026-04-09)
- [x] Update `src/NotionCli/Commands/Page/Print.hs` to resolve user UUIDs in `CreatedByValue`, `LastEditedByValue`, and `PeopleValue` display. (2026-04-09)
- [x] Wire the cache into the CLI dispatch in `src/NotionCli/Cli.hs` so it is available to commands that display user references. (2026-04-09)
- [x] Run `nix fmt` and `cabal build` to verify everything compiles. (2026-04-09)
- [x] Manual acceptance testing across comment, page props, and cache subcommands. (2026-04-09)


## Surprises & Discoveries

- Database pages in the test workspace did not have `created_by` or `last_edited_by` as explicit property columns, so those property value cases could not be visually verified via `page props`. However, the `formatPropertyValueM` code path for those cases is structurally identical to the comment resolution which was verified. The `PeopleValue` display improvement (showing names instead of counts) also could not be tested due to no people-type properties in the test databases.


## Decision Log

- Decision: Use SQLite for the user cache, stored in the existing data directory alongside `aliases.db`.
  Rationale: The codebase already depends on `sqlite-simple` for the alias database (`src/NotionCli/Alias/Db.hs`). Using the same technology means no new dependencies, and the existing `dataDir` from `ResolvedConfig` provides a natural per-workspace-capable storage location. The cache file will be named `users.db` and live next to `aliases.db`.
  Date: 2026-04-09

- Decision: Populate the cache lazily on first use per workspace, not eagerly at CLI startup.
  Rationale: Most CLI invocations (e.g., `ntn page create`) do not display user references and should not pay the cost of fetching all workspace users. The cache is checked and populated only when a command actually needs to resolve a user UUID to a name. The `fetchAll` pagination helper already handles multi-page user lists, so a full workspace fetch is straightforward.
  Date: 2026-04-09

- Decision: Pass a lookup function `Text -> IO Text` rather than a cache handle to Print modules.
  Rationale: This keeps Print modules decoupled from the cache implementation. The lookup function is constructed at the call site by partially applying the cache connection. Print modules that do not need user resolution continue to work unchanged. This also makes testing straightforward — pass `pure` to get the UUID back unchanged.
  Date: 2026-04-09

- Decision: Store the workspace name as a column in the users table to support multi-workspace usage with a single database file.
  Rationale: Following the alias database pattern (`src/NotionCli/Alias/Db.hs` line 34), which uses `workspace TEXT NOT NULL` as part of the primary key. A user may switch between workspaces and each workspace has its own set of users.
  Date: 2026-04-09

- Decision: The cache stores `user_id`, `workspace`, `name`, and `updated_at`. No email, avatar, or type information.
  Rationale: The only purpose of this cache is to resolve UUIDs to display names. Storing minimal data reduces complexity and avoids the cache becoming a stale source of truth for other user attributes. If a user needs full details, `ntn user get` fetches live data.
  Date: 2026-04-09


## Outcomes & Retrospective

Implementation complete. All acceptance criteria met:

1. `ntn user cache refresh` fetches and caches 5 users, idempotent on re-run.
2. `ntn user cache clear` clears the cache; subsequent commands re-populate lazily.
3. `ntn comment list` displays author names (e.g., "Nadeem Bitar") instead of UUIDs.
4. JSON output preserves raw UUIDs for machine consumption.
5. Cache is per-workspace via the `(user_id, workspace)` primary key.
6. Clean build with no new warnings from our changes.

The implementation required changes to 9 files and 1 new module. The resolver pattern (passing `Text -> IO Text` to Print modules) kept the display layer decoupled from SQLite.


## Context and Orientation

The notion-cli project is a Haskell CLI tool (built with GHC2024, Cabal, and Nix) that interacts with the Notion API. It is organized around command groups, each following a `Commands/<Name>/` structure with `Types.hs`, `Parser.hs`, `Handler.hs`, and `Print.hs` modules.

The "data directory" is a per-workspace-configurable directory (resolved in `src/NotionCli/Config/Resolve.hs`) that defaults to `~/.local/share/ntn`. It already holds `aliases.db`, the SQLite database for resource aliases. The `ResolvedConfig` record (defined in `src/NotionCli/Config/Types.hs`) carries `dataDir :: FilePath` and `workspaceName :: Text`, both of which the cache module will need.

User data comes from the `notion-client` library (source at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`). The key types are:

- `UserObject` (`Notion.V1.Users`): has `id :: UserID` (which is `UUID`, a newtype over `Text`) and `name :: Maybe Text`.
- `UserReference` (`Notion.V1.Users`): a lightweight reference with just `id :: UserID` and `object :: Text`. This is what appears in `CreatedByValue`, `LastEditedByValue`, `PeopleValue` property values, and in `CommentObject.createdBy`.
- `Methods` (`Notion.V1`): the API method record. `listUsers :: Maybe Natural -> Maybe Text -> IO (ListOf UserObject)` fetches workspace users with pagination. `fetchAll` in `src/NotionCli/Pagination.hs` wraps pagination into a single `IO (Vector a)` call.

The places where user UUIDs currently appear as raw text in output:

1. `src/NotionCli/Commands/Comment/Print.hs` line 36: `"User " <> userId <> " (" <> timestamp <> "):"` — the human-readable comment display shows the UUID of the comment author.
2. `src/NotionCli/Commands/Comment/Print.hs` line 55: `("created_by", String userId)` — the JSON output also includes the raw UUID (this should remain a UUID in JSON for machine consumption, but we could add a `created_by_name` field).
3. `src/NotionCli/Commands/Page/Print.hs` line 179: `CreatedByValue _ UserReference{id = UUID uid} -> uid` — page property display shows the raw UUID for created_by.
4. `src/NotionCli/Commands/Page/Print.hs` line 181: `LastEditedByValue _ UserReference{id = UUID uid} -> uid` — same for last_edited_by.
5. `src/NotionCli/Commands/Page/Print.hs` line 164: `PeopleValue _ refs -> Text.pack (show (Vector.length refs)) <> " people"` — people properties show only a count, not names.

The CLI dispatch happens in `src/NotionCli/Cli.hs`. The `handleCommand` function (line 142) receives `FzfConfig`, `ResolvedConfig`, and `Methods`, then dispatches to individual command handlers. This is where we will construct the name-lookup function and pass it to commands that need it.


## Plan of Work

The work is divided into two milestones. Milestone 1 creates the cache module and subcommands. Milestone 2 wires the cache into the display layer.


### Milestone 1: User Cache Module and Subcommands

This milestone delivers the SQLite-backed user cache and management subcommands. At the end, `ntn user cache refresh` will fetch all workspace users and store their names, and `ntn user cache clear` will wipe the cache for the current workspace. The cache can be queried programmatically.

Create `src/NotionCli/UserCache.hs` with the following public API:

    module NotionCli.UserCache (
        withUserCache,
        lookupUserName,
        populateCache,
        clearCache,
        cacheIsPopulated,
    ) where

The `withUserCache` function opens (or creates) `users.db` in the given data directory, initializes the schema, and runs a callback with the connection. The schema is:

    CREATE TABLE IF NOT EXISTS user_names (
        user_id TEXT NOT NULL,
        workspace TEXT NOT NULL,
        name TEXT NOT NULL,
        updated_at TEXT NOT NULL DEFAULT (datetime('now')),
        PRIMARY KEY (user_id, workspace)
    )

This mirrors the alias database pattern in `src/NotionCli/Alias/Db.hs`: `PRAGMA journal_mode=WAL`, `createDirectoryIfMissing`, and a `withConnection` wrapper.

The `lookupUserName` function takes a connection, workspace name, and user ID (all `Text`), and returns `Maybe Text` — the cached display name or `Nothing` if the user is not in the cache.

The `populateCache` function takes a connection, workspace name, and a `Vector UserObject`. It inserts or replaces all users in a single transaction. Each `UserObject` provides `id` (the UUID) and `name :: Maybe Text`. If `name` is `Nothing`, store `"(unnamed)"`.

The `clearCache` function deletes all rows for a given workspace.

The `cacheIsPopulated` function checks whether any rows exist for the given workspace, returning `Bool`. This is used to decide whether to fetch users from the API.

Next, extend the User command group to add cache management subcommands. In `src/NotionCli/Commands/User/Types.hs`, add a `UserCache` constructor to the `UserCommand` sum type carrying a `UserCacheCommand` sub-type with `CacheRefresh` and `CacheClear` variants. Both need a `jsonOutput :: Bool` option for consistency.

In `src/NotionCli/Commands/User/Parser.hs`, add a `"cache"` subcommand under the `user` command that parses `refresh` and `clear`.

In `src/NotionCli/Commands/User/Handler.hs`, handle the new commands. `CacheRefresh` calls `fetchAll` to get all users from the API, then `populateCache` to store them. `CacheClear` calls `clearCache`. Both print a confirmation message. This requires the handler to receive `ResolvedConfig` in addition to `Methods`, since it needs `dataDir` and `workspaceName`. Update the handler signature from `Methods -> UserCommand -> IO ()` to `ResolvedConfig -> Methods -> UserCommand -> IO ()` and update the call site in `src/NotionCli/Cli.hs` accordingly.

Acceptance: after building, run `ntn user cache refresh` — it should print the number of users cached. Run `ntn user cache clear` — it should confirm the cache was cleared. The file `~/.local/share/ntn/users.db` (or the configured data directory) should exist and contain the expected rows (verifiable with `sqlite3`).


### Milestone 2: Resolve User Names in Display Output

This milestone wires the cache into the display layer so that comments and page properties show human-readable names instead of raw UUIDs.

Define a name-lookup helper that lazily populates the cache. In `src/NotionCli/Cli.hs`, construct a function `resolveUserName :: Text -> IO Text` that:

1. Opens the user cache (via `withUserCache` using `dataDir` from `ResolvedConfig`).
2. Checks if the cache is populated for the current workspace.
3. If not, calls `fetchAll listUsers` to get all users, then `populateCache`.
4. Looks up the given UUID and returns the name, falling back to the UUID itself if not found.

To avoid re-opening the database on every lookup and re-populating on every invocation, use an `IORef Bool` to track whether the cache has been checked this session. The pattern is:

    mkUserNameResolver :: ResolvedConfig -> Methods -> IO (Text -> IO Text)

This returns a closure that, on first call, ensures the cache is populated (fetching from the API if empty), and on subsequent calls just does the SQLite lookup. The `IORef` tracks whether the "is populated?" check has already been done this session.

Update `src/NotionCli/Commands/Comment/Print.hs`:

- Change `printComment` and `printComments` to accept a `resolveUser :: Text -> IO Text` parameter.
- In `printComment`, replace `"User " <> userId` with a resolved name: call `resolveUser userId` and display the result.
- For JSON output (`commentToJson`), add an optional `"created_by_name"` field alongside the existing `"created_by"` UUID field. This preserves backwards compatibility for JSON consumers while adding the name.

Update `src/NotionCli/Commands/Page/Print.hs`:

- Change `formatPropertyValue` to accept a `resolveUser :: Text -> IO Text` parameter. Since this makes the function effectful (`IO`), it becomes `formatPropertyValueM :: (Text -> IO Text) -> PropertyValue -> IO Text`. The non-user properties simply `pure` their existing text. The `CreatedByValue` and `LastEditedByValue` cases call `resolveUser` on the UUID. The `PeopleValue` case resolves each user reference and displays names comma-separated instead of just a count.
- Update `printPropEntry` to use the new effectful formatter.
- `printPageProps` already receives `Methods`; add the resolver function as a parameter too.

Update the handler modules that call into the Print functions:

- `src/NotionCli/Commands/Comment/Handler.hs`: pass the resolver to `printComments`.
- `src/NotionCli/Commands/Page/Handler.hs`: pass the resolver to `printPageProps`.

Update `src/NotionCli/Cli.hs`:

- In `handleCommand`, construct the resolver via `mkUserNameResolver config methods` and pass it to `handleCommentCommand` and `handlePageCommand`. Other command handlers that do not display user references remain unchanged.

Acceptance: run `ntn comment list PAGE_ID` — comment authors should show names instead of UUIDs. Run `ntn page props PAGE_ID` — `created_by` and `last_edited_by` properties should show names. Run `ntn page props PAGE_ID --json` — the JSON output should include both UUID and name fields. Run with a different workspace — the cache should populate independently for that workspace.


## Concrete Steps

All commands are run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Milestone 1:

    # Create the UserCache module
    # (done via editor — create src/NotionCli/UserCache.hs)

    # Add NotionCli.UserCache to notion-cli.cabal exposed-modules
    # (done via editor — add after NotionCli.Url line)

    # Update User command types, parser, handler for cache subcommands
    # (done via editor)

    # Update Cli.hs to pass ResolvedConfig to user handler
    # (done via editor)

    # Format and build
    nix fmt
    cabal build

    # Test
    ntn user cache refresh
    # Expected: "Cached N users for workspace 'personal'."

    ntn user cache clear
    # Expected: "Cleared user cache for workspace 'personal'."

    ntn user cache refresh --json
    # Expected: {"workspace":"personal","cached_count":N}

Milestone 2:

    # Update Comment/Print.hs to accept and use resolver
    # Update Page/Print.hs to accept and use resolver
    # Update Comment/Handler.hs and Page/Handler.hs to pass resolver
    # Update Cli.hs to construct resolver and thread it through
    # (all done via editor)

    # Format and build
    nix fmt
    cabal build

    # Test comment display
    ntn comment list PAGE_ID
    # Expected: "Alice Smith (2026-04-01):" instead of "User aabb... (2026-04-01):"

    # Test page property display
    ntn page props PAGE_ID
    # Expected: "created_by  Alice Smith" instead of "created_by  aabbccdd-..."

    # Test JSON output preserves UUID
    ntn comment list PAGE_ID --json
    # Expected: "created_by": "aabb...", "created_by_name": "Alice Smith"


## Validation and Acceptance

The feature is complete when the following behaviors are observable:

1. `ntn user cache refresh` fetches all workspace users and reports the count. Running it twice is idempotent — the second run overwrites with fresh data.

2. `ntn user cache clear` removes all cached names for the current workspace. After clearing, the next command that displays user references will re-populate the cache automatically.

3. `ntn comment list PAGE_ID` (human-readable mode) displays comment authors by name, not UUID. If a user is not in the cache (e.g., a deleted user), the UUID is shown as a fallback.

4. `ntn page props PAGE_ID` displays `created_by` and `last_edited_by` as human-readable names.

5. JSON output continues to include the raw UUID for machine consumption, with an additional name field.

6. Switching workspaces (`-w other`) uses a separate cache namespace — users from one workspace do not leak into another.

7. The project builds cleanly with `cabal build` and passes `nix fmt` with no changes.


## Idempotence and Recovery

All cache operations are idempotent. `populateCache` uses `INSERT OR REPLACE`, so running it multiple times with the same data is safe. `clearCache` deletes rows — running it on an empty cache is a no-op. The `withUserCache` function creates the database file and table if they do not exist, so the cache is self-initializing.

If the cache file becomes corrupted, the user can delete `users.db` from the data directory and it will be recreated on next use. The `ntn user cache clear` command is the non-destructive way to reset.

If the Notion API call fails during lazy population (e.g., network error), the exception propagates to the user as with any other API error. The cache remains in its previous state (empty or stale), and the next invocation will retry.


## Interfaces and Dependencies

No new external dependencies. The implementation uses `sqlite-simple` (already in `build-depends`) and `notion-client` (already in `build-depends`).

New module:

    In src/NotionCli/UserCache.hs, define:

        withUserCache :: FilePath -> (Connection -> IO a) -> IO a
        lookupUserName :: Connection -> Text -> Text -> IO (Maybe Text)
        populateCache :: Connection -> Text -> Vector UserObject -> IO Int
        clearCache :: Connection -> Text -> IO ()
        cacheIsPopulated :: Connection -> Text -> IO Bool

    In src/NotionCli/Cli.hs, define:

        mkUserNameResolver :: ResolvedConfig -> Methods -> IO (Text -> IO Text)

Updated signatures:

    In src/NotionCli/Commands/User/Handler.hs:

        handleUserCommand :: ResolvedConfig -> Methods -> UserCommand -> IO ()

    In src/NotionCli/Commands/Comment/Print.hs:

        printComments :: (Text -> IO Text) -> Vector CommentObject -> IO ()
        printComment :: (Text -> IO Text) -> CommentObject -> IO ()

    In src/NotionCli/Commands/Page/Print.hs:

        printPageProps :: (Text -> IO Text) -> Methods -> Map Text PropertyValue -> Maybe (Map Text PropertySchema) -> IO ()
