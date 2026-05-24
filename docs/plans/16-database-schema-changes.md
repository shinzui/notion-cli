---
id: 16
slug: database-schema-changes
title: "Add support to change the schema of a database"
kind: exec-plan
created_at: 2026-03-31T14:59:33Z
intention: "intention_01kn23jb84exkb8ftbjx1grydy"
---


# Add support to change the schema of a database

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Users can currently view database and data source metadata (`database get`, `datasource get`)
but cannot modify the schema — adding, removing, or renaming properties. After this change,
users will be able to evolve their Notion database schemas entirely from the command line:

```
# Add a checkbox property
notion-cli datasource add-prop <DS_ID> --name "Reviewed" --type checkbox

# Add a select property with initial options
notion-cli datasource add-prop <DS_ID> --name "Priority" --type select --options "High,Medium,Low"

# Remove a property
notion-cli datasource remove-prop <DS_ID> --name "Priority"

# Rename a property
notion-cli datasource rename-prop <DS_ID> --name "Priority" --to "Task Priority"
```

These operations call the Notion `PATCH /v1/data_sources/{id}` endpoint via the
`updateDataSource` method in `notion-client`.


## Progress

- [x] Milestone 1: `datasource add-prop` — add a new property to a data source (2026-03-31)
  - [x] Add `DSAddProp` variant and `DSAddPropOpts` to `DataSource/Types.hs` (2026-03-31)
  - [x] Add `dsAddPropParser` to `DataSource/Parser.hs` (2026-03-31)
  - [x] Create `DataSource/SchemaParse.hs` — parse `--type` string into a `PropertySchema` (2026-03-31)
  - [x] Add handler logic in `DataSource/Handler.hs` — build `UpdateDataSource` and call API (2026-03-31)
  - [x] Add `printSchemaUpdateResult` to `DataSource/Print.hs` (2026-03-31)
  - [x] Register new module in `notion-cli.cabal` (2026-03-31)
  - [x] Wire into `DataSource.hs` re-export module — no changes needed, re-exports via Types/Handler/Parser (2026-03-31)
  - [x] Build and smoke-test with a real data source (2026-03-31)
- [x] Milestone 2: `datasource remove-prop` — remove a property (2026-03-31)
  - [x] Add `DSRemoveProp` variant and `DSRemovePropOpts` to `DataSource/Types.hs` (2026-03-31)
  - [x] Add `dsRemovePropParser` to `DataSource/Parser.hs` (2026-03-31)
  - [x] Add handler logic in `DataSource/Handler.hs` (2026-03-31)
  - [x] Build and smoke-test (2026-03-31)
- [x] Milestone 3: `datasource rename-prop` — rename a property (2026-03-31)
  - [x] Add `DSRenameProp` variant and `DSRenamePropOpts` to `DataSource/Types.hs` (2026-03-31)
  - [x] Add `dsRenamePropParser` to `DataSource/Parser.hs` (2026-03-31)
  - [x] Add handler logic in `DataSource/Handler.hs` — fetch current schema, rebuild with new name (2026-03-31)
  - [x] Build and smoke-test (2026-03-31)
- [x] Milestone 4: Validation and acceptance (2026-03-31)
  - [x] End-to-end test: add property, verify with `datasource get`, remove it, verify removal (2026-03-31)
  - [x] End-to-end test: rename property, verify with `datasource get` (2026-03-31)
  - [x] Run `nix fmt` and ensure clean build (2026-03-31)


## Surprises & Discoveries

- The Types.hs and Handler.hs files had evolved since the plan was written — they now include
  sorting, filtering, and a `Filter.hs` module. All three schema-change commands (add-prop,
  remove-prop, rename-prop) were implemented together in a single pass since the types,
  parsers, and handlers are lightweight and share patterns. This was more efficient than
  three separate milestone commits.


## Decision Log

- Decision: Place schema-change commands under `datasource`, not `database`.
  Rationale: The Notion API (2025-09-03+) manages schema at the data source level, not the
  database level. The CLI already has `datasource get` for viewing schema, so schema
  mutations belong here for consistency. Users who only know their database ID can use
  `database datasources <DB_ID>` to find the data source first.
  Date: 2026-03-31

- Decision: Use three separate subcommands (`add-prop`, `remove-prop`, `rename-prop`) rather
  than a single `schema` subcommand with batch operation flags.
  Rationale: Separate subcommands are discoverable via `--help`, can have type-specific flags
  (e.g., `--options` only on `add-prop`), and match the precedent of `page set`. Each
  operation maps to a single API call.
  Date: 2026-03-31

- Decision: Support a practical subset of property types for `add-prop`; exclude types that
  are system-managed or require complex configuration.
  Rationale: Types like `created_time`, `created_by`, `last_edited_time`, `last_edited_by`,
  `unique_id`, `verification`, `button`, and `place` are either auto-populated by Notion or
  not commonly created by users. Focus on: `title`, `rich_text`, `number`, `select`,
  `multi_select`, `date`, `people`, `files`, `checkbox`, `url`, `email`, `phone_number`,
  `formula`, `relation`, `status`.
  Date: 2026-03-31

- Decision: Set `schemaId = ""` and `schemaName = ""` when constructing `PropertySchema` for
  new properties. The property name is the map key in `UpdateDataSource.properties`; the API
  assigns the internal `id` and uses the map key as the display name.
  Rationale: Matches how the Notion API handles new property creation — the `id` and `name`
  fields inside the property object are ignored for new properties; only the map key matters.
  Date: 2026-03-31


## Outcomes & Retrospective

All four milestones are complete. The three schema-change subcommands (`add-prop`,
`remove-prop`, `rename-prop`) were implemented in a single pass since they share the same
patterns and the total code was small (~145 lines of new handler/parser/print code plus
~120 lines for SchemaParse). All end-to-end smoke tests pass against the "CLI Test Database"
data source. The implementation covers all common property types and provides helpful error
messages when property names are not found or when required type-specific flags are missing.

Key results verified:
- Add checkbox, select (with options), number (with format) — all work correctly
- Rename updates the display name while preserving the property's data
- Remove deletes the property and its data
- Error case: removing a non-existent property prints available properties and exits 1
- `nix build`, `nix fmt`, and all 63 existing tests pass cleanly


## Context and Orientation

### Project structure

`notion-cli` is a Haskell CLI application built with `optparse-applicative` for argument
parsing and `notion-client` (>= 0.6.0.0) for Notion API access. Each command group follows
a four-module pattern:

- `Types.hs` — command ADT and option records
- `Parser.hs` — `optparse-applicative` parsers
- `Handler.hs` — command dispatch, API calls, error handling
- `Print.hs` — human-readable and JSON output formatting

Top-level dispatch lives in `src/NotionCli/Cli.hs`, which defines a `Command` sum type and
routes to each handler.

### Key types in notion-client

**`UpdateDataSource`** (`Notion.V1.DataSources`):
```haskell
data UpdateDataSource = UpdateDataSource
  { title      :: Maybe (Vector RichText)
  , icon       :: Maybe Icon
  , properties :: Maybe (Map Text (Maybe PropertySchema))
  , inTrash    :: Maybe Bool
  , parent     :: Maybe Parent
  }
```

The `properties` field uses nested `Maybe` for PATCH semantics:
- Outer `Nothing` → omit the field entirely (don't touch properties)
- `Just (Map ...)` with `Just schema` → add or update that property
- `Just (Map ...)` with `Nothing` → delete that property (emits JSON `null`)

**`PropertySchema`** (`Notion.V1.Properties`): a sum type with constructors per property
type. Each constructor carries `schemaId :: Text` and `schemaName :: Text` plus
type-specific fields. Key constructors used for creation:

| Constructor | Extra fields |
|---|---|
| `RichTextSchema` | (none) |
| `NumberSchema` | `numberFormat :: NumberFormat` |
| `SelectSchema` | `selectOptions :: Vector SelectOption` |
| `MultiSelectSchema` | `multiSelectOptions :: Vector SelectOption` |
| `CheckboxSchema` | (none) |
| `DateSchema` | (none) |
| `UrlSchema` | (none) |
| `EmailSchema` | (none) |
| `PhoneNumberSchema` | (none) |
| `PeopleSchema` | (none) |
| `FilesSchema` | (none) |
| `FormulaSchema` | `formulaExpression :: Text` |
| `RelationSchema` | `relationDataSourceId :: UUID`, `relationType :: RelationType` |
| `StatusSchema` | `statusOptions :: Vector SelectOption`, `statusGroups :: Vector StatusGroup` |

**`SelectOption`** (`Notion.V1.Properties`):
```haskell
data SelectOption = SelectOption
  { id    :: Maybe Text
  , name  :: Text
  , color :: Maybe SelectColor
  }
```

**`NumberFormat`** (`Notion.V1.Properties`): `NumberPlain`, `NumberWithCommas`, `Percent`,
`Dollar`, `Euro`, `Pound`, `Yen`, etc.

**`Methods`** (`Notion.V1`): includes `updateDataSource :: DataSourceID -> UpdateDataSource -> IO DataSourceObject`.

### Existing data source commands

`src/NotionCli/Commands/DataSource/Types.hs` currently defines:
```haskell
data DataSourceCommand
    = DSGet !DSGetOpts
    | DSQuery !DSQueryOpts
    | DSViews !DSViewsOpts
    | DSSearch !DSSearchOpts
```

`src/NotionCli/Commands/DataSource/Parser.hs` registers subcommands: `get`, `query`,
`views`, `search`.

`src/NotionCli/Commands/DataSource/Handler.hs` dispatches to each and uses
`resolveWithFzf` for ID resolution.

`src/NotionCli/Commands/DataSource/Print.hs` already has `printDataSource` which shows
the schema, plus `schemaTypeName` for property type display.

### Relevant precedent: `page set`

The `page set` command (plan 12) follows the same pattern we will use:
1. Resolve the resource ID via FZF/alias
2. Fetch the parent's schema to validate input
3. Parse user input (`--prop NAME=VALUE`) into typed values
4. Call the update API
5. Print confirmation

For schema changes, the pattern is simpler: we construct a `PropertySchema` from CLI
flags rather than parsing property *values*.


## Plan of Work

### Milestone 1: `datasource add-prop`

**Scope**: Add a new subcommand that creates a property on a data source. At the end of
this milestone, the user can run:

```
notion-cli datasource add-prop <DS_ID> --name "Notes" --type rich_text
notion-cli datasource add-prop <DS_ID> --name "Priority" --type select --options "High,Medium,Low"
notion-cli datasource add-prop <DS_ID> --name "Budget" --type number --number-format dollar
```

**Acceptance**: Running `datasource get <DS_ID>` after `add-prop` shows the new property
in the schema listing.

#### Step 1: Extend types

In `src/NotionCli/Commands/DataSource/Types.hs`:

- Add `DSAddProp !DSAddPropOpts` to the `DataSourceCommand` sum type.
- Define `DSAddPropOpts`:
  ```haskell
  data DSAddPropOpts = DSAddPropOpts
      { dataSourceId :: !(Maybe Text)
      , propName     :: !Text
      , propType     :: !Text
      , options      :: !(Maybe Text)        -- comma-separated, for select/multi_select/status
      , numberFormat :: !(Maybe Text)        -- for number type
      , formula      :: !(Maybe Text)        -- for formula type
      , relatedDs    :: !(Maybe Text)        -- data source ID for relation type
      }
  ```

#### Step 2: Create `DataSource/SchemaParse.hs`

New file `src/NotionCli/Commands/DataSource/SchemaParse.hs`. This module converts raw CLI
strings into a `PropertySchema`:

```haskell
module NotionCli.Commands.DataSource.SchemaParse (
    buildPropertySchema,
    parseNumberFormat,
) where
```

`buildPropertySchema` takes the type string and optional configuration, returns
`Either Text PropertySchema`. Logic:

- `"rich_text"` / `"text"` → `RichTextSchema "" ""`
- `"number"` → `NumberSchema "" "" fmt` where `fmt` comes from `--number-format` or
  defaults to `NumberPlain`
- `"select"` → `SelectSchema "" "" opts` where `opts` are parsed from `--options`
- `"multi_select"` → `MultiSelectSchema "" "" opts`
- `"checkbox"` → `CheckboxSchema "" ""`
- `"date"` → `DateSchema "" ""`
- `"url"` → `UrlSchema "" ""`
- `"email"` → `EmailSchema "" ""`
- `"phone_number"` / `"phone"` → `PhoneNumberSchema "" ""`
- `"people"` → `PeopleSchema "" ""`
- `"files"` → `FilesSchema "" ""`
- `"formula"` → requires `--formula`, `FormulaSchema "" "" expr`
- `"relation"` → requires `--related-ds`, `RelationSchema "" "" dsId SingleProperty`
- `"status"` → `StatusSchema "" "" opts []`
- `"title"` → `TitleSchema "" ""`
- Unknown → `Left "Unknown property type: ..."`

`parseNumberFormat` converts a string to `NumberFormat`:
- `"number"` → `NumberPlain`, `"number_with_commas"` → `NumberWithCommas`,
  `"percent"` → `Percent`, `"dollar"` → `Dollar`, `"euro"` → `Euro`, etc.
- Unknown → `Left "Unknown number format: ..."`

Helper `parseSelectOptions :: Text -> Vector SelectOption` splits on commas, trims, wraps
each in `SelectOption{id = Nothing, name = ..., color = Nothing}`.

#### Step 3: Add parser

In `src/NotionCli/Commands/DataSource/Parser.hs`:

- Add `command "add-prop"` to the subparser chain with `progDesc "Add a new property to the schema"`.
- `dsAddPropParser :: Parser DSAddPropOpts` with:
  - Optional positional `DATA_SOURCE_ID_OR_ALIAS`
  - Required `--name NAME`
  - Required `--type TYPE`
  - Optional `--options "Opt1,Opt2,..."` (for select/multi_select/status)
  - Optional `--number-format FORMAT` (for number)
  - Optional `--formula EXPRESSION` (for formula)
  - Optional `--related-ds DS_ID` (for relation)

#### Step 4: Add handler logic

In `src/NotionCli/Commands/DataSource/Handler.hs`:

- Import `SchemaParse.buildPropertySchema` and `Notion.V1.DataSources (UpdateDataSource(..))`.
- Add a case for `DSAddProp DSAddPropOpts{..}`:
  1. Resolve data source ID with `resolveWithFzf`.
  2. Call `buildPropertySchema` with the type string and optional config.
  3. On `Left err` → print error to stderr and `exitFailure`.
  4. On `Right schema` → call `updateDataSource methods (UUID resolvedId) updateReq` where
     `updateReq = UpdateDataSource Nothing Nothing (Just (Map.singleton propName (Just schema))) Nothing Nothing`.
  5. Call `printSchemaUpdateResult "added" propName updatedDs`.

#### Step 5: Add print function

In `src/NotionCli/Commands/DataSource/Print.hs`:

- Add `printSchemaUpdateResult :: Text -> Text -> DataSourceObject -> IO ()`:
  ```
  ✓ Property "Notes" added to "My Database"

  Properties
    Name        title
    Notes       rich_text      ← (new)
    Status      status (3 options)
  ```
  Shows a confirmation line, then the full schema listing. The newly affected property is
  annotated if it matches `propName`.

#### Step 6: Register module

In `notion-cli.cabal`, add `NotionCli.Commands.DataSource.SchemaParse` to `exposed-modules`.

#### Step 7: Build and test

```
cd /Users/shinzui/Keikaku/bokuno/notion-cli
nix build
```

Smoke-test against a real data source:
```
result/bin/notion-cli datasource add-prop <DS_ID> --name "TestProp" --type checkbox
result/bin/notion-cli datasource get <DS_ID>
```

---

### Milestone 2: `datasource remove-prop`

**Scope**: Add a subcommand to remove a property from a data source schema. At the end:

```
notion-cli datasource remove-prop <DS_ID> --name "TestProp"
```

**Acceptance**: Running `datasource get <DS_ID>` afterward no longer lists the property.

#### Step 1: Extend types

In `src/NotionCli/Commands/DataSource/Types.hs`:

- Add `DSRemoveProp !DSRemovePropOpts` to `DataSourceCommand`.
- Define:
  ```haskell
  data DSRemovePropOpts = DSRemovePropOpts
      { dataSourceId :: !(Maybe Text)
      , propName     :: !Text
      }
  ```

#### Step 2: Add parser

In `src/NotionCli/Commands/DataSource/Parser.hs`:

- Add `command "remove-prop"` with `progDesc "Remove a property from the schema"`.
- `dsRemovePropParser` with optional positional DS ID and required `--name NAME`.

#### Step 3: Add handler logic

In `src/NotionCli/Commands/DataSource/Handler.hs`:

- Add case for `DSRemoveProp`:
  1. Resolve data source ID.
  2. Optionally fetch current schema first to verify the property exists (fail with helpful
     error listing available properties if not found).
  3. Call `updateDataSource` with `properties = Just (Map.singleton propName Nothing)`.
  4. Print confirmation using `printSchemaUpdateResult "removed" propName updatedDs`.

---

### Milestone 3: `datasource rename-prop`

**Scope**: Add a subcommand to rename a property. At the end:

```
notion-cli datasource rename-prop <DS_ID> --name "OldName" --to "NewName"
```

**Acceptance**: Running `datasource get <DS_ID>` shows the property under its new name.

#### Step 1: Extend types

In `src/NotionCli/Commands/DataSource/Types.hs`:

- Add `DSRenameProp !DSRenamePropOpts` to `DataSourceCommand`.
- Define:
  ```haskell
  data DSRenamePropOpts = DSRenamePropOpts
      { dataSourceId :: !(Maybe Text)
      , propName     :: !Text
      , newName      :: !Text
      }
  ```

#### Step 2: Add parser

In `src/NotionCli/Commands/DataSource/Parser.hs`:

- Add `command "rename-prop"` with `progDesc "Rename a property in the schema"`.
- `dsRenamePropParser` with optional positional DS ID, required `--name NAME`, and
  required `--to NEW_NAME`.

#### Step 3: Add handler logic

In `src/NotionCli/Commands/DataSource/Handler.hs`:

- Add case for `DSRenameProp`:
  1. Resolve data source ID.
  2. Fetch current data source with `retrieveDataSource` to get the existing schema.
  3. Look up `propName` in the properties map. If absent, fail with error listing available
     property names.
  4. Build an updated schema entry: take the existing `PropertySchema`, set
     `schemaName = newName` (using record update syntax on the specific constructor).
  5. Call `updateDataSource` with
     `properties = Just (Map.singleton propName (Just updatedSchema))`.
  6. Print confirmation: `printSchemaUpdateResult "renamed" newName updatedDs`.

Note: Renaming works by sending the existing property name as the map key and setting the
`name` field inside the schema to the new name. The Notion API interprets this as a rename
operation.

A helper `renameSchema :: Text -> PropertySchema -> PropertySchema` in `SchemaParse.hs`
updates the `schemaName` field across all constructors.

---

### Milestone 4: Validation and acceptance

**Scope**: Full round-trip testing and final cleanup.

1. Add a property, verify it appears in `datasource get --json`.
2. Rename the property, verify the new name appears.
3. Remove the property, verify it no longer appears.
4. Run `nix fmt` to ensure formatting compliance.
5. Clean build with `nix build`.


## Concrete Steps

All commands run from the project root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

### Build

```
nix build
```

Expected: produces `result/bin/notion-cli`.

### Smoke tests

```
# Add a property
result/bin/notion-cli datasource add-prop <DS_ID> --name "TestCheckbox" --type checkbox

# Expected output:
# ✓ Property "TestCheckbox" added to "My Database"
#
# Properties
#   Name           title
#   TestCheckbox   checkbox
#   ...

# Verify
result/bin/notion-cli datasource get <DS_ID>

# Rename
result/bin/notion-cli datasource rename-prop <DS_ID> --name "TestCheckbox" --to "Reviewed"

# Remove
result/bin/notion-cli datasource remove-prop <DS_ID> --name "Reviewed"
```

### Format check

```
nix fmt
```


## Validation and Acceptance

1. **Add property**: `datasource add-prop <DS_ID> --name "X" --type checkbox` succeeds.
   `datasource get <DS_ID> --json` output includes `"X"` with type `"checkbox"` in the
   properties map.

2. **Add select with options**: `datasource add-prop <DS_ID> --name "Y" --type select --options "A,B,C"` succeeds. `datasource get <DS_ID> --json` shows `"Y"` with 3 select
   options named A, B, C.

3. **Add number with format**: `datasource add-prop <DS_ID> --name "Z" --type number --number-format percent` succeeds. JSON output shows number format as `"percent"`.

4. **Remove property**: `datasource remove-prop <DS_ID> --name "X"` succeeds. Property no
   longer appears in `datasource get`.

5. **Remove non-existent property**: `datasource remove-prop <DS_ID> --name "Nonexistent"`
   prints an error listing available properties and exits with code 1.

6. **Rename property**: `datasource rename-prop <DS_ID> --name "Y" --to "Category"`
   succeeds. `datasource get` shows "Category" instead of "Y".

7. **Clean build**: `nix build` succeeds with no warnings.

8. **Formatting**: `nix fmt` produces no changes.


## Idempotence and Recovery

- **`add-prop`**: Adding a property that already exists will update it (Notion API PATCH
  semantics). Running the same `add-prop` command twice is safe.
- **`remove-prop`**: Removing a property that doesn't exist will succeed silently at the API
  level (the map entry with `null` is ignored). Our handler validates existence first and
  warns the user.
- **`rename-prop`**: Renaming requires fetching the current schema first, so it always
  operates on current state. Running the same rename twice after the first succeeds will
  fail because the old name no longer exists.
- All operations are undoable: removing can be reversed by re-adding, renaming can be
  reversed by renaming back, and adding can be reversed by removing. However, removing a
  property **permanently deletes its data** in all pages — this is a destructive Notion API
  operation and cannot be undone.


## Interfaces and Dependencies

### Libraries

- **notion-client** (>= 0.6.0.0): provides `updateDataSource`, `retrieveDataSource`,
  `UpdateDataSource`, `PropertySchema`, `SelectOption`, `NumberFormat`, `RelationType`.
- **optparse-applicative**: CLI argument parsing.
- **containers**: `Data.Map.Strict` for the properties map.
- **vector**: `Data.Vector` for `SelectOption` vectors.

### New module

In `src/NotionCli/Commands/DataSource/SchemaParse.hs`, define:

```haskell
buildPropertySchema
    :: Text                -- property type string (e.g. "select")
    -> Maybe Text          -- --options value
    -> Maybe Text          -- --number-format value
    -> Maybe Text          -- --formula value
    -> Maybe Text          -- --related-ds value
    -> Either Text PropertySchema

renameSchema :: Text -> PropertySchema -> PropertySchema

parseNumberFormat :: Text -> Either Text NumberFormat

parseSelectOptions :: Text -> Vector SelectOption
```

### Modified modules

- `src/NotionCli/Commands/DataSource/Types.hs`: add `DSAddProp`, `DSRemoveProp`,
  `DSRenameProp` variants and their option records.
- `src/NotionCli/Commands/DataSource/Parser.hs`: add three subcommand parsers.
- `src/NotionCli/Commands/DataSource/Handler.hs`: add three handler cases.
- `src/NotionCli/Commands/DataSource/Print.hs`: add `printSchemaUpdateResult`.
- `src/NotionCli/Commands/DataSource.hs`: no changes needed (re-exports via Types/Handler/Parser).
- `notion-cli.cabal`: add `NotionCli.Commands.DataSource.SchemaParse` to `exposed-modules`.
