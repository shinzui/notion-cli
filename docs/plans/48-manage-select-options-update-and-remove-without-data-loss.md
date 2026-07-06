---
id: 48
slug: manage-select-options-update-and-remove-without-data-loss
title: "Manage select options: update and remove without data loss"
kind: exec-plan
created_at: 2026-07-06T15:47:00Z
---

# Manage select options: update and remove without data loss

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

`docs/plans/47-fill-schema-mutation-gaps-create-database-manage-select-options-and-friendlier-query-ux.md`
(EP-47) added `ntn datasource add-option`, which *appends* options to an existing
`select`/`multi_select`/`status` property without destroying the property (and therefore
without wiping existing cell values). But there is still no way to **rename**, **recolor**,
or **remove** an individual option from the CLI. Today the only recourse is a destructive
`remove-prop` + `add-prop` recreate — which drops every existing cell value — or falling
back to an external tool (the claude.ai Notion MCP), exactly the workaround EP-47 set out
to eliminate.

This plan closes the remaining two option-management gaps with two additive commands:

1. **Rename and/or recolor an existing option in place** —
   `ntn datasource update-option DS --prop Chapter --option "Austin TX" --to "Austin, Texas"`
   or `... --option "Austin TX" --color blue`. The option keeps its Notion **id**, so every
   page currently tagged with it retains its value (the cell simply displays the new
   name/color). This is the whole point: renaming through the id is non-destructive, whereas
   remove-then-add is not.
2. **Remove an option from a property** —
   `ntn datasource remove-option DS --prop Chapter --option "Austin TX" --force`. Removing an
   option is inherently data-affecting (Notion clears the value on any page that used it), so
   this command requires an explicit `--force` (or an interactive confirmation) and prints a
   warning first.

After this change a user can fully curate a select/multi_select/status property's option set
— add, rename, recolor, remove — entirely from `ntn`, with the non-destructive operations
preserving data and the destructive one gated behind an explicit opt-in.


## Progress

Use a checklist to summarize granular steps. Every stopping point must be documented here,
even if it requires splitting a partially completed task into two ("done" vs. "remaining").
This section must always reflect the actual current state of the work.

- [ ] **M0 — Confirm id-preserving rename semantics (spike).** DEFERRED TO USER (needs a live workspace + auth token). Verify against the live Notion API that PATCHing a `select` property with an option whose `id` is retained but whose `name`/`color` changed renames the option **in place** (existing tagged pages keep the value), and that omitting an option from the PATCHed list **removes** it (and what happens to pages that used it). Record findings in Surprises & Discoveries. No code yet. — The design premise is already grounded in the `SelectOption { id :: Maybe Text }` type and EP-47's precedent; the spike is confirmatory.
- [x] **M1 — `datasource update-option`.** (2026-07-06) Added `DSUpdateOption !DSUpdateOptionOpts` to `DataSourceCommand`; `command "update-option"` + `dsUpdateOptionParser`; handler looks up the option by current name, mutates `name`/`color` while preserving its `id`, and PATCHes the whole option vector back. Requires at least one of `--to`/`--color`. Errors covered: property missing, property not option-bearing, option not found, unknown color, no-op (neither `--to` nor `--color`). Verified offline: bad-color and no-op guards print an error and exit 1 before any network call.
- [x] **M2 — `datasource remove-option`.** (2026-07-06) Added `DSRemoveOption !DSRemoveOptionOpts`; `command "remove-option"` with repeatable `--option` (`some`, at least one) and a `--force` switch; handler verifies every requested name exists (unknown name errors before the force check), then without `--force` prints a data-loss warning and exits non-zero, otherwise drops the named option(s) and PATCHes back.
- [x] **M3 — Pure helpers + unit tests.** (2026-07-06) Added `updateOptionByName`, `removeOptionByName`, and `parseSelectColorE` to `SchemaParse.hs`. Added 7 unit tests (rename preserves `id`+color+position; recolor changes only color; update not-found lists available; remove drops named; remove reports missing name; `parseSelectColorE` known→Right, unknown→Left). `All 169 tests passed`.
- [x] **M4 — Docs/help + agent catalog.** (2026-07-06) Updated `notion-cli-exe/help/databases.md` (summary list + detailed `update-option`/`remove-option` sections) and `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` (both commands added).
- [ ] Manual end-to-end smoke against a real workspace (see Concrete Steps) — DEFERRED TO USER (needs a live workspace + auth token): rename an option that a page is using and confirm the page keeps the value; remove an option with `--force` and confirm the cell clears.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence.

- **`cabal build all` cannot resolve in this repo; build via nix.** The shared `cabal.project`
  lists `../baikai/*` (which requires `generic-lens ^>=2.3`) alongside `notion-cli-exe` (which
  pins `generic-lens >=2.2 && <2.3`), so the raw cabal solver fails:
  `rejecting: notion-cli-exe-0.1.0.0 (conflict: generic-lens==2.3.0.0, notion-cli-exe => generic-lens>=2.2 && <2.3)`.
  The nix build (`nix/haskell-overlay.nix`) sidesteps this by `doJailbreak`-ing each package
  against a single pinned `generic-lens`. Build with `nix build .#notion-cli-exe -L`, not `cabal`.
- **The nix package is `dontCheck`, so `nix build .#notion-cli-exe` does NOT run the test
  suite.** `notion-cli-exe` is wrapped in `dontCheck` in `nix/haskell-overlay.nix:40`, so the
  package build compiles the library + `ntn` executable but never compiles or runs the
  Tasty test-suite. To exercise the tests, temporarily drop `dontCheck` for `notion-cli-exe`
  in the overlay, run `nix build .#notion-cli-exe -L` (or read `nix log .#notion-cli-exe`),
  then revert. With it enabled: `All 169 tests passed (0.01s)`.


## Decision Log

Record every decision made while working on the plan.

- Decision: Ship two additive commands — `update-option` (rename/recolor) and `remove-option` — rather than overloading `add-option` or reviving a destructive `remove-prop`+`add-prop` recreate.
  Rationale: Mirrors the existing `add-option`/`add-prop`/`remove-prop`/`rename-prop` command shape; keeps each verb single-purpose. Recreating a property drops every cell value, which is exactly what EP-47 and this plan set out to avoid.
  Date: 2026-07-06

- Decision: `update-option` matches the target option by its **current name** (`--option OLD`) and preserves the option's existing `id` when writing the new `name`/`color`.
  Rationale: Preserving the `id` is what makes the rename non-destructive — Notion updates the option in place and every tagged page keeps its value. Matching by name (not id) is the ergonomic input; the handler reads the id from the fetched schema. The `SelectOption` type already carries `id :: Maybe Text` (see Interfaces), so the fetched option arrives with `id = Just ...` and we simply keep it.
  Date: 2026-07-06

- Decision: `remove-option` is gated behind `--force` (no interactive prompt by default); without it the command prints a data-loss warning and exits non-zero.
  Rationale: Removing an option clears the value on every page that used it — genuinely destructive and not reversible via the API. An explicit `--force` matches how other tools guard destructive schema edits and keeps the command scriptable (no TTY prompt). Consistent with treating `remove-prop` as the already-destructive sibling.
  Date: 2026-07-06

- Decision: Require at least one of `--to` (new name) or `--color` on `update-option`; a call with neither is an error, not a silent no-op.
  Rationale: A no-op PATCH would be confusing and wasteful; an explicit error tells the user they forgot to say what to change.
  Date: 2026-07-06

- Decision: Do not special-case `status` for `remove-option`; attempt the removal and surface Notion's error verbatim if it rejects (status options belong to required groups and may be non-removable).
  Rationale: Avoid encoding brittle assumptions about status-group rules in the CLI; let the API be the source of truth. M0 will document the observed behavior. (Revisit if the raw error is too opaque.)
  Date: 2026-07-06

- Decision: Implement in order M3 (pure helpers) → M1/M2 (handlers) → M4 (docs); defer the M0 live-API spike and the manual end-to-end smoke to the user.
  Rationale: The M1/M2 handlers consume the M3 helpers (`updateOptionByName`/`removeOptionByName`/`parseSelectColorE`), so building the tested pure core first avoids writing inline logic and refactoring it out. M0 and the manual smoke require a real Notion workspace and an auth token, which the implementing agent does not have; the design premise (id-preserving rename) is already grounded in the `SelectOption { id :: Maybe Text }` type and EP-47's precedent, and the code is fully verifiable via `cabal build`/`cabal test`. The live probes remain valuable and are left for the user to run.
  Date: 2026-07-06

- Decision: Validated the plan against the working tree and corrected the `ntn help databases` source path from `help/databases.md` to `notion-cli-exe/help/databases.md`.
  Rationale: The file lives under the `notion-cli-exe` package, not a top-level `help/` directory. Every other reference in the plan (the `DataSourceCommand` ADT and Opts records in `Types.hs`; the `subparser` block and `dsAddOptionParser` at `Parser.hs` 190–195; the `DSAddOption`/`DSRemoveProp`/`DSRenameProp` handler cases at `Handler.hs` 182–219/220–239/240–260; the `SchemaParse.hs` helpers `parseSelectOption`/`parseSelectColor`/`schemaOptions`/`setSchemaOptions`; `printSchemaUpdateResult :: Text -> Text -> DataSourceObject -> IO ()` in `Print.hs`; and the notion-client `SelectOption { id :: Maybe Text, … }`, `updateDataSource` at `V1.hs:176`, `UpdateDataSource.properties :: Maybe (Map Text (Maybe PropertySchema))` at `DataSources.hs:111`) was confirmed accurate. Both target docs still carry the `add-option` entry the plan extends.
  Date: 2026-07-06


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original purpose.

Code milestones M1–M4 are complete. A user can now fully curate a select/multi_select/status
option set from `ntn`: `add-option` (from EP-47), the new `update-option` (rename/recolor in
place, non-destructive), and the new `remove-option` (destructive, `--force`-gated). The
non-destructive design rests on preserving the option's Notion `id` across a rename — grounded
in the `SelectOption { id :: Maybe Text }` type and now exercised by a unit test asserting the
`id` survives.

Evidence:

```text
$ ntn datasource update-option DUMMY --prop X --option Y --color notacolor
Error: Unknown color: notacolor. Valid: default, gray, brown, orange, yellow, green, blue, purple, pink, red   (exit 1)
$ ntn datasource update-option DUMMY --prop X --option Y
Error: nothing to update: pass --to and/or --color                                                              (exit 1)
$ nix log .#notion-cli-exe   # with dontCheck removed
All 169 tests passed (0.01s)
```

Gaps / remaining: the M0 live-API spike and the manual end-to-end smoke (rename an in-use
option → page keeps its value; `remove-option --force` → cell clears) are deferred to the user
because they require a real Notion workspace and an auth token. The offline guards (bad color,
no-op, help wiring) and the pure-helper unit tests are the strongest signals available without
credentials; the id-preserving PATCH itself is best confirmed by the deferred smoke.


## Context and Orientation

The repository root is the `ntn` Notion CLI, split (per
`docs/plans/32-split-into-core-and-cli-packages.md`) into `notion-cli-core` (library) and
`notion-cli-exe` (library + executable). Command groups live under
`notion-cli-exe/src/NotionCli/Commands/<Group>/` with sibling `Types.hs`, `Parser.hs`, and
`Handler.hs`. The `datasource` group is the one this plan touches.

Terms:

- **Data source** — the schema (properties) + rows of a Notion database (2025-09-03 API model).
- **Property / schema** — a column definition; here specifically a `select`, `multi_select`, or `status` property, which carry a list of **options**.
- **Option** — one allowed value of such a property, modeled as `SelectOption { id, name, color }`.
- **Non-destructive** — an edit that preserves existing cell values. Renaming/recoloring an option **by its id** is non-destructive; removing an option is not (pages using it lose the value).

Current state of the relevant code (verified against the working tree at plan-creation time):

- **Command ADT**: `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs` — `DataSourceCommand` (lines 23–32) has `DSGet`, `DSQuery`, `DSViews`, `DSSearch`, `DSAddProp`, `DSAddOption`, `DSRemoveProp`, `DSRenameProp`. There is **no** `DSUpdateOption` or `DSRemoveOption`. Opts records follow at lines 34–95; `DSAddOptionOpts` (76–82) is the closest template.
- **Parser**: `notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs` — the `subparser` block (lines 16–27) wires each `command "…"`; `add-option` is line 24. Per-command parsers follow; `dsAddOptionParser` is lines 190–195 and is the template (positional `DATA_SOURCE_ID_OR_ALIAS`, `--prop NAME`, repeatable `--option VALUE[:color]`).
- **Handler**: `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` — the `DSAddOption` case (lines 182–219) is the exact template for the new handlers: it calls `resolveDataSourceObject`, `Map.lookup propName schemaMap`, `schemaOptions existingSchema`, manipulates the `Vector SelectOption`, rebuilds with `setSchemaOptions`, then PATCHes via `updateDataSource … UpdateDataSource { properties = Just (Map.singleton propName (Just updatedSchema)), … }` and reports with `printSchemaUpdateResult`. `DSRemoveProp` (220–239) shows the property-level delete pattern (`Just (Map.singleton propName Nothing)`), and `DSRenameProp` (240–260) shows an in-place schema edit via `renameSchema`.
- **Pure schema helpers**: `notion-cli-exe/src/NotionCli/Commands/DataSource/SchemaParse.hs` —
  - `parseSelectOption :: Text -> Either Text SelectOption` (lines 124–135): parses `NAME` or `NAME:color`, rejecting commas; produces `SelectOption { id = Nothing, name, color }`.
  - `parseSelectColor :: Text -> Maybe SelectColor` (lines 138–151): token → color, `Nothing` on unknown. There is **no** erroring wrapper yet (needed for an explicit `--color`).
  - `schemaOptions :: PropertySchema -> Maybe (Vector SelectOption)` (lines 161–166) and `setSchemaOptions :: Vector SelectOption -> PropertySchema -> PropertySchema` (lines 169–174): read/replace the option vector across `SelectSchema`/`MultiSelectSchema`/`StatusSchema`. These are exactly the read/write primitives the new handlers reuse.
- **notion-client types** (library at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`, referenced via `optional-packages` in `cabal.project`): `SelectOption { id :: Maybe Text, name :: Text, color :: Maybe SelectColor }` (`src/Notion/V1/Properties.hs` ≈74–78). Because `id` is `Maybe`, a fetched option carries its real id and we keep it on rename; the `ToJSON` sends it back so Notion updates in place. `updateDataSource :: DataSourceID -> UpdateDataSource -> IO DataSourceObject` (`src/Notion/V1.hs` ≈176) already exists — **no notion-client change is required** (confirmed the same way EP-47's M0 confirmed `add-option`).


## Plan of Work

All new work is in `notion-cli-exe`; no `notion-cli-core` or `notion-client` change is
expected (M0 confirms this). Each milestone compiles and is independently verifiable.

### Milestone 0 — Confirm id-preserving rename semantics (spike)

Before writing commands, confirm the two behaviors the design rests on, against a scratch
data source in a real workspace:

- PATCH a `select` property re-sending an existing option with the **same `id`** but a
  changed `name` → the option is renamed **in place** and a page previously tagged with it
  still shows the (now-renamed) value. This proves `update-option` is non-destructive.
- PATCH the same property with an option **omitted** from the list → the option is removed;
  observe what happens to a page that used it (expected: the cell is cleared). This
  characterizes `remove-option`'s blast radius and the warning text.
- Repeat the removal probe on a `status` property to see whether Notion rejects it (status
  groups). Record the exact error if so.

Acceptance: a note in Surprises & Discoveries stating the observed semantics and the exact
error (if any) for status removal. No code lands in M0.

### Milestone 1 — `datasource update-option`

Rename and/or recolor an existing option in place.

- **Types** (`Commands/DataSource/Types.hs`): add `DSUpdateOption !DSUpdateOptionOpts` to
  `DataSourceCommand` and the record:

  ```haskell
  data DSUpdateOptionOpts = DSUpdateOptionOpts
      { dataSourceId :: !(Maybe Text)
      , propName :: !Text
      , optionName :: !Text        -- ^ current option name to match
      , newName :: !(Maybe Text)   -- ^ --to
      , newColor :: !(Maybe Text)  -- ^ --color (raw token, validated in handler)
      }
      deriving stock (Show, Generic)
  ```

- **Parser** (`Commands/DataSource/Parser.hs`): add
  `command "update-option" (info (DSUpdateOption <$> dsUpdateOptionParser <**> helper) (progDesc "Rename or recolor an option on a select/multi_select/status property (in place, non-destructive)"))`
  to the `subparser` block, and `dsUpdateOptionParser` modeled on `dsAddOptionParser`:
  positional `DATA_SOURCE_ID_OR_ALIAS`, `--prop NAME`, `--option OLD` (single, required),
  `--to NEW` (optional), `--color COLOR` (optional).

- **Handler** (`Commands/DataSource/Handler.hs`): add a `DSUpdateOption` case modeled on
  `DSAddOption` (182–219). Steps: resolve the data source; `Map.lookup propName`; guard with
  `schemaOptions`; find the option whose `name == optionName` (error "option not found,
  available: …" if none); build the mutated option — keep its `id`, set `name` to `newName`
  when given, set `color` to the parsed `--color` when given; require that at least one of
  `newName`/`newColor` is present (else error "nothing to update: pass --to and/or
  --color"); write it back with `setSchemaOptions` and PATCH via `updateDataSource`; report
  with `printSchemaUpdateResult "updated" propName updatedDs`.

At the end: `ntn datasource update-option DS --prop Chapter --option "Austin TX" --to "Austin, Texas"`
renames the option and a page tagged "Austin TX" now reads "Austin, Texas".

### Milestone 2 — `datasource remove-option`

Remove one or more options from a property, gated behind `--force`.

- **Types**: add `DSRemoveOption !DSRemoveOptionOpts`:

  ```haskell
  data DSRemoveOptionOpts = DSRemoveOptionOpts
      { dataSourceId :: !(Maybe Text)
      , propName :: !Text
      , optionNames :: ![Text]  -- ^ repeatable --option
      , force :: !Bool          -- ^ --force
      }
      deriving stock (Show, Generic)
  ```

- **Parser**: `command "remove-option" …` + `dsRemoveOptionParser`: positional DS arg,
  `--prop NAME`, `some` `--option NAME` (repeatable, at least one), and
  `switch (long "force" <> help "Confirm removal; pages using the option lose the value")`.

- **Handler**: add a `DSRemoveOption` case. Resolve DS; lookup prop; `schemaOptions` guard;
  verify every requested name exists (error listing unknown names + available options); if
  `not force`, print a warning to stderr — e.g.
  `Removing option(s) X, Y from <prop> will clear the value on any page currently using them. Re-run with --force to proceed.` — and `exitFailure`; otherwise drop the named options
  from the vector, `setSchemaOptions`, PATCH, and `printSchemaUpdateResult "updated" propName`.

At the end: `ntn datasource remove-option DS --prop Chapter --option "Austin TX" --force`
removes the option; without `--force` it refuses and explains.

### Milestone 3 — Pure helpers + unit tests

Factor the vector manipulation into testable pure helpers in `SchemaParse.hs`:

- `updateOptionByName :: Text -> (SelectOption -> SelectOption) -> Vector SelectOption -> Either Text (Vector SelectOption)` — apply the function to the option whose `name` matches; `Left` if none. Handlers pass a function that keeps `id` and sets `name`/`color`.
- `removeOptionByName :: [Text] -> Vector SelectOption -> Either Text (Vector SelectOption)` — drop all options whose `name` is in the list; `Left` naming any requested name that is absent.
- `parseSelectColorE :: Text -> Either Text SelectColor` — erroring wrapper over `parseSelectColor` for the explicit `--color`/`:color` flag (`Left "Unknown color: <tok>. Valid: default, gray, …"`).

Add tests next to the existing `SchemaParse`/parser tests covering: rename preserves `id`;
recolor changes only color; not-found yields `Left`; `removeOptionByName` reports the missing
name; `parseSelectColorE` rejects an unknown token.

### Milestone 4 — Docs/help + agent catalog

- `notion-cli-exe/help/databases.md` (embedded `ntn help databases`): document `datasource
  update-option` and `remove-option` alongside the existing `add-option` entry, including the
  `--force` requirement and the non-destructive-rename note.
- `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` (embedded `ntn agent
  assist` prompt): add both commands so the bundled agent knows they exist.


## Concrete Steps

Run all commands from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Build and test loop:

```bash
cabal build all
cabal test all
```

Manual end-to-end smoke once M1–M2 land (replace IDs/aliases with real values):

```bash
# Setup: a select with one option, and a page tagged with it
ntn datasource add-prop <DS> --name Chapter --type select --options "Austin TX"
ntn page set <PAGE> --prop "Chapter=Austin TX"
ntn datasource get <DS>            # expect: Chapter  select (1 option: Austin TX)

# M1: rename the option in place — the page keeps its value
ntn datasource update-option <DS> --prop Chapter --option "Austin TX" --to "Austin, Texas"
ntn page props <PAGE>              # expect: Chapter = Austin, Texas   (value preserved)

# M1: recolor only
ntn datasource update-option <DS> --prop Chapter --option "Austin, Texas" --color blue

# M1: no-op guard
ntn datasource update-option <DS> --prop Chapter --option "Austin, Texas"
# expect: Error: nothing to update: pass --to and/or --color

# M2: refuse to remove without --force
ntn datasource remove-option <DS> --prop Chapter --option "Austin, Texas"
# expect: warning about clearing values on tagged pages; exits non-zero

# M2: remove with --force — the page's cell clears
ntn datasource remove-option <DS> --prop Chapter --option "Austin, Texas" --force
ntn page props <PAGE>              # expect: Chapter = (empty)
```

(Expand with real transcripts as each milestone lands.)


## Validation and Acceptance

- **M1**: After `update-option … --to`, `ntn datasource get <DS>` shows the option under its
  new name and the **same option count** (not an extra option — proves in-place rename, not
  add), and `ntn page props <PAGE>` for a previously-tagged page shows the new name (value
  preserved). `--color` changes the color in `datasource get --json`. A call with neither
  `--to` nor `--color` errors. An unknown `--color` token errors with the valid-color list.
  A non-existent `--option` errors listing available options.
- **M2**: `remove-option` without `--force` prints the warning and exits non-zero, leaving the
  schema unchanged (`datasource get` still lists the option). With `--force`, the option is
  gone and a page that used it now reads empty. Requesting an unknown option name errors and
  changes nothing.
- **Automated**: `cabal test all` is green, including the new `updateOptionByName` /
  `removeOptionByName` / `parseSelectColorE` unit tests (id-preservation, not-found, color
  error).
- **Effectiveness beyond compilation**: the M1 smoke proving a tagged page keeps its value
  across a rename is the key acceptance signal that the operation is non-destructive.


## Idempotence and Recovery

- `update-option` is **idempotent in effect**: renaming an option to a name it already has,
  or setting the color it already has, converges to the same schema. Re-running the exact
  command after it succeeded matches by the *old* name and will then report "option not
  found" (because it was already renamed) — acceptable; the desired state is already present.
- `remove-option` is **not reversible**: once an option is removed, pages that used it have
  lost the value and re-adding the option does not restore prior cell assignments. This is
  why it is gated behind `--force`. Recovery from a mistaken removal is manual (re-add the
  option with `add-option` and re-tag affected pages).
- Both commands read the current schema immediately before writing and PATCH only the single
  target property, so a failed PATCH leaves other properties untouched; safe to retry.


## Interfaces and Dependencies

- **notion-client** (`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`): no
  change. Reuses `updateDataSource :: DataSourceID -> DataSources.UpdateDataSource -> IO DataSourceObject`
  (`src/Notion/V1.hs` ≈176), `UpdateDataSource { …, properties :: Maybe (Map Text (Maybe PropertySchema)), … }`
  (`src/Notion/V1/DataSources.hs` ≈111), and `SelectOption { id :: Maybe Text, name :: Text, color :: Maybe SelectColor }`
  (`src/Notion/V1/Properties.hs` ≈74). The `id :: Maybe Text` field is load-bearing for the
  non-destructive rename.
- **`Commands/DataSource/Types.hs`**: new `DSUpdateOption`/`DSRemoveOption` constructors +
  `DSUpdateOptionOpts`/`DSRemoveOptionOpts` records (signatures above).
- **`Commands/DataSource/Parser.hs`**: new `command "update-option"`/`command "remove-option"`
  entries in the `subparser` block, plus `dsUpdateOptionParser`/`dsRemoveOptionParser`
  modeled on `dsAddOptionParser` (lines 190–195).
- **`Commands/DataSource/Handler.hs`**: new `DSUpdateOption`/`DSRemoveOption` cases modeled on
  `DSAddOption` (182–219); reuse `resolveDataSourceObject`, `schemaOptions`,
  `setSchemaOptions`, `updateDataSource`, `printSchemaUpdateResult`.
- **`Commands/DataSource/SchemaParse.hs`**: new pure helpers `updateOptionByName`,
  `removeOptionByName`, `parseSelectColorE` (signatures in M3); reuse `parseSelectColor`,
  `schemaOptions`, `setSchemaOptions`.
- **Docs/help**: `notion-cli-exe/help/databases.md` and `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md`
  gain the two new commands. Shell completions (plan 3) regenerate from the parser.


## Revision Notes

- 2026-07-06 — Validated the plan against the working tree. Corrected the `ntn help databases`
  source-file path from `help/databases.md` to its real location
  `notion-cli-exe/help/databases.md` in Milestone 4 and in Interfaces and Dependencies, and
  tightened the `UpdateDataSource.properties` reference from `DataSources.hs ≈108` to `≈111`.
  All other code references (ADT/Opts in `Types.hs`, the `subparser` block and
  `dsAddOptionParser` at `Parser.hs` 190–195, the `DSAddOption`/`DSRemoveProp`/`DSRenameProp`
  handler templates at `Handler.hs` 182–219/220–239/240–260, the `SchemaParse.hs` read/write
  helpers, `printSchemaUpdateResult` in `Print.hs`, and the notion-client `SelectOption`,
  `updateDataSource`, and `UpdateDataSource` types) were confirmed accurate against the
  current source, and both target docs still contain the `add-option` entry the plan extends.
  Reason: PLANS.md requires full, correct repository-relative paths so a novice can locate
  every file; the stale `help/…` path would have sent them to a non-existent directory.

- 2026-07-06 — Implemented code milestones M1–M4. Added the `updateOptionByName`,
  `removeOptionByName`, and `parseSelectColorE` pure helpers to `SchemaParse.hs` (M3, built
  first so the handlers consume them); the `DSUpdateOption`/`DSRemoveOption` constructors and
  `DSUpdateOptionOpts`/`DSRemoveOptionOpts` records to `Types.hs`; the `update-option` and
  `remove-option` subcommands + `dsUpdateOptionParser`/`dsRemoveOptionParser` to `Parser.hs`;
  the two handler cases to `Handler.hs`; 7 unit tests to `SchemaParseTest.hs`; and the two
  new commands to `notion-cli-exe/help/databases.md` and the agent `assist.md`. Verified via
  `nix build .#notion-cli-exe` (library + `ntn` compile warning-free) and, with `dontCheck`
  temporarily removed from the overlay, `All 169 tests passed`; offline guards and help wiring
  confirmed by running the built `ntn`. Updated Progress, Surprises & Discoveries (the
  `cabal build all` conflict and the `dontCheck` test-suite finding), Decision Log (the
  M3→M1/M2→M4 ordering and the M0/manual-smoke deferral), and Outcomes & Retrospective.
  Reason: deliver the two commands the plan specifies; the live M0 spike and manual smoke
  remain deferred because they need a real workspace and auth token.
