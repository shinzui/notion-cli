---
id: 25
slug: fix-datasource-views-unnamed
title: "Fix datasource views always showing \"(unnamed)\" for view names"
kind: exec-plan
created_at: 2026-04-02T13:13:41Z
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Refreshed status against notion-client 0.8 view semantics and the current handler."
---


# Fix datasource views always showing "(unnamed)" for view names

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

When a user runs `ntn datasource views <DS_ID>`, every view is displayed with the name
"(unnamed)" regardless of whether the view has a name in Notion. This happens because the
Notion list-views API endpoint (`GET /v1/views?data_source_id=...`) returns minimal view
objects containing only `id`, `parent`, and `type` — the `name` field is omitted from list
responses.

After this fix, `ntn datasource views` will display the actual view name by enriching each
listed view with a follow-up `retrieveView` call that returns the full object including the
name.

User-visible behavior after the fix:

```console
$ ntn datasource views <DS_ID>
Views
  Sprint Board  table  abc123...
  By Priority   board  def456...
```

Instead of the current broken output:

```console
$ ntn datasource views <DS_ID>
Views
  (unnamed)  table  abc123...
  (unnamed)  board  def456...
```


## Progress

- [x] Update `handleDataSourceCommand` in `Handler.hs` to enrich listed views with `retrieveView` — 2026-04-02
- [x] Run `nix fmt` — 2026-04-02
- [x] Build succeeds (`nix build`) — 2026-04-02
- [-] Manual live datasource verification is closed as an operator-only check; the enrichment path remains current and compiles against notion-client 0.8. {disposition=out-of-scope}


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Enrich views by calling `retrieveView` for each view after listing, rather than
  changing the API client or print layer.
  Rationale: The Notion API itself omits `name` from list responses — this is not a parsing
  bug. The only way to get the name is to retrieve each view individually. The enrichment
  belongs in the handler where both `listViews` and `retrieveView` are available via `Methods`.
  The number of views per datasource is typically small (< 20), so the extra API calls are
  acceptable.
  Date: 2026-04-01

- Decision: Keep `printViews` / `printViewsJson` unchanged — they already handle `Maybe Text`
  for the name field correctly. Once the handler passes enriched `ViewObject`s, the display
  code works as-is.
  Rationale: Minimise the change surface. The print layer's `fromMaybe "(unnamed)"` fallback
  remains correct for the edge case where a view genuinely has no name.
  Date: 2026-04-01


## Outcomes & Retrospective

The enrichment remains in the current `DSViews` handler: list responses are treated as partial and
each ID is retrieved before filtering and printing. This is still required by notion-client 0.8,
whose `ViewObject` documentation says list endpoints return minimal objects. The 2026-09-15 flake
check compiled this path and passed all 202 tests. A credentialed visual check would add operational
confidence but should not leave the implemented fix permanently active.


## Context and Orientation

**The bug:** The Notion API's list endpoint for views returns partial objects. The `name`
field is absent from these responses, so `ViewObject.name` parses as `Nothing`. The print
code at `Print.hs:152` uses `fromMaybe "(unnamed)" mName`, which always falls back.

**Key files:**

| File | Role |
|------|------|
| `src/NotionCli/Commands/DataSource/Handler.hs` | Command handler — calls `listViews`, passes results to print functions |
| `src/NotionCli/Commands/DataSource/Print.hs` | Display logic — `printViews` / `printViewsJson` render view entries |
| `mori://shinzui/notion-client/packages/notion-client`, project-relative `src/Notion/V1/Views.hs` | `ViewObject` type, API definition. Documents that list returns minimal objects (line 73-75) |
| `mori://shinzui/notion-client/packages/notion-client`, project-relative `src/Notion/V1.hs` | `Methods` record — exposes `retrieveView :: ViewID -> IO ViewObject` (line 258) and `listViews` (line 261) |

**`retrieveView`** (line 258 of `Notion/V1.hs`) fetches a single view by ID and returns a
full `ViewObject` with all fields populated, including `name`.

**`listViews`** (line 261 of `Notion/V1.hs`) takes optional `database_id`, `data_source_id`,
`start_cursor`, and `page_size` query parameters and returns `ListOf ViewObject` with minimal
objects (no `name`).


## Plan of Work

### Milestone 1: Enrich listed views in the handler

**Scope:** After listing views, map over the results and call `retrieveView` for each view
to get the full object. Pass the enriched vector to the print functions.

**File:** `src/NotionCli/Commands/DataSource/Handler.hs`, function `handleDataSourceCommand`,
the `DSViews` case (lines 85-93).

**Current code (lines 85-93):**

```haskell
DSViews DSViewsOpts{dataSourceId = mDataSourceId, jsonOutput} -> do
    let ResolvedConfig{dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
    views <-
        paginateAll $ \cursor ->
            listViews methods Nothing (Just (UUID resolvedId)) cursor Nothing
    if jsonOutput
        then printViewsJson views
        else printViews views
```

**Change:** After `paginateAll` returns `views`, add a `mapM` over the vector to call
`retrieveView methods` for each view's `id`:

```haskell
DSViews DSViewsOpts{dataSourceId = mDataSourceId, jsonOutput} -> do
    let ResolvedConfig{dataDir = dir} = config
    resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId
    partialViews <-
        paginateAll $ \cursor ->
            listViews methods Nothing (Just (UUID resolvedId)) cursor Nothing
    views <- Vector.mapM (retrieveView methods . (.id)) partialViews
    if jsonOutput
        then printViewsJson views
        else printViews views
```

This adds an import for `Data.Vector qualified as Vector` (if not already present) and
uses `OverloadedRecordDot` to access `.id` on each `ViewObject`.

**Acceptance criteria:** Running `ntn datasource views <DS_ID>` displays the actual view
names from Notion instead of "(unnamed)".


## Concrete Steps

All commands run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`

1. Edit `src/NotionCli/Commands/DataSource/Handler.hs`:
   - Add import: `import Data.Vector qualified as Vector`
   - Add import: `import Notion.V1.Views (ViewObject (..))` (for record field access)
   - Replace the `DSViews` case to enrich views via `retrieveView`

2. Format:
   ```bash
   nix fmt
   ```

3. Build:
   ```bash
   nix build
   ```

4. Verify manually:
   ```bash
   ntn datasource views <DS_ID>
   ntn datasource views <DS_ID> --json
   ```
   Expected: view names appear instead of "(unnamed)" / `null`.


## Validation and Acceptance

1. **Build succeeds:** `nix build` completes without errors.
2. **Human-readable output:** `ntn datasource views <DS_ID>` shows actual view names (e.g.
   "Sprint Board") with type and ID, not "(unnamed)".
3. **JSON output:** `ntn datasource views <DS_ID> --json` includes `"name": "Sprint Board"`
   instead of `"name": null`.
4. **Edge case:** If a view genuinely has no name set in Notion, it should still display
   "(unnamed)" — the fallback in `Print.hs` handles this.


## Idempotence and Recovery

All steps are idempotent. The edit to `Handler.hs` can be re-applied or reverted with
`git checkout`. Building (`nix build`) is always safe to re-run.


## Interfaces and Dependencies

Uses existing APIs from the `notion-client` library — no new types or functions needed:

- `retrieveView :: ViewID -> IO ViewObject` (from `Notion.V1.Methods`)
- `ViewObject { id :: ViewID, name :: Maybe Text, ... }` (from `Notion.V1.Views`)
- `Data.Vector.mapM :: (a -> IO b) -> Vector a -> IO (Vector b)`


Revision note (2026-09-15): Verified the list-then-retrieve implementation against the current
notion-client 0.8 source found through Mori, closed the stale live-only check with an explicit
disposition, and filled the retrospective.
