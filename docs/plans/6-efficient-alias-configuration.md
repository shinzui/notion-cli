---
id: 6
slug: efficient-alias-configuration
title: "Efficient Alias Configuration"
kind: exec-plan
created_at: 2026-03-30T14:25:06Z
intention: "intention_01kmzg935yegerbk2bvfmmsgmg"
---


# Efficient Alias Configuration

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, creating an alias in notion-cli requires the user to already know the UUID of a Notion resource. This means opening a browser, navigating to the resource, copying the ID from the URL bar, and pasting it into a terminal command. For a tool that exists to make Notion ergonomic from the command line, this is an awkward paper cut — the user leaves the CLI to accomplish what should be a CLI task.

After this plan is implemented, users will be able to:

1. **Search for resources by name and alias them in one command** — `notion-cli alias set tasks --search "Team Tasks"` finds the resource, shows what matched, and creates the alias without ever touching a UUID.

2. **Export and import aliases in bulk** — `notion-cli alias export --json > aliases.json` captures all aliases for a workspace, and `notion-cli alias import aliases.json` restores them. This enables team sharing, machine migration, and version-controlled alias sets in project configs.

3. **Rename aliases without delete-and-recreate** — `notion-cli alias rename old-key new-key` atomically changes the key while preserving all metadata.

These three features address the three core workflows around alias configuration: initial discovery-driven setup, bulk management, and day-to-day maintenance.


## Progress

- [x] Milestone 1: Alias rename command (2026-03-30)
- [x] Milestone 2: Search-driven alias creation (`alias set --search`) (2026-03-30)
- [x] Milestone 3: Alias export and import (2026-03-30)
- [x] Milestone 4: Documentation and help updates (2026-03-30)


## Surprises & Discoveries

- The `forM` function is not re-exported by `NotionCli.Prelude` (only `forM_` is). Used `foldM` from `Control.Monad` for the import handler's accumulation pattern instead.
- Help files are embedded at compile time via Template Haskell (`embedStringFile`), so `cabal build` after only editing `.md` files reports "Up to date". A `cabal clean` is needed to pick up help file changes.
- The `optparse-applicative` library naturally handles the `[KEY]` optional argument alongside the `--search`/`--page`/etc. alternatives without ambiguity, thanks to the `<|>` combinator separating `DirectSource` and `SearchSource` parsers.


## Decision Log

- Decision: Structure the search feature as a `--search` flag on `alias set` rather than a separate `alias search-and-set` subcommand.
  Rationale: `alias set` is where users go when they want to create an alias. Adding `--search` as an alternative to `--page`/`--database`/`--data-source` keeps the mental model simple: "set" is for creating aliases, and `--search` is just another way to identify the target resource. A separate subcommand would fragment discoverability.
  Date: 2026-03-30

- Decision: Make the `KEY` argument optional when `--search` is used, auto-deriving a slug from the resource title.
  Rationale: When a user searches for "Team Tasks Board", the most natural alias is `team-tasks-board`. Requiring the user to type the key is fine (and supported), but auto-derivation reduces friction for the common case. The user sees the derived key in the output and can rename it later if they want something different.
  Date: 2026-03-30

- Decision: Use JSON as the primary export/import format rather than KDL.
  Rationale: The codebase already has `aeson` for JSON encoding/decoding, and JSON is the universal interchange format for CLI tools. KDL would require implementing a KDL writer (the current `kdl-hs` library is read-only in this project's usage). JSON is also easier to process with `jq`, pipe to other tools, and version-control.
  Date: 2026-03-30

- Decision: When `--search` matches multiple results, show numbered results and require `--pick N` to disambiguate rather than interactive prompts.
  Rationale: The CLI is currently entirely non-interactive — no command uses stdin prompts. Adding interactive selection would be a significant architectural departure. The `--pick N` pattern is composable (can be scripted), consistent with the CLI's design philosophy, and avoids the complexity of a TUI selection widget.
  Date: 2026-03-30

- Decision: For search-driven alias creation, conditionally create the Notion client only when the `--search` flag is used, rather than always creating it for all alias commands.
  Rationale: Most alias commands (set with UUID, get, list, remove, rename, status) are purely local operations against the SQLite database and should not require a valid API token. Only the `--search` variant needs network access. This preserves the current behavior where alias commands work even when the token is invalid or the network is down.
  Date: 2026-03-30


## Outcomes & Retrospective

All four milestones completed in a single session. The implementation adds:

- `alias rename OLD NEW` — atomic rename via SQLite transaction
- `alias set --search QUERY [--pick N]` — search-driven alias creation with auto-slug when KEY omitted
- `alias export [--tsv]` — JSON (default) or TSV export to stdout
- `alias import FILE [--dry-run] [--overwrite]` — import from JSON or TSV file (or stdin via `-`)
- Updated help documentation covering all new features

New modules created: `NotionCli.Alias.Slug` (slug generation), `NotionCli.RichText` (shared rich text extraction). Backward compatibility preserved — existing `alias set KEY --page/--database/--data-source UUID` syntax unchanged.

Functional tests confirmed: rename preserves metadata, export/import round-trips correctly, dry-run and overwrite flags work as expected, TSV format works.


## Context and Orientation

The notion-cli project is a Haskell command-line tool for interacting with Notion workspaces. It is built with `optparse-applicative` for CLI parsing, `sqlite-simple` for local storage, and `notion-client` (a Haskell library at `../libraries/haskell/notion-client`) for Notion API calls. The build system is Cabal with Nix flakes.

**Resource aliases** are short names that map to Notion resource UUIDs. They are stored in a SQLite database (`aliases.db`) scoped per workspace. The alias system has three resource types: `page`, `database`, and `data-source`. Any command that accepts a resource ID also accepts an alias key — the resolution logic (`resolveIdOrAlias`) checks if the input looks like a UUID and, if not, looks it up in the alias database.

**Command aliases** are a separate, unrelated system. They are user-defined shortcuts in the config file that expand before argument parsing (e.g., `pl` expands to `page list`). This plan does not touch command aliases.

The key files involved in the alias system are:

- `src/NotionCli/Alias/Types.hs` — The `ResourceType` enum (`PageResource | DatabaseResource | DataSourceResource`), the `Alias` record, and conversion functions `resourceTypeToText` / `resourceTypeFromText`.

- `src/NotionCli/Alias/Db.hs` — SQLite operations: `withAliasDb` (opens DB, initializes schema), `setAlias`, `getAlias`, `listAliases`, `removeAlias`, `countAliases`. The database schema has a composite primary key of `(key, workspace)`.

- `src/NotionCli/Alias/Resolve.hs` — The `resolveIdOrAlias` function that commands use. Applies a UUID-format heuristic (`looksLikeUUID`) and falls back to alias lookup.

- `src/NotionCli/Commands/Alias/Types.hs` — The `AliasCommand` ADT (`AliasSet | AliasGet | AliasList | AliasRemove | AliasStatus`) and option types like `AliasSetOpts` (with `key`, `resourceRef`, `description`) and `ResourceRef` (`PageRef | DbRef | DsRef`).

- `src/NotionCli/Commands/Alias/Parser.hs` — `optparse-applicative` parsers for each alias subcommand. The `aliasSetParser` requires a positional `KEY` argument and exactly one of `--page`, `--database`, or `--data-source`.

- `src/NotionCli/Commands/Alias/Handler.hs` — Handles each alias subcommand. `handleSet` writes to the DB, `handleGet` reads, `handleList` prints all, `handleRemove` deletes, `handleStatus` shows diagnostic info.

- `src/NotionCli/Cli.hs` — The top-level CLI router. Alias commands are dispatched *without* creating a Notion API client (unlike page/database/datasource commands which go through `withNotionClient`). This is relevant because the `--search` feature will need API access.

- `src/NotionCli/Config.hs` — Re-exports `ResolvedConfig`, `resolveConfig`, and `withNotionClient`. The `withNotionClient` function takes a `ResolvedConfig` and provides a `Methods` record for making API calls.

- `help/aliases.md` — User-facing documentation for the alias system.

The Notion API's search endpoint (`POST /v1/search`) accepts a text query and optional filter for object type (`page` or `data_source`). Results are returned as `SearchResult` values — either `PageResult PageObject` or `DataSourceResult DataSourceObject`. Both have an `id` (UUID) and a `title` (vector of `RichText`). The `notion-client` library provides `pageFilter` and `dataSourceFilter` convenience constructors, and `parseSearchResults` to parse raw JSON into typed results. Pagination is handled by `paginateAll` from `Notion.V1.Pagination`.

Note: The Notion search API does not have a dedicated "database" object type — databases are accessed via `data_source` in the search filter. If a user searches without a type filter, both pages and data sources are returned. When searching specifically for databases, we search for data sources (since the Notion API treats data sources as the queryable surface of databases).


## Plan of Work

The work is divided into four milestones. Each is independently verifiable and builds incrementally.


### Milestone 1: Alias Rename

This milestone adds a `rename` subcommand to the alias command group. After completion, users can run `notion-cli alias rename old-key new-key` to change an alias key while preserving its resource type, resource ID, description, and workspace binding. The old key is removed and the new key is created atomically within a single SQLite transaction.

In `src/NotionCli/Alias/Db.hs`, add a new function `renameAlias` that takes a connection, workspace, old key, and new key. It should read the existing alias, verify it exists, check that the new key does not already exist (to prevent silent overwrites), and then delete the old row and insert the new row. Both operations should happen within a single SQLite `withTransaction`. The function returns a result type that distinguishes success, "old key not found", and "new key already exists".

In `src/NotionCli/Commands/Alias/Types.hs`, add `AliasRename !AliasRenameOpts` to the `AliasCommand` ADT. Define `AliasRenameOpts` with two fields: `oldKey :: !Text` and `newKey :: !Text`.

In `src/NotionCli/Commands/Alias/Parser.hs`, add a `rename` subcommand to the `aliasCommandParser` subparser. The parser takes two positional arguments: `OLD_KEY` and `NEW_KEY`.

In `src/NotionCli/Commands/Alias/Handler.hs`, add a `handleRename` function that calls `renameAlias` and prints the appropriate success or error message. Wire it into the `handleAliasCommand` case expression.

Validation: run `notion-cli alias set test-old --page abc123`, then `notion-cli alias rename test-old test-new`, then `notion-cli alias get test-new` to confirm the alias was moved. Running `notion-cli alias get test-old` should fail with "not found". Attempting to rename to an existing key should produce an error. The project should compile with `cabal build`.


### Milestone 2: Search-Driven Alias Creation

This milestone is the centerpiece of the plan. After completion, users can create an alias by searching for a resource by name instead of providing a UUID. The command `notion-cli alias set tasks --search "Team Tasks"` will search the workspace, and if exactly one result matches, create the alias automatically with the correct resource type inferred from the search result. If multiple results match, the CLI prints a numbered list and instructs the user to re-run with `--pick N`. If no results match, it prints an error.

When the `KEY` positional argument is omitted (e.g., `notion-cli alias set --search "Team Tasks Board"`), the alias key is auto-derived by slugifying the resource title: lowercasing, replacing non-alphanumeric characters with hyphens, collapsing consecutive hyphens, and trimming leading/trailing hyphens.

**Type changes.** In `src/NotionCli/Commands/Alias/Types.hs`, replace the current `AliasSetOpts` structure. Currently it has `key :: !Text`, `resourceRef :: !ResourceRef`, and `description :: !(Maybe Text)`. The new structure needs to support two modes: direct reference (the existing flow) and search-based discovery. Define a new type `ResourceSource`:

    data ResourceSource
        = DirectSource !ResourceRef
        | SearchSource !Text !(Maybe Int)

where `SearchSource` holds the search query and an optional pick index. Change `AliasSetOpts` to:

    data AliasSetOpts = AliasSetOpts
        { key :: !(Maybe Text)
        , resourceSource :: !ResourceSource
        , description :: !(Maybe Text)
        }

The `key` becomes `Maybe Text` — required for `DirectSource`, optional for `SearchSource`.

**Parser changes.** In `src/NotionCli/Commands/Alias/Parser.hs`, modify `aliasSetParser` so that `KEY` is an optional positional argument. The resource source is parsed as an alternative: either the existing `--page`/`--database`/`--data-source` flags (producing `DirectSource`) or a `--search QUERY` string option with an optional `--pick N` integer option (producing `SearchSource`). The parser should reject the combination of `--search` with `--page`/`--database`/`--data-source` at the type level (they are in an `<|>` alternative, so only one group can match).

**Slug generation.** Add a new module `src/NotionCli/Alias/Slug.hs` that exports a single function `toSlug :: Text -> Text`. The implementation: convert to lowercase, replace any run of non-alphanumeric non-hyphen characters with a single hyphen, strip leading and trailing hyphens. If the result is empty, return `"untitled"`. This module is small and focused.

**Handler changes.** In `src/NotionCli/Commands/Alias/Handler.hs`, split `handleSet` into two paths based on `resourceSource`. The `DirectSource` path remains as-is (with the change that `key` must be `Just k` — if `Nothing`, print an error telling the user that `KEY` is required when not using `--search`). The `SearchSource` path needs access to the Notion API:

1. Import `NotionCli.Config (withNotionClient)` and the relevant search types from `Notion.V1.Search` and `Notion.V1.Pagination`.

2. Call `withNotionClient config` to get `Methods`. Then call the `search` method with the query text and no filter (to find both pages and data sources). Use `paginateAll` to collect all results. Parse with `parseSearchResults`.

3. If zero results: print an error and exit.

4. If exactly one result (or `--pick N` was provided and N is valid): extract the resource type and UUID from the `SearchResult`. For `PageResult PageObject{id, ...}`, the type is `PageResource`. For `DataSourceResult DataSourceObject{id, ...}`, the type is `DataSourceResource`. Determine the alias key — use the provided `KEY` if given, otherwise slugify the resource title using `toSlug`.

5. If multiple results and no `--pick`: print a numbered list showing each result's index, title, type, and truncated UUID. Print a message like: `Multiple matches. Re-run with --pick N to select.` Then exit with failure.

6. Call `setAlias` with the resolved key, resource type, resource ID, and description. Print confirmation including the key, resource type, and title so the user knows exactly what was aliased.

**Cli.hs changes.** The alias dispatch in `src/NotionCli/Cli.hs` currently does not create a Notion client. Since the handler itself calls `withNotionClient` only when the search path is taken, no changes are needed in `Cli.hs` — the handler can import and call `withNotionClient` directly. However, this means the handler module gains an import of `NotionCli.Config`. Verify there are no circular dependencies: `NotionCli.Config` imports from `NotionCli.Config.Resolve` and `NotionCli.Config.Types`, neither of which imports anything from `NotionCli.Commands.*`, so this is safe.

**Rich text extraction.** The handler needs to extract plain text from `Vector RichText` for titles. The functions `extractRichTextPlain` and `extractRichTextTitle` already exist in `src/NotionCli/Commands/DataSource/Print.hs` and `src/NotionCli/Commands/Database/Print.hs` (duplicated). Rather than importing from a Print module (which would be an odd dependency direction), extract the shared helpers into a utility. The simplest approach: add `extractPlainText :: Vector RichText -> Text` to `src/NotionCli/Pretty.hs` or a new `src/NotionCli/RichText.hs` module. Since `RichText` comes from `notion-client` and `plainText` is the accessor, the function is simply `Text.concat . Vector.toList . fmap plainText`. A dedicated `RichText.hs` module is cleaner than putting Notion-specific logic in `Pretty.hs`.

Validation: configure a workspace with a valid Notion token. Run `notion-cli datasource search "some known resource"` to confirm search works. Then run `notion-cli alias set --search "that same resource"` and verify it creates an alias with an auto-derived slug. Run `notion-cli alias set myalias --search "that same resource"` to verify explicit key works. Test the multiple-match case by searching for a common term, and verify the numbered list appears with `--pick` instructions. Test `--pick 1` to confirm it resolves correctly. The project should compile with `cabal build`.


### Milestone 3: Alias Export and Import

After this milestone, users can export all aliases for the current workspace to JSON and import them back. This enables backup, migration between machines, sharing with teammates, and version-controlling alias sets alongside project configs.

**Export.** Add `AliasExport !AliasExportOpts` to the `AliasCommand` ADT. `AliasExportOpts` has a single field `exportFormat :: ExportFormat` where `ExportFormat = JsonFormat | TsvFormat`. In the parser, add an `export` subcommand with an optional `--tsv` flag (default is JSON). In the handler, `handleExport` calls `listAliases` for the current workspace and formats the output.

The JSON format is an array of objects:

    [
      {
        "key": "tasks",
        "type": "data-source",
        "id": "abc123...",
        "description": "Team tasks board"
      }
    ]

The TSV format is tab-separated with no header:

    tasks	data-source	abc123...	Team tasks board

Both formats write to stdout so they can be redirected to a file.

**Import.** Add `AliasImport !AliasImportOpts` to the `AliasCommand` ADT. `AliasImportOpts` has fields: `importFile :: !FilePath` (the file to import, or `-` for stdin), `dryRun :: !Bool`, and `overwrite :: !Bool`. In the parser, add an `import` subcommand with a positional `FILE` argument, `--dry-run` flag, and `--overwrite` flag.

In the handler, `handleImport` reads the file (or stdin if `-`), detects the format (JSON if the content starts with `[`, otherwise TSV), and parses the entries. For each entry, if an alias with that key already exists in the current workspace and `--overwrite` is not set, skip it and print a warning. If `--dry-run` is set, print what would be imported without writing to the database. Otherwise, call `setAlias` for each entry.

Define a shared `AliasEntry` type (in `Commands/Alias/Types.hs`) with fields `key`, `resourceType`, `resourceId`, and `description` that can be serialized to/from JSON using `aeson`. This type is used by both export (encoding) and import (decoding).

Validation: set up a few aliases, run `notion-cli alias export > /tmp/test-aliases.json`, inspect the file, delete the aliases, then `notion-cli alias import /tmp/test-aliases.json` and verify they are restored with `notion-cli alias list`. Test `--dry-run` to confirm it prints without writing. Test `--overwrite` behavior. Test TSV export with `--tsv`. The project should compile with `cabal build`.


### Milestone 4: Documentation and Help Updates

Update `help/aliases.md` to document all three new features: rename, search-driven set, and export/import. Add usage examples showing common workflows:

- "Discovering and aliasing a resource without leaving the terminal" — the `--search` workflow.
- "Sharing aliases with your team" — the export/import workflow.
- "Renaming an alias" — the rename workflow.

Add a new section to the README if it has a features or usage section that references aliases.

Validation: run `notion-cli help aliases` and verify the new content is displayed correctly.


## Concrete Steps

All commands are run from the repository root (`/Users/shinzui/Keikaku/bokuno/notion-cli`) unless stated otherwise.

**Building and testing throughout:** After each set of code changes, verify the project compiles:

    cabal build

If compilation fails, read the error, fix it, and re-run. The project does not currently have a test suite, so validation is via compilation and manual CLI invocation.

**Milestone 1 commands:**

    cabal build
    cabal run notion-cli -- alias set test-rename --page 00000000000000000000000000000001
    cabal run notion-cli -- alias rename test-rename renamed-test
    cabal run notion-cli -- alias get renamed-test
    # Expected: shows alias with key "renamed-test", type "page", resource ID "00000000000000000000000000000001"
    cabal run notion-cli -- alias get test-rename
    # Expected: error "Alias 'test-rename' not found"

**Milestone 2 commands** (requires a valid Notion token in config):

    cabal build
    cabal run notion-cli -- alias set --search "Some Known Resource"
    # Expected: if one match, alias created with slugified name
    # Expected: if multiple matches, numbered list with --pick instructions
    cabal run notion-cli -- alias set myname --search "Some Known Resource" --pick 1
    # Expected: alias "myname" created for the first search result

**Milestone 3 commands:**

    cabal build
    cabal run notion-cli -- alias export
    # Expected: JSON array on stdout
    cabal run notion-cli -- alias export --tsv
    # Expected: tab-separated lines on stdout
    cabal run notion-cli -- alias export > /tmp/aliases.json
    cabal run notion-cli -- alias import /tmp/aliases.json --dry-run
    # Expected: prints what would be imported, no DB changes
    cabal run notion-cli -- alias import /tmp/aliases.json
    # Expected: aliases imported, count shown

**Milestone 4:** Verify help renders correctly:

    cabal run notion-cli -- help aliases


## Validation and Acceptance

The implementation is complete when:

1. `notion-cli alias rename old new` atomically renames an alias, fails gracefully when the old key doesn't exist or the new key is already taken.

2. `notion-cli alias set --search "query"` searches the workspace, auto-derives a slug from the title when KEY is omitted, and creates the alias. When multiple results match, it prints a numbered list and exits with instructions to use `--pick N`. `--pick N` selects the Nth result.

3. `notion-cli alias set KEY --page/--database/--data-source UUID` continues to work exactly as before (backward compatibility).

4. `notion-cli alias export` writes all workspace aliases to stdout as JSON. `--tsv` produces tab-separated output.

5. `notion-cli alias import FILE` reads aliases from a JSON (or TSV) file and writes them to the database for the current workspace. `--dry-run` shows what would happen. `--overwrite` replaces existing aliases; without it, conflicts are skipped with a warning.

6. `help/aliases.md` documents all new features with examples.

7. `cabal build` succeeds with no warnings related to the new code.


## Idempotence and Recovery

`alias rename` is safe to re-run: if the old key no longer exists (because it was already renamed), the command prints "not found" and exits. It does not corrupt state.

`alias set --search` is safe to re-run: it calls `setAlias` which uses `INSERT OR REPLACE`, so re-running with the same key simply updates the alias to the (same) value.

`alias import` without `--overwrite` is safe to re-run: existing aliases are skipped. With `--overwrite`, re-running simply re-sets the same values. Neither case causes data loss.

`alias export` is read-only.

All database writes use SQLite's WAL journal mode (already configured in `withAliasDb`), so partial failures do not corrupt the database.


## Interfaces and Dependencies

No new external dependencies are needed. All required libraries are already in `notion-cli.cabal`:

- `sqlite-simple` — for the new `renameAlias` function (uses `withTransaction`).
- `aeson` / `aeson-pretty` — for JSON export/import serialization.
- `optparse-applicative` — for new parser options.
- `notion-client` — for `Methods.search`, `SearchRequest`, `SearchResult`, `parseSearchResults`, `paginateAll` (already used by datasource commands).
- `text` — for slug generation.
- `vector` — for processing search results.

New modules to create:

- `src/NotionCli/Alias/Slug.hs` — exports `toSlug :: Text -> Text`.
- `src/NotionCli/RichText.hs` — exports `extractPlainText :: Vector RichText -> Text` and `extractTitle :: Vector RichText -> Text`.

Modified modules and their new exports:

In `src/NotionCli/Alias/Db.hs`:

    data RenameResult = RenameOk | RenameOldNotFound | RenameNewExists
    renameAlias :: Connection -> Text -> Text -> Text -> IO RenameResult

In `src/NotionCli/Commands/Alias/Types.hs`:

    data ResourceSource = DirectSource !ResourceRef | SearchSource !Text !(Maybe Int)

    data AliasSetOpts = AliasSetOpts
        { key :: !(Maybe Text)
        , resourceSource :: !ResourceSource
        , description :: !(Maybe Text)
        }

    data AliasRenameOpts = AliasRenameOpts
        { oldKey :: !Text
        , newKey :: !Text
        }

    data ExportFormat = JsonFormat | TsvFormat

    data AliasExportOpts = AliasExportOpts
        { exportFormat :: !ExportFormat
        }

    data AliasImportOpts = AliasImportOpts
        { importFile :: !FilePath
        , dryRun :: !Bool
        , overwrite :: !Bool
        }

    data AliasEntry = AliasEntry
        { key :: !Text
        , resourceType :: !Text
        , resourceId :: !Text
        , description :: !(Maybe Text)
        }

`AliasCommand` gains three new variants: `AliasRename`, `AliasExport`, `AliasImport`.

In `src/NotionCli/Commands/Alias/Handler.hs`:

    handleRename :: ResolvedConfig -> AliasRenameOpts -> IO ()
    handleExport :: ResolvedConfig -> AliasExportOpts -> IO ()
    handleImport :: ResolvedConfig -> AliasImportOpts -> IO ()

The `handleSet` function signature remains the same but its internal logic branches on `DirectSource` vs `SearchSource`.
