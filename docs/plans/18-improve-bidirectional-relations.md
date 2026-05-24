---
id: 18
slug: improve-bidirectional-relations
title: "Improve bidirectional relation ergonomics"
kind: exec-plan
created_at: 2026-04-01T14:16:10Z
intention: "intention_01kn250zp2ekmthvn439x9ktnb"
---


# Improve bidirectional relation ergonomics

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Users can already set relation properties on pages via comma-separated UUID lists
(`page set --prop "Tasks=uuid1,uuid2"`), but the experience is unergonomic in several
ways:

1. **No incremental edits** — setting a relation replaces the entire list; there is no
   way to add or remove a single entry without re-specifying every existing relation.
2. **Opaque display** — `page props` shows relation values as a count ("3 relations")
   with no page titles, no UUIDs, and no indication of whether the relation is
   one-way or bidirectional.
3. **No alias support in relation values** — unlike page/datasource IDs elsewhere in
   the CLI, relation values must be raw UUIDs; aliases and Notion URLs are not
   accepted.
4. **No schema detail for relations** — `datasource get` shows `relation` with no
   further metadata (target data source, single vs. dual, synced property name).

After this plan is implemented a user will be able to:

- View full relation details: each related page's UUID and title, plus schema info
  about whether the relation is one-way or bidirectional (and, for dual relations,
  the synced property name on the other side).
- Add or remove individual relation entries without replacing the entire list, using
  `+=` and `-=` operators.
- Use aliases and Notion share URLs (not just raw UUIDs) when specifying relation
  page IDs.
- See rich schema information for relation properties when inspecting a data source.


## Progress

- [x] Milestone 1: Rich relation display in `page props` (2026-04-01)
  - [x] Show each related page UUID in `formatPropertyValue` for `RelationValue` (2026-04-01)
  - [x] Fetch and display related page titles alongside UUIDs (2026-04-01)
  - [x] Indicate relation count in parentheses at the end (2026-04-01)
- [x] Milestone 2: Rich relation schema display in `datasource get` (2026-04-01)
  - [x] Show target data source ID in `schemaTypeName` for `RelationSchema` (2026-04-01)
  - [x] Show relation type (single_property / dual_property) (2026-04-01)
  - [x] For dual relations, show the synced property name (2026-04-01)
- [x] Milestone 3: Alias and URL resolution in relation values (2026-04-01)
  - [x] Resolve each comma-separated relation token through `resolveIdOrAlias` (2026-04-01)
  - [x] Accept Notion share URLs as relation targets (2026-04-01)
  - [x] Thread config (data dir, workspace) into `parseAssignment` for post-processing (2026-04-01)
- [x] Milestone 4: Incremental add/remove for relation properties (2026-04-01)
  - [x] Introduce `+=` and `-=` assignment operators in `page set --prop` (2026-04-01)
  - [x] For `+=`, read existing relations, append new entries, deduplicate (2026-04-01)
  - [x] For `-=`, read existing relations, remove specified entries (2026-04-01)
  - [x] Support alias/URL resolution in `+=` and `-=` values (2026-04-01)


## Surprises & Discoveries

- `parsePropertyValue` stayed pure as planned — the IO resolution step (`resolveRelationIds`)
  slots cleanly between parsing and returning the result.
- The `propValueType` helper for error messages duplicates name logic from `Print.hs`, but
  the handler should not depend on Print, so the duplication is acceptable.


## Decision Log

- Decision: Scope limited to relation ergonomics — no new subcommands, no reverse-lookup queries.
  Rationale: The Notion API does not provide a dedicated "find pages that relate to X" endpoint;
  such a feature would require querying every data source with a relation filter, which is
  impractical as a general command. Users can already do point queries with
  `datasource query --where "Prop:contains:UUID"`.
  Date: 2026-03-31

- Decision: Use `+=` / `-=` syntax for incremental relation edits rather than separate
  `--add-relation` / `--remove-relation` flags.
  Rationale: Keeps the existing `--prop` interface consistent. The `=` operator already means
  "replace"; `+=` for append and `-=` for remove is intuitive and avoids flag proliferation.
  Date: 2026-03-31

- Decision: Fetch related page titles by calling `retrievePage` for each relation ref.
  Rationale: The Notion API does not return titles in relation property values — only page IDs.
  Fetching each page is an N+1 pattern but relation lists are typically small (< 20 entries).
  We will do this only in the `page props` display path, not in bulk query results.
  Date: 2026-03-31

- Decision: Thread IO capability into property parsing via a new `resolveRelationIds`
  function rather than making `parsePropertyValue` itself effectful.
  Rationale: `parsePropertyValue` is a pure function used in many call sites. Rather than
  making the entire function `IO`, we add a post-processing step that resolves aliases in
  relation values. This keeps the pure core intact.
  Date: 2026-03-31


## Outcomes & Retrospective

All four milestones completed on 2026-04-01.

**What was delivered**:
- `page props` now shows each related page's UUID and title on indented lines, with
  "(inaccessible)" fallback for pages that cannot be fetched.
- `datasource get` shows relation target data source ID, one-way vs. two-way type, and
  synced property name for dual relations.
- Relation values in `page set --prop` accept aliases and Notion share URLs via
  `resolveIdOrAlias`, matching the UX of other ID arguments throughout the CLI.
- `+=` and `-=` operators enable incremental relation edits without replacing the
  entire list.

**Design decisions that worked well**:
- Keeping `parsePropertyValue` pure and adding resolution as a post-processing step
  in the handler avoided churn across the codebase.
- Using the existing `resolveIdOrAlias` infrastructure meant no new alias machinery
  was needed.
- The `+=`/`-=` parser reuses the same `--prop` flag, keeping the CLI surface small.

**Gaps**:
- People properties do not support `+=`/`-=` yet — only relations. This could be
  added if needed but user IDs rarely change incrementally.


## Context and Orientation

### Project overview

`notion-cli` is a Haskell CLI tool for interacting with Notion workspaces. It uses the
`notion-client` library (>= 0.6.0.0) for API types and HTTP calls. Commands follow a
four-module pattern: `Types.hs` (ADT + option records), `Parser.hs` (optparse-applicative),
`Handler.hs` (API calls / dispatch), `Print.hs` (human + JSON output).

### Key files

| File | Purpose |
|------|---------|
| `src/NotionCli/Commands/Page/PropertyParse.hs` | Parses raw text into `PropertyValue` based on schema |
| `src/NotionCli/Commands/Page/Print.hs` | Renders page properties; `formatPropertyValue` handles each type |
| `src/NotionCli/Commands/Page/Handler.hs` | Orchestrates `page set` — calls `parseAssignment`, `updatePage` |
| `src/NotionCli/Commands/Page/Parser.hs` | optparse-applicative parser for page subcommands |
| `src/NotionCli/Commands/Page/Types.hs` | `PageSetOpts` with `propAssignments :: [(Text, Text)]` |
| `src/NotionCli/Commands/DataSource/Print.hs` | Renders data source schemas; `schemaTypeName` per property type |
| `src/NotionCli/Alias/Resolve.hs` | `resolveIdOrAlias` — resolves UUID, alias, or Notion URL to raw ID |
| `src/NotionCli/Config/Types.hs` | `ResolvedConfig` with `dataDir` and workspace name |

### Notion API types (from `notion-client`)

```haskell
-- Relation schema on a data source property
data RelationType
  = SingleProperty
  | DualProperty { syncedPropertyId :: Text, syncedPropertyName :: Text }

data PropertySchema = ...
  | RelationSchema
      { schemaId :: Text
      , schemaName :: Text
      , relationDataSourceId :: UUID
      , relationType :: RelationType
      }
  | ...

-- Relation value on a page property
newtype RelationRef = RelationRef { id :: UUID }

data PropertyValue = ...
  | RelationValue Text (Vector RelationRef)
  | ...

-- Smart constructor
relationValue :: [UUID] -> PropertyValue
```

### Current behavior

- **Setting relations**: `page set --prop "Tasks=<uuid1>,<uuid2>"` parses comma-separated
  UUIDs and calls `relationValue`. Replaces the entire list.
- **Displaying relations**: `page props` shows `RelationValue _ refs` as
  `"3 relations"` (count only).
- **Schema display**: `datasource get` shows `RelationSchema{}` as the string `"relation"`
  with no target or type info.
- **Filtering**: `datasource query --where "Tasks:contains:<uuid>"` works via
  `RelationCondition` — this is unaffected by this plan.


## Plan of Work

### Milestone 1: Rich relation display in `page props`

**Scope**: When a user runs `page props <PAGE>`, relation properties will show each
related page's UUID and title instead of just a count.

**What will exist at the end**: `formatPropertyValue` for `RelationValue` renders each
related page on its own indented line with UUID and title. The handler fetches page
titles before printing.

**Acceptance criteria**:
- `page props <PAGE>` shows related page UUIDs and titles for relation properties
- JSON output (`--json`) is unchanged (already includes full relation data)
- Pages that cannot be fetched (deleted, no access) show UUID with "(inaccessible)"

#### Edits

1. **`src/NotionCli/Commands/Page/Print.hs`** — change `formatPropertyValue` and
   `printPropEntry`:

   - Add a new function `printRelationPropEntry` that takes `Methods` and the
     `(Text, PropertyValue)` pair. For `RelationValue`, it fetches each page via
     `retrievePage` and displays the title alongside the UUID.
   - Update `printPageProps` to accept `Methods` so it can pass them to relation
     entries.
   - The format for each relation entry:
     ```
       Tasks  relation
         <uuid1>  Task Alpha
         <uuid2>  Task Beta
     ```

2. **`src/NotionCli/Commands/Page/Handler.hs`** — in the `PageProps` branch, pass
   `methods` to `printPageProps`.

#### Commands to run

```bash
# From project root
cabal build
notion-cli page props <SOME_PAGE_WITH_RELATIONS>
```

Expected: relation properties show UUIDs and page titles on indented lines.

---

### Milestone 2: Rich relation schema display in `datasource get`

**Scope**: When a user runs `datasource get <DS>`, relation properties will show the
target data source ID, relation type, and (for dual) the synced property name.

**What will exist at the end**: `schemaTypeName` for `RelationSchema` returns a
descriptive string like `"relation -> <ds-id> (dual: Related Tasks)"`.

**Acceptance criteria**:
- `datasource get <DS>` shows relation target and type for relation properties
- Non-relation properties are unchanged

#### Edits

1. **`src/NotionCli/Commands/DataSource/Print.hs`** — update `schemaTypeName` for
   `RelationSchema`:

   ```haskell
   RelationSchema{relationDataSourceId = UUID dsId, relationType} ->
       let typeInfo = case relationType of
             SingleProperty -> "one-way"
             DualProperty{syncedPropertyName = name} -> "two-way, synced: " <> name
        in "relation -> " <> dsId <> " (" <> typeInfo <> ")"
   ```

   Import `RelationType(..)` from `Notion.V1.Properties`.

#### Commands to run

```bash
cabal build
notion-cli datasource get <DS_WITH_RELATIONS>
```

Expected: relation properties show target data source and whether they are one-way or
two-way (with synced property name for dual relations).

---

### Milestone 3: Alias and URL resolution in relation values

**Scope**: When setting a relation property, users can provide aliases or Notion share
URLs instead of raw UUIDs, just like they can for page/datasource IDs elsewhere.

**What will exist at the end**: Each token in a comma-separated relation value is
resolved through `resolveIdOrAlias` before being wrapped in `UUID`.

**Acceptance criteria**:
- `page set --prop "Tasks=my-alias,<notion-url>"` resolves to proper UUIDs
- Raw UUIDs continue to work unchanged
- Invalid aliases produce a clear error message

#### Edits

1. **`src/NotionCli/Commands/Page/Handler.hs`** — add a `resolveRelationIds` function:

   ```haskell
   resolveRelationIds :: FilePath -> Text -> PropertySchema -> PropertyValue -> IO PropertyValue
   ```

   This function checks if the `PropertyValue` is a `RelationValue` (or `PeopleValue`);
   if so, it resolves each `RelationRef`'s UUID through `resolveIdOrAlias`. For
   non-relation types, it returns the value unchanged.

   Call `resolveRelationIds` in `parseAssignment` after `parsePropertyValue` succeeds,
   before returning the result.

2. **No changes to `PropertyParse.hs`** — it stays pure. The IO resolution happens in
   the handler.

#### Commands to run

```bash
cabal build
# Assuming "my-task" is an alias for a page
notion-cli page set <PAGE> --prop "Tasks=my-task"
```

Expected: the alias resolves to the page UUID and the relation is set.

---

### Milestone 4: Incremental add/remove for relation properties

**Scope**: Users can append to or remove from existing relation lists using `+=` and
`-=` operators in `--prop` flags.

**What will exist at the end**: `page set --prop "Tasks+=<uuid>"` adds to the existing
relation list; `page set --prop "Tasks-=<uuid>"` removes from it. Both support
aliases/URLs.

**Acceptance criteria**:
- `page set --prop "Tasks+=<uuid>"` appends without removing existing entries
- `page set --prop "Tasks-=<uuid>"` removes only the specified entry
- `+=` deduplicates (adding an already-present ID is a no-op)
- `-=` on a non-present ID is a no-op (no error)
- `=` (plain assign) continues to replace the entire list
- Works for both `RelationValue` and `PeopleValue` property types

#### Edits

1. **`src/NotionCli/Commands/Page/Types.hs`** — add an `AssignOp` type:

   ```haskell
   data AssignOp = OpReplace | OpAppend | OpRemove
       deriving stock (Show)
   ```

   Change `PageSetOpts`:
   ```haskell
   data PageSetOpts = PageSetOpts
       { pageId :: !(Maybe Text)
       , propAssignments :: ![(Text, AssignOp, Text)]
       }
   ```

2. **`src/NotionCli/Commands/Page/Parser.hs`** — update `parsePropAssignment` to
   recognize `+=`, `-=`, and `=`:

   The parser tries `+=` first, then `-=`, then falls back to `=`. The three-way
   split produces `(name, op, value)`.

3. **`src/NotionCli/Commands/Page/Handler.hs`** — update `parseAssignment` and the
   `PageSet` branch:

   - For `OpReplace`: current behavior (parse and set).
   - For `OpAppend`: fetch current page properties, extract existing relation IDs,
     parse new IDs, union them (deduplicated), build a `relationValue`.
   - For `OpRemove`: fetch current page properties, extract existing relation IDs,
     parse IDs to remove, subtract them, build a `relationValue`.
   - Validate that `+=` / `-=` are only used with relation or people properties;
     error for other types.

#### Commands to run

```bash
cabal build
# Add a relation
notion-cli page set <PAGE> --prop "Tasks+=<uuid>"
# Remove a relation
notion-cli page set <PAGE> --prop "Tasks-=<uuid>"
# Replace (existing behavior)
notion-cli page set <PAGE> --prop "Tasks=<uuid1>,<uuid2>"
```

Expected: `+=` appends, `-=` removes, `=` replaces.


## Concrete Steps

All commands are run from the repository root (`/Users/shinzui/Keikaku/bokuno/notion-cli`).

### Build after each milestone

```bash
cabal build
```

Expected: clean compilation with no warnings.

### Format before committing

```bash
nix fmt
```

### Run tests

```bash
cabal test
```

Expected: all existing tests pass. No new test files are required (relation behavior
is best validated with a live Notion workspace).


## Validation and Acceptance

### Milestone 1 validation

```bash
notion-cli page props <PAGE_WITH_RELATIONS>
```

Observe: relation properties show indented lines with UUID and page title for each
related page, instead of "N relations".

### Milestone 2 validation

```bash
notion-cli datasource get <DS_WITH_RELATIONS>
```

Observe: relation properties display target data source ID and relation type
(one-way / two-way with synced property name).

### Milestone 3 validation

```bash
# Set up an alias first
notion-cli alias set my-task <PAGE_UUID>
# Use the alias in a relation
notion-cli page set <PAGE> --prop "Tasks=my-task"
notion-cli page props <PAGE>
```

Observe: the alias resolves correctly and the relation is set.

### Milestone 4 validation

```bash
# Start with one relation
notion-cli page set <PAGE> --prop "Tasks=<uuid1>"
notion-cli page props <PAGE>
# Add another
notion-cli page set <PAGE> --prop "Tasks+=<uuid2>"
notion-cli page props <PAGE>
# Remove the first
notion-cli page set <PAGE> --prop "Tasks-=<uuid1>"
notion-cli page props <PAGE>
```

Observe: after `+=`, both UUIDs are present. After `-=`, only `<uuid2>` remains.


## Idempotence and Recovery

- All milestones produce pure code changes; re-running `cabal build` is safe.
- `page set` with `=` is idempotent (setting the same UUIDs again is a no-op from
  Notion's perspective).
- `+=` with an already-present UUID is a no-op (deduplication).
- `-=` with a non-present UUID is a no-op.
- If a build fails mid-milestone, fix the issue and re-build. No rollback needed.


## Interfaces and Dependencies

### External dependencies

- `notion-client >= 0.6.0.0` — already a dependency; provides all relation types.
- No new library dependencies are required.

### Types and signatures that must exist at the end

In `src/NotionCli/Commands/Page/Types.hs`:

```haskell
data AssignOp = OpReplace | OpAppend | OpRemove
    deriving stock (Show)
```

In `src/NotionCli/Commands/Page/Print.hs`:

```haskell
printPageProps :: Methods -> Map Text PropertyValue -> Maybe (Map Text PropertySchema) -> IO ()
```

(Signature changes to accept `Methods` for fetching related page titles.)

In `src/NotionCli/Commands/Page/Handler.hs`:

```haskell
resolveRelationIds :: FilePath -> Text -> PropertySchema -> PropertyValue -> IO PropertyValue
```

In `src/NotionCli/Commands/Page/Parser.hs`:

```haskell
parsePropAssignment :: ReadM (Text, AssignOp, Text)
```

(Returns a triple with the operator.)

### Imports to add

In `src/NotionCli/Commands/DataSource/Print.hs`:

```haskell
import Notion.V1.Properties (PropertySchema(..), RelationType(..))
```

(Add `RelationType(..)` to existing import.)
