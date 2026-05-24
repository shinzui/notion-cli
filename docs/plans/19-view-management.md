---
id: 19
slug: view-management
title: "Add View Management Commands"
kind: exec-plan
created_at: 2026-03-31T15:17:37Z
intention: "intention_01kn26gbf2etc8fem9m73jjer6"
---


# Add View Management Commands

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can create new views on Notion data sources and update existing
views — configuring name, type, sorts, filters, and view-type-specific settings — entirely
from the CLI. Currently the CLI can only *list* views via `datasource views`. This plan
adds a full `view` command group with `get`, `create`, `update`, and `delete` subcommands,
bringing view lifecycle management on par with the existing page and block commands.

User-visible behavior after implementation:

```
# Create a table view on a data source
notion-cli view create <DS_ID> --name "Sprint Board" --type board

# Create a view with sorts
notion-cli view create <DS_ID> --name "By Date" --type table --sort "Created:desc"

# Retrieve view details (including configuration)
notion-cli view get <VIEW_ID>
notion-cli view get <VIEW_ID> --json

# Update a view's name
notion-cli view update <VIEW_ID> --name "Renamed View"

# Update sorts on a view
notion-cli view update <VIEW_ID> --sort "Status:asc" --sort "Name:desc"

# Pass raw JSON filter or configuration
notion-cli view create <DS_ID> --name "Filtered" --type table \
  --filter-json '{"property":"Status","status":{"equals":"Done"}}'

# Delete a view
notion-cli view delete <VIEW_ID>
```


## Progress

- [x] Milestone 1: Core types and parser (`Types.hs`, `Parser.hs`) — 2026-03-31
- [x] Milestone 2: Print module (`Print.hs`) — 2026-03-31
- [x] Milestone 3: Handler module (`Handler.hs`) — 2026-03-31
- [x] Milestone 4: Wire into CLI (`View.hs`, `Cli.hs`, `notion-cli.cabal`) — 2026-03-31
- [x] Milestone 5: Alias support for views (`Alias/Types.hs`, `Fzf/AliasSelector.hs`) — 2026-03-31
- [x] Milestone 6: Validation — build, test, CLI help verified — 2026-03-31


## Surprises & Discoveries

- `ViewObject` from notion-client does not have a `ToJSON` instance, so `printViewJson` constructs the JSON object manually (same pattern as `printDataSourceJson`).
- Adding `ViewResource` to `ResourceType` required updating four pattern matches in `Fzf/AliasSelector.hs` to avoid incomplete-pattern warnings under `-Wall`.
- The Notion API requires `database_id` when creating a view — `data_source_id` alone is not sufficient. Added `--database` flag to `view create` to support this. Discovered during manual testing.


## Decision Log

- Decision: Introduce a new top-level `view` command group rather than adding subcommands under `datasource`.
  Rationale: Views have their own ID space and lifecycle (get/update/delete by view ID alone). A top-level group aligns with the existing `page`, `block`, `comment` pattern. The existing `datasource views` list command remains unchanged.
  Date: 2026-03-31

- Decision: Use raw JSON passthrough (`--filter-json`, `--config-json`) for filter and view-type-specific configuration rather than building a typed DSL.
  Rationale: The notion-client library models these fields as `Value` (raw JSON). Building a typed CLI DSL for all 10 view types' configurations is a large scope expansion. Raw JSON is immediately functional and covers all cases. A typed DSL can be layered on later. We do reuse the existing `--sort PROPERTY:dir` pattern from the datasource query command since sorts have a simple, well-defined structure.
  Date: 2026-03-31

- Decision: Add `ViewResource` to the alias `ResourceType` enum so users can alias view IDs.
  Rationale: Consistent with how page, database, and data-source IDs can be aliased. View IDs are opaque UUIDs that benefit from human-readable aliases.
  Date: 2026-03-31


## Outcomes & Retrospective

All milestones completed. The `view` command group is fully wired with `get`, `create`, `update`, and `delete` subcommands. The implementation follows the established four-module pattern (Types/Parser/Print/Handler). Build is clean under `-Wall`, all 63 existing tests pass, and `nix fmt` is satisfied. View alias support (`ViewResource`) is integrated into the FZF selector and alias resolution system.

Manual smoke test passed against "CLI Test Database" (data source `b2d48a00-a08e-4d67-9ff3-67ac41375a78`):
- `view create` with `--database` flag — created table view successfully
- `view get` — retrieved view details in both human and JSON format
- `view update --name --sort` — renamed view and added ascending sort, verified via JSON
- `view delete` — deleted view successfully


## Context and Orientation

### Project structure

This is a Haskell CLI application built with Cabal and Nix. The source lives in `src/NotionCli/`.
Each command group follows a four-module pattern:

| Module      | Purpose                                      |
|-------------|----------------------------------------------|
| `Types.hs`  | Command ADT and option record types          |
| `Parser.hs` | optparse-applicative parsers for CLI flags    |
| `Handler.hs`| Command logic using `Methods` from notion-client |
| `Print.hs`  | Human-readable and JSON output formatting     |

A thin re-export module (e.g., `Commands/View.hs`) exposes the three public symbols:
the command type, the parser, and the handler.

### Key files

- `src/NotionCli/Cli.hs` — top-level command registration; defines the `Command` ADT and wires parsers/handlers
- `src/NotionCli/Commands/DataSource/Handler.hs` — existing `DSViews` handler showing how `listViews` is called
- `src/NotionCli/Commands/DataSource/Print.hs` — existing `printViews`, `viewTypeText` helpers
- `src/NotionCli/Alias/Types.hs` — `ResourceType` enum (`PageResource | DatabaseResource | DataSourceResource`)
- `src/NotionCli/Fzf/AliasSelector.hs` — `resolveWithFzf` function for ID resolution
- `notion-cli.cabal` — module registration and dependency list

### Notion-client library types (from `Notion.V1.Views`)

```haskell
-- Response type
data ViewObject = ViewObject
  { id :: ViewID
  , parent :: Maybe Value
  , name :: Maybe Text
  , type_ :: Maybe ViewType
  , createdTime :: Maybe POSIXTime
  , lastEditedTime :: Maybe POSIXTime
  , url :: Maybe Text
  , dataSourceId :: Maybe UUID
  , createdBy :: Maybe UserReference
  , lastEditedBy :: Maybe UserReference
  , filter :: Maybe Value
  , sorts :: Maybe (Vector Value)
  , quickFilters :: Maybe Value
  , configuration :: Maybe Value
  , dashboardViewId :: Maybe ViewID
  , object :: Maybe ObjectType
  }

-- Creation request
data CreateView = CreateView
  { dataSourceId :: UUID
  , name :: Text
  , type_ :: ViewType
  , databaseId :: Maybe UUID
  , viewId :: Maybe ViewID
  , filter :: Maybe Value
  , sorts :: Maybe (Vector Value)
  , quickFilters :: Maybe Value
  , configuration :: Maybe Value
  , position :: Maybe Value
  }

-- Update request (all optional)
data UpdateView = UpdateView
  { name :: Maybe Text
  , filter :: Maybe Value
  , sorts :: Maybe (Vector Value)
  , quickFilters :: Maybe Value
  , configuration :: Maybe Value
  }

data ViewType
  = TableView | BoardView | ListViewType | CalendarView | TimelineView
  | GalleryView | FormView | ChartView | MapView | DashboardView
```

### Methods available

```haskell
createView    :: CreateView -> IO ViewObject
retrieveView  :: ViewID -> IO ViewObject
updateView    :: ViewID -> UpdateView -> IO ViewObject
deleteView    :: ViewID -> IO ViewObject
```


## Plan of Work

### Milestone 1: Core types and parser

Create `src/NotionCli/Commands/View/Types.hs` with:

- `ViewCommand` ADT with four constructors: `VGet`, `VCreate`, `VUpdate`, `VDelete`
- `VGetOpts` — view ID (optional, for FZF), output format
- `VCreateOpts` — data source ID, name, view type, optional sorts, optional filter JSON, optional config JSON, output format
- `VUpdateOpts` — view ID, optional name, optional sorts, optional filter JSON, optional config JSON, output format
- `VDeleteOpts` — view ID

Create `src/NotionCli/Commands/View/Parser.hs` with:

- `viewCommandParser` — subparser with `get`, `create`, `update`, `delete` subcommands
- `parseViewType` — `ReadM ViewType` for the `--type` flag
- Reuse the `parseSortSpec` pattern from `DataSource/Parser.hs` for `--sort`
- `--filter-json` and `--config-json` accept raw JSON strings

### Milestone 2: Print module

Create `src/NotionCli/Commands/View/Print.hs` with:

- `printView` — human-readable display of a single `ViewObject` showing name, type, ID, URL, data source, timestamps, and whether filter/sorts/config are present
- `printViewJson` — pretty-printed JSON of the full `ViewObject`
- `printViewCreated` / `printViewUpdated` / `printViewDeleted` — confirmation messages with the view name and ID
- Reuse `viewTypeText` from `DataSource/Print.hs` (or move it to a shared location)

### Milestone 3: Handler module

Create `src/NotionCli/Commands/View/Handler.hs` with:

- `handleViewCommand` dispatching on the `ViewCommand` ADT
- `VGet` — calls `retrieveView`, prints result
- `VCreate` — resolves data source ID, builds `CreateView` from options (converting `--sort` specs to JSON sort objects, passing `--filter-json` and `--config-json` through), calls `createView`, prints confirmation
- `VUpdate` — resolves view ID, builds `UpdateView`, calls `updateView`, prints confirmation
- `VDelete` — resolves view ID, calls `deleteView`, prints confirmation

Sort conversion: each `SortSpec{property, direction}` becomes
`object ["property" .= property, "direction" .= "ascending"|"descending"]`.

### Milestone 4: Wire into CLI

Create `src/NotionCli/Commands/View.hs` re-exporting `ViewCommand`, `viewCommandParser`, `handleViewCommand`.

In `src/NotionCli/Cli.hs`:
- Add `View !ViewCommand` constructor to the `Command` ADT
- Import the `View` module
- Add `command "view"` to `commandsParser`
- Add `View viewCmd -> handleViewCommand ...` to `handleCommand`

In `notion-cli.cabal`:
- Add the five new modules to the `exposed-modules` list

### Milestone 5: Alias support for views

In `src/NotionCli/Alias/Types.hs`:
- Add `ViewResource` constructor to `ResourceType`
- Add `"view" -> Just ViewResource` and `ViewResource -> "view"` to the conversion functions

### Milestone 6: Validation

- Run `cabal build` — must compile with no errors or warnings
- Run `nix fmt` — must pass
- Run `cabal test` — existing tests must still pass
- Run `notion-cli view --help` — verify subcommands appear
- Run `notion-cli view create` / `view get` / `view update` against a real data source to verify end-to-end behavior


## Concrete Steps

All commands assume the working directory is the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

### Milestone 1

1. Create `src/NotionCli/Commands/View/Types.hs`
2. Create `src/NotionCli/Commands/View/Parser.hs`
3. Verify syntax: `cabal build --only-configure` (should succeed if modules are not yet registered — just check parse)

### Milestone 2

4. Create `src/NotionCli/Commands/View/Print.hs`

### Milestone 3

5. Create `src/NotionCli/Commands/View/Handler.hs`

### Milestone 4

6. Create `src/NotionCli/Commands/View.hs`
7. Edit `src/NotionCli/Cli.hs` — add `View` command variant and wiring
8. Edit `notion-cli.cabal` — register the five new modules

### Milestone 5

9. Edit `src/NotionCli/Alias/Types.hs` — add `ViewResource`

### Milestone 6

10. Run `nix fmt`
11. Run `cabal build`
12. Run `cabal test`
13. Run `notion-cli view --help` and verify output
14. Manual smoke test: create a view, retrieve it, update it, delete it


## Validation and Acceptance

**Build:**
```
cabal build
```
Expected: compiles with zero warnings under `-Wall`.

**Tests:**
```
cabal test
```
Expected: all existing tests pass (URL tests, filter tests).

**CLI help:**
```
notion-cli view --help
```
Expected output includes subcommands: `get`, `create`, `update`, `delete`.

**Create a view:**
```
notion-cli view create <DS_ID> --name "Test View" --type table
```
Expected: prints confirmation with view name, type, and ID.

**Retrieve a view:**
```
notion-cli view get <VIEW_ID> --json
```
Expected: prints full JSON including filter, sorts, configuration fields.

**Update a view:**
```
notion-cli view update <VIEW_ID> --name "Updated Name" --sort "Status:asc"
```
Expected: prints confirmation with updated name.

**Delete a view:**
```
notion-cli view delete <VIEW_ID>
```
Expected: prints confirmation that view was deleted.


## Idempotence and Recovery

All file creation/editing steps are idempotent — re-running produces the same result.
`cabal build` is safe to repeat. View creation in Notion is *not* idempotent (each call creates a new view), but the CLI invocation itself has no side effects until the user explicitly runs it. If a create fails mid-flight, the user can retry without cleanup.


## Interfaces and Dependencies

**Library dependency:** `notion-client >= 0.6.0.0` (already declared in `notion-cli.cabal`)

**Imports from notion-client:**

```haskell
import Notion.V1 (Methods(..))
import Notion.V1.Common (UUID(..))
import Notion.V1.Views (ViewObject(..), ViewType(..), CreateView(..), UpdateView(..))
```

**New modules and their key exports:**

In `src/NotionCli/Commands/View/Types.hs`:
```haskell
data ViewCommand = VGet !VGetOpts | VCreate !VCreateOpts | VUpdate !VUpdateOpts | VDelete !VDeleteOpts

data VGetOpts = VGetOpts
  { viewId :: !(Maybe Text)
  , outputFormat :: !OutputFormat
  }

data VCreateOpts = VCreateOpts
  { dataSourceId :: !(Maybe Text)
  , viewName :: !Text
  , viewType :: !ViewType
  , sorts :: ![SortSpec]
  , filterJson :: !(Maybe Text)
  , configJson :: !(Maybe Text)
  , outputFormat :: !OutputFormat
  }

data VUpdateOpts = VUpdateOpts
  { viewId :: !(Maybe Text)
  , viewName :: !(Maybe Text)
  , sorts :: ![SortSpec]
  , filterJson :: !(Maybe Text)
  , configJson :: !(Maybe Text)
  , outputFormat :: !OutputFormat
  }

data VDeleteOpts = VDeleteOpts
  { viewId :: !(Maybe Text)
  }
```

In `src/NotionCli/Commands/View/Parser.hs`:
```haskell
viewCommandParser :: Parser ViewCommand
```

In `src/NotionCli/Commands/View/Handler.hs`:
```haskell
handleViewCommand :: FzfConfig -> ResolvedConfig -> Methods -> ViewCommand -> IO ()
```

In `src/NotionCli/Commands/View/Print.hs`:
```haskell
printView :: ViewObject -> IO ()
printViewJson :: ViewObject -> IO ()
printViewCreated :: ViewObject -> IO ()
printViewUpdated :: ViewObject -> IO ()
printViewDeleted :: ViewObject -> IO ()
```

In `src/NotionCli/Commands/View.hs`:
```haskell
-- re-exports ViewCommand, viewCommandParser, handleViewCommand
```

In `src/NotionCli/Alias/Types.hs` (modified):
```haskell
data ResourceType = PageResource | DatabaseResource | DataSourceResource | ViewResource
```
