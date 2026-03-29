# Add Alias System for Human-Readable Resource Keys

Intention: intention_01kmx42tsqej9vkas3vasb3me8

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Notion resource IDs are opaque UUIDs like `a1b2c3d4-e5f6-7890-abcd-ef1234567890`. Users who frequently interact with the same pages or databases must copy-paste these IDs every time. There is no way to name a resource for quick access.

After this change, a user can create a short, memorable alias for any Notion page, database, or data source ID, scoped to their workspace. Aliases are stored in a local SQLite database so they persist across sessions and support uniqueness enforcement per workspace. Users can then reference resources by alias name in any command that currently accepts a raw ID.

For example:

    notion-cli alias set tasks --database a1b2c3d4... --description "Team tasks board"
    notion-cli alias set weekly --page e5f67890... --description "Weekly notes"

    notion-cli page get weekly
    notion-cli page create --database tasks --title "New task"
    notion-cli comment list weekly

    notion-cli alias list
    notion-cli alias remove tasks


## Progress

- [x] Add `sqlite-simple` dependency to cabal file and verify it builds with GHC 9.12. (2026-03-29)
- [x] Create `NotionCli.Alias.Types` with `ResourceType`, `Alias`, and related types. (2026-03-29)
- [x] Create `NotionCli.Alias.Db` with SQLite initialization and CRUD operations. (2026-03-29)
- [x] Create `NotionCli.Alias.Resolve` with key-or-ID resolution logic. (2026-03-29)
- [x] Create `NotionCli.Alias` re-export module. (2026-03-29)
- [x] Create `NotionCli.Commands.Alias.Types` with alias command types. (2026-03-29)
- [x] Create `NotionCli.Commands.Alias.Parser` with CLI argument parsing. (2026-03-29)
- [x] Create `NotionCli.Commands.Alias.Handler` with command execution. (2026-03-29)
- [x] Create `NotionCli.Commands.Alias` re-export module. (2026-03-29)
- [x] Wire the `Alias` command into `NotionCli.Cli` command dispatch. (2026-03-29)
- [x] Validate alias CRUD: set, get, list, remove all work end-to-end. (2026-03-29)
- [x] Integrate alias resolution into page commands (get, create). (2026-03-29)
- [x] Integrate alias resolution into comment commands (list). (2026-03-29)
- [x] Thread `ResolvedConfig` through command dispatch for workspace-scoped resolution. (2026-03-29)
- [x] Update metavar and help text in existing parsers to reflect alias support. (2026-03-29)
- [x] Add `help/aliases.md` embedded help topic. (2026-03-29)
- [x] Register aliases topic in the help command. (2026-03-29)
- [x] Validate full round-trip: create alias, use alias in page/comment command, see result. (2026-03-29)


## Surprises & Discoveries

- `DuplicateRecordFields` causes ambiguous field access when `key` and `description` appear in both `Alias` and `AliasSetOpts`/`AliasGetOpts`/`AliasRemoveOpts`. Resolved by using record pattern matching in `handleList` (`\Alias{key = k, ...}`) instead of field accessor functions, consistent with the pattern used elsewhere in the codebase (e.g., `Resolve.hs`).
- `sqlite-simple` and `direct-sqlite` built cleanly on GHC 9.12 without any extra Nix dependencies or cabal flags. The bundled SQLite3 C source compiled without issues.


## Decision Log

- Decision: Use `sqlite-simple` (version 0.4.19) as the SQLite library.
  Rationale: `sqlite-simple` is a mature, BSD3-licensed, mid-level Haskell binding to SQLite3. It provides a typed query interface without the weight of an ORM. It depends on `direct-sqlite`, which bundles the SQLite3 C source, so no system-level SQLite installation is required. This avoids adding native dependencies to the Nix flake. Alternatives considered: `direct-sqlite` alone (too low-level for simple CRUD), `selda` (heavier, type-safe SQL generation is overkill for one table), `persistent` + `persistent-sqlite` (ORM overhead unnecessary for a single table with four columns).
  Date: 2026-03-29

- Decision: Store the database at `~/.local/share/notion-cli/aliases.db` (XDG data directory), not alongside the config file.
  Rationale: The XDG Base Directory specification distinguishes between configuration (human-editable settings, `XdgConfig`) and data (machine-managed application state, `XdgData`). The aliases database is machine-managed mutable state, not a human-editable config file. Placing it in `XdgData` follows the spec correctly and avoids mixing concerns. The `NOTION_CLI_DATA` environment variable overrides the default location, mirroring how `NOTION_CLI_CONFIG` overrides the config path.
  Date: 2026-03-29

- Decision: Alias keys are unique per (key, workspace) pair. No per-resource-type namespacing.
  Rationale: If "tasks" could be both a page alias and a database alias in the same workspace, the system would need additional disambiguation at every usage site. A single flat namespace per workspace is simpler and avoids confusion. If a user needs distinct aliases for a page and database, they use different keys (e.g., `tasks-db`, `tasks-page`).
  Date: 2026-03-29

- Decision: Call the feature "alias" in the CLI, not "key" or "bookmark".
  Rationale: "alias" is the standard term in CLI tooling (git aliases, shell aliases). It immediately communicates the concept of a short name pointing to a longer value. The user described the concept as "human-readable keys," which is the underlying mechanic, but "alias" is the conventional user-facing name.
  Date: 2026-03-29

- Decision: Resolve aliases in handlers, not parsers.
  Rationale: Alias resolution requires knowing the workspace (from resolved config) and accessing the database on disk. Parsers are pure functions that transform command-line strings into option records. Keeping resolution in handlers preserves the pure-parser / effectful-handler separation that the codebase already follows.
  Date: 2026-03-29


## Outcomes & Retrospective

All four milestones completed in a single pass. The alias system is fully operational:

- SQLite-backed alias storage at `~/.local/share/notion-cli/aliases.db` with workspace-scoped uniqueness
- `alias set`, `alias get`, `alias list`, `alias remove` CLI commands
- Transparent alias resolution in `page get`, `page create`, `comment list`
- `ResolvedConfig` threaded through command dispatch for workspace-scoped resolution
- UUID vs alias heuristic (32/36-char hex strings treated as UUIDs, everything else as aliases)
- Resource type validation (page alias used with `--database` reports clear error)
- Embedded `help aliases` documentation topic
- Clean build on GHC 9.12 with no warnings


## Context and Orientation

The notion-cli project is a Haskell CLI application (GHC 9.12, GHC2024 language edition, cabal build system, nix flake for dev environment) that interacts with the Notion API via the `notion-client` library.

The project structure follows a consistent command pattern. Each command group lives under `src/NotionCli/Commands/<Name>/` with four files: `Types.hs` (data types for command options), `Parser.hs` (optparse-applicative parsers), `Handler.hs` (effectful execution logic), and sometimes `Print.hs` (output formatting). A re-export module at `src/NotionCli/Commands/<Name>.hs` provides the public interface.

The CLI entry point is `src/NotionCli/Cli.hs`. It defines a `Command` sum type (`Page`, `Comment`, `Config`, `Help`), parses global options (currently just `--workspace`), and dispatches. Commands that need the Notion API (`Page`, `Comment`) go through config resolution and client creation. Commands that do not (`Config`, `Help`) are handled directly.

Resource IDs flow through the system as `Text` values. The parsers accept raw strings via `strArgument` or `strOption`, wrap them as `Text`, and pass them to handlers. Handlers convert them to `Notion.V1.Common.UUID` wrapper values before calling API methods. The relevant types are:

In `src/NotionCli/Commands/Page/Types.hs`:

    data PageGetOpts = PageGetOpts
        { pageId :: !Text, jsonOutput :: !Bool }

    data ParentRef
        = DatabaseRef !Text
        | DataSourceRef !Text

In `src/NotionCli/Commands/Comment/Types.hs`:

    data CommentListOpts = CommentListOpts
        { pageId :: !Text, jsonOutput :: !Bool }

The configuration system (`src/NotionCli/Config/`) resolves a `ResolvedConfig` record containing `workspaceName :: !Text`, `token :: !Text`, `baseUrl :: !Text`, and source-tracking fields. The user config lives at `~/.config/notion-cli/config.kdl`. Config resolution follows a four-level hierarchy: CLI flag > project config > user default > fallback "default".

The `withNotionClient` function in `src/NotionCli/Config.hs` creates a `Methods` record from a `ResolvedConfig`. Currently, only `Methods` is passed to command handlers; the `ResolvedConfig` is not threaded through.

The cabal file (`notion-cli.cabal`) lists all exposed modules and build dependencies. Key dependencies: `optparse-applicative` for CLI parsing, `aeson` for JSON, `kdl-hs` for config file parsing, `notion-client` for the Notion API, `text`, `containers`, `lens`, `generic-lens`, `file-embed` for embedded help topics.

The Nix flake (`flake.nix`) provides a dev shell with `ghcWithPackages`, `cabal-install`, `pkg-config`, and `zlib`. It has feature flags for optional PostgreSQL and process-compose support, both currently disabled.


## Plan of Work

The work is organized into four milestones. Each milestone is independently verifiable and leaves the codebase in a building, working state.


### Milestone 1: SQLite Foundation and Alias Storage Layer

This milestone adds the `sqlite-simple` dependency and creates the alias storage layer: types, database initialization, and CRUD operations. At the end of this milestone, the project compiles with the new modules, though no CLI surface uses them yet.

The first step is to add `sqlite-simple` to the cabal file's `build-depends` and verify it resolves and compiles with GHC 9.12. The `direct-sqlite` transitive dependency bundles SQLite3 C source, so no changes to `flake.nix` are needed.

In `notion-cli.cabal`, add to the library `build-depends`:

    , sqlite-simple         >=0.4.18  && <0.5

Then create the alias types module at `src/NotionCli/Alias/Types.hs`. This module defines:

    data ResourceType = PageResource | DatabaseResource | DataSourceResource

    data Alias = Alias
        { key :: !Text
        , workspace :: !Text
        , resourceType :: !ResourceType
        , resourceId :: !Text
        , description :: !(Maybe Text)
        , createdAt :: !Text
        }

The `ResourceType` type distinguishes what kind of Notion resource the alias points to. It needs `Show`, `Eq`, and conversion functions to and from the `Text` values stored in SQLite (`"page"`, `"database"`, `"data-source"`).

Next, create the database module at `src/NotionCli/Alias/Db.hs`. This module handles:

1. Locating the database file. A function `getDbPath :: IO FilePath` checks the `NOTION_CLI_DATA` environment variable first, then falls back to `getXdgDirectory XdgData "notion-cli"`, and appends `aliases.db`. It creates the directory if it does not exist.

2. Initializing the database. A function `withAliasDb :: (Connection -> IO a) -> IO a` opens the connection, enables WAL mode, creates the table if it does not exist, and runs the callback. The schema:

        CREATE TABLE IF NOT EXISTS aliases (
            key TEXT NOT NULL,
            workspace TEXT NOT NULL,
            resource_type TEXT NOT NULL CHECK(resource_type IN ('page', 'database', 'data-source')),
            resource_id TEXT NOT NULL,
            description TEXT,
            created_at TEXT NOT NULL DEFAULT (datetime('now')),
            PRIMARY KEY (key, workspace)
        );

3. CRUD operations, all scoped by workspace:

    `setAlias :: Connection -> Text -> Text -> ResourceType -> Text -> Maybe Text -> IO ()` — insert or replace (upsert) an alias. Uses `INSERT OR REPLACE` so re-setting an alias updates it.

    `getAlias :: Connection -> Text -> Text -> IO (Maybe Alias)` — look up by (workspace, key). Returns `Nothing` if not found.

    `listAliases :: Connection -> Text -> IO [Alias]` — return all aliases for a workspace, ordered by key.

    `removeAlias :: Connection -> Text -> Text -> IO Bool` — delete by (workspace, key). Returns `True` if a row was deleted.

Then create the resolve module at `src/NotionCli/Alias/Resolve.hs`. This provides:

    resolveIdOrAlias :: Text -> Text -> IO Text

This function takes a workspace name and a string that is either a UUID or an alias key. It distinguishes them with a simple heuristic: if the string contains a hyphen and is 32 or 36 characters long (with or without dashes), treat it as a raw UUID and return it unchanged. Otherwise, look it up in the alias database for the given workspace. If found, return the `resourceId`. If not found, print an error message and exit. An optional `ResourceType` parameter enables type-checking: if the alias exists but points to the wrong resource type (e.g., a database alias used where a page is expected), the function reports a clear error.

The full signature:

    resolveIdOrAlias :: Text -> Maybe ResourceType -> Text -> IO Text
    -- resolveIdOrAlias workspace expectedType keyOrId

Finally, create the re-export module at `src/NotionCli/Alias.hs` that exposes the public interface.

Add all four new modules to the `exposed-modules` list in `notion-cli.cabal`:

    NotionCli.Alias
    NotionCli.Alias.Db
    NotionCli.Alias.Resolve
    NotionCli.Alias.Types

Acceptance for Milestone 1: `cabal build` succeeds. The new modules compile without errors or warnings.

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

Expected: clean build with no errors.


### Milestone 2: Alias CLI Command

This milestone adds the `notion-cli alias` command group with four subcommands: `set`, `get`, `list`, and `remove`. At the end of this milestone, users can manage aliases from the command line, but existing commands (page, comment) do not yet resolve them.

Create the command types at `src/NotionCli/Commands/Alias/Types.hs`:

    data AliasCommand
        = AliasSet !AliasSetOpts
        | AliasGet !AliasGetOpts
        | AliasList
        | AliasRemove !AliasRemoveOpts

    data AliasSetOpts = AliasSetOpts
        { key :: !Text
        , resourceRef :: !ResourceRef
        , description :: !(Maybe Text)
        }

    data ResourceRef
        = PageRef !Text
        | DbRef !Text
        | DsRef !Text

    data AliasGetOpts = AliasGetOpts
        { key :: !Text }

    data AliasRemoveOpts = AliasRemoveOpts
        { key :: !Text }

The `ResourceRef` type mirrors the existing `ParentRef` pattern in `src/NotionCli/Commands/Page/Types.hs` but adds `PageRef` since aliases can point to pages too.

Create the parser at `src/NotionCli/Commands/Alias/Parser.hs`. The `alias` command has four subcommands:

    notion-cli alias set KEY --page ID [--description DESC]
    notion-cli alias set KEY --database ID [--description DESC]
    notion-cli alias set KEY --data-source ID [--description DESC]
    notion-cli alias get KEY
    notion-cli alias list
    notion-cli alias remove KEY

The `set` subcommand takes the alias key as a positional argument, exactly one of `--page`, `--database`, or `--data-source` as the target resource, and an optional `--description`. The resource flag parsing follows the same `<|>` alternative pattern used in `parentRefParser` in `src/NotionCli/Commands/Page/Parser.hs`.

Create the handler at `src/NotionCli/Commands/Alias/Handler.hs`:

    handleAliasCommand :: ResolvedConfig -> AliasCommand -> IO ()

This function opens the alias database via `withAliasDb`, extracts the workspace name from `ResolvedConfig`, and dispatches to the appropriate operation. For `AliasSet`, it calls `setAlias` and prints a confirmation. For `AliasGet`, it calls `getAlias` and prints the alias details (key, type, ID, description) using the `Pretty` module for formatting. For `AliasList`, it calls `listAliases` and prints a formatted table. For `AliasRemove`, it calls `removeAlias` and prints whether the alias was found and removed.

Create the re-export module at `src/NotionCli/Commands/Alias.hs`.

Wire the command into `src/NotionCli/Cli.hs`:

1. Add `Alias !AliasCommand` to the `Command` sum type.
2. Add `command "alias"` to the `commandsParser` subparser.
3. In `runCli`, handle the `Alias` branch: resolve config, then call `handleAliasCommand`. This goes in the early-exit section alongside `Config` and `Help` since alias commands do not need the Notion API client. However, unlike `Config` and `Help`, alias commands need the resolved workspace name, so they must call `resolveConfig` first:

        Alias aliasCmd -> do
            config <- resolveConfig mWorkspace
            handleAliasCommand config aliasCmd

4. Add `handleCommand` pattern for `Alias` that calls `error "unreachable"` since it is handled before client creation, matching the existing pattern for `Config` and `Help`.

Add all four new modules to `exposed-modules` in `notion-cli.cabal`:

    NotionCli.Commands.Alias
    NotionCli.Commands.Alias.Handler
    NotionCli.Commands.Alias.Parser
    NotionCli.Commands.Alias.Types

Acceptance for Milestone 2: `cabal build` succeeds, and all alias subcommands work from the terminal.

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build
    cabal run notion-cli -- alias set mypage --page abc123 --description "Test page"
    cabal run notion-cli -- alias get mypage
    cabal run notion-cli -- alias list
    cabal run notion-cli -- alias remove mypage
    cabal run notion-cli -- alias get mypage

Expected: `alias set` prints a confirmation like "Alias 'mypage' set for workspace 'default'." `alias get` prints the alias details (key, type, resource ID, description). `alias list` prints a formatted list of all aliases. `alias remove` prints "Alias 'mypage' removed." The final `alias get` prints "Alias 'mypage' not found in workspace 'default'." and exits with a non-zero status.


### Milestone 3: Integrate Alias Resolution into Existing Commands

This milestone makes existing commands (page get, page create, comment list) accept alias keys in place of raw IDs. At the end, users can use their aliases seamlessly.

The key change is threading `ResolvedConfig` through the command dispatch so handlers can access the workspace name for alias resolution.

In `src/NotionCli/Cli.hs`, change `handleCommand` to accept `ResolvedConfig`:

    handleCommand :: ResolvedConfig -> Methods -> Command -> IO ()

Update its call site in `runCli` to pass `config`. Update each arm to pass `config` to sub-handlers.

In `src/NotionCli/Commands/Page/Handler.hs`, change `handlePageCommand` signature to:

    handlePageCommand :: ResolvedConfig -> Methods -> PageCommand -> IO ()

In the `PageGet` branch, before constructing the `UUID`, resolve the `pageId` text:

    resolvedId <- resolveIdOrAlias (workspaceName config) (Just PageResource) pageId
    let uuid = UUID resolvedId

In the `PageCreate` branch, resolve the parent reference. The `parentRef` field contains a `DatabaseRef` or `DataSourceRef` with a text value that might be an alias:

    resolvedParent <- case parentRef of
        DatabaseRef idOrAlias -> do
            rid <- resolveIdOrAlias (workspaceName config) (Just DatabaseResource) idOrAlias
            pure $ DatabaseParent{databaseId = UUID rid}
        DataSourceRef idOrAlias -> do
            rid <- resolveIdOrAlias (workspaceName config) (Just DataSourceResource) idOrAlias
            pure $ DataSourceParent{dataSourceId = UUID rid}

Similarly, in `src/NotionCli/Commands/Comment/Handler.hs`, change `handleCommentCommand` to accept `ResolvedConfig` and resolve the `pageId` before use.

Update the parser help text and metavars to indicate alias support. In `src/NotionCli/Commands/Page/Parser.hs`, change the metavar from `PAGE_ID` to `PAGE_ID_OR_ALIAS` and update the help text to mention "The Notion page ID or alias". Do the same for `DATABASE_ID` and `DATA_SOURCE_ID`. Apply the same change in `src/NotionCli/Commands/Comment/Parser.hs`.

Acceptance for Milestone 3: aliases work transparently in page and comment commands.

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

    # Set up test aliases (using real IDs from the user's workspace)
    cabal run notion-cli -- alias set mypage --page <REAL_PAGE_ID>
    cabal run notion-cli -- alias set mydb --database <REAL_DATABASE_ID>

    # Use aliases in commands
    cabal run notion-cli -- page get mypage
    cabal run notion-cli -- page create --database mydb --title "Test from alias"
    cabal run notion-cli -- comment list mypage

Expected: each command resolves the alias to the underlying ID and executes the API call. The output is identical to using the raw UUID.


### Milestone 4: Help Documentation

This milestone adds an embedded help topic for the alias system, completing the user-facing documentation.

Create `help/aliases.md` with documentation covering: what aliases are, the alias command and its subcommands, how aliases interact with existing commands, workspace scoping, the database location, and examples.

In `src/NotionCli/Commands/Help/Handler.hs`, add the `aliases` topic. The help system uses `file-embed` to embed markdown files at compile time. Following the existing pattern, add:

    aliasesHelp :: Text
    aliasesHelp = $(embedStringFile "help/aliases.md")

Register the topic in the topic list and dispatch.

In `src/NotionCli/Commands/Help/Types.hs`, if the help topic is represented as a type, add the aliases variant.

Acceptance for Milestone 4:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build
    cabal run notion-cli -- help
    cabal run notion-cli -- help aliases

Expected: `help` lists "aliases" as an available topic. `help aliases` prints the full aliases documentation.


## Concrete Steps

All commands are run from the project root directory: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

After adding the `sqlite-simple` dependency to `notion-cli.cabal`:

    cabal build

Expected: dependency resolution succeeds, `sqlite-simple` and `direct-sqlite` are fetched and compiled, project builds cleanly.

After creating all Milestone 1 modules:

    cabal build

Expected: clean build, no errors or warnings from new modules.

After wiring the alias command (Milestone 2):

    cabal build
    cabal run notion-cli -- alias set test-key --page abc123def --description "A test alias"

Expected output:

    Alias 'test-key' set for workspace 'default'.

    cabal run notion-cli -- alias get test-key

Expected output (approximately):

    Key:          test-key
    Type:         page
    Resource ID:  abc123def
    Description:  A test alias
    Workspace:    default

    cabal run notion-cli -- alias list

Expected output:

    Aliases for workspace 'default':

    test-key    page    abc123def    A test alias

    cabal run notion-cli -- alias remove test-key

Expected output:

    Alias 'test-key' removed.

After Milestone 3, test with real Notion IDs by creating an alias and using it in a page get:

    cabal run notion-cli -- alias set mypage --page <REAL_PAGE_UUID>
    cabal run notion-cli -- page get mypage

Expected: the page content is fetched and displayed, identical to `page get <REAL_PAGE_UUID>`.

After Milestone 4:

    cabal run notion-cli -- help

Expected: the topic list includes "aliases".

    cabal run notion-cli -- help aliases

Expected: the aliases help documentation is printed.


## Validation and Acceptance

The alias system is accepted when all of the following behaviors are observed:

1. `notion-cli alias set KEY --page ID` creates an alias. Running it again with a different ID updates the alias. Running it with the same key in a different workspace (via `-w`) creates a separate alias.

2. `notion-cli alias get KEY` shows the alias details. Using a non-existent key prints an error and exits non-zero.

3. `notion-cli alias list` shows all aliases for the current workspace. With no aliases, it prints a message like "No aliases defined for workspace 'X'."

4. `notion-cli alias remove KEY` deletes the alias. Removing a non-existent key prints "Alias 'KEY' not found in workspace 'X'." and exits non-zero.

5. `notion-cli page get ALIAS` resolves the alias and fetches the page. Using an alias that points to a database (wrong type) prints a clear error.

6. `notion-cli page create --database ALIAS --title "..."` resolves the alias and creates the page.

7. `notion-cli comment list ALIAS` resolves the alias and lists comments.

8. Raw UUIDs continue to work in all commands without change.

9. `notion-cli -w work alias set KEY --page ID` and `notion-cli -w personal alias set KEY --page OTHER_ID` create two separate aliases for the same key in different workspaces.

10. `notion-cli help aliases` displays the help documentation.


## Idempotence and Recovery

All alias operations are idempotent. `alias set` uses `INSERT OR REPLACE`, so repeating it with the same key and workspace is safe. `alias remove` on a non-existent key is a no-op (it reports "not found" but does not fail destructively). The SQLite database creation (`CREATE TABLE IF NOT EXISTS`) is idempotent.

If the database file becomes corrupted, the user can delete `~/.local/share/notion-cli/aliases.db` and recreate their aliases. There is no migration path needed for the initial schema.

If a build fails after adding `sqlite-simple`, verify the dependency version bound and run `cabal update` to refresh the package index.


## Interfaces and Dependencies

**New dependency**: `sqlite-simple` (version >=0.4.18 && <0.5), BSD3 license, from Hackage. Transitively depends on `direct-sqlite`, which bundles the SQLite3 C library. No system-level SQLite installation is required.

**New modules and their key exports**:

In `src/NotionCli/Alias/Types.hs`, define:

    data ResourceType = PageResource | DatabaseResource | DataSourceResource
    data Alias = Alias
        { key :: !Text
        , workspace :: !Text
        , resourceType :: !ResourceType
        , resourceId :: !Text
        , description :: !(Maybe Text)
        , createdAt :: !Text
        }
    resourceTypeToText :: ResourceType -> Text
    resourceTypeFromText :: Text -> Maybe ResourceType

In `src/NotionCli/Alias/Db.hs`, define:

    withAliasDb :: (Connection -> IO a) -> IO a
    setAlias :: Connection -> Text -> Text -> ResourceType -> Text -> Maybe Text -> IO ()
    getAlias :: Connection -> Text -> Text -> IO (Maybe Alias)
    listAliases :: Connection -> Text -> IO [Alias]
    removeAlias :: Connection -> Text -> Text -> IO Bool

In `src/NotionCli/Alias/Resolve.hs`, define:

    resolveIdOrAlias :: Text -> Maybe ResourceType -> Text -> IO Text

In `src/NotionCli/Commands/Alias/Types.hs`, define:

    data AliasCommand = AliasSet !AliasSetOpts | AliasGet !AliasGetOpts | AliasList | AliasRemove !AliasRemoveOpts
    data AliasSetOpts = AliasSetOpts { key :: !Text, resourceRef :: !ResourceRef, description :: !(Maybe Text) }
    data ResourceRef = PageRef !Text | DbRef !Text | DsRef !Text
    data AliasGetOpts = AliasGetOpts { key :: !Text }
    data AliasRemoveOpts = AliasRemoveOpts { key :: !Text }

In `src/NotionCli/Commands/Alias/Parser.hs`, define:

    aliasCommandParser :: Parser AliasCommand

In `src/NotionCli/Commands/Alias/Handler.hs`, define:

    handleAliasCommand :: ResolvedConfig -> AliasCommand -> IO ()

**Modified interfaces**:

In `src/NotionCli/Cli.hs`, the `Command` type gains an `Alias !AliasCommand` constructor. The `handleCommand` function gains a `ResolvedConfig` parameter.

In `src/NotionCli/Commands/Page/Handler.hs`, `handlePageCommand` gains a `ResolvedConfig` parameter:

    handlePageCommand :: ResolvedConfig -> Methods -> PageCommand -> IO ()

In `src/NotionCli/Commands/Comment/Handler.hs`, `handleCommentCommand` gains a `ResolvedConfig` parameter:

    handleCommentCommand :: ResolvedConfig -> Methods -> CommentCommand -> IO ()
