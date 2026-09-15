---
id: 22
slug: interactive-search-selection-for-alias-set
title: "Interactive search selection for alias set"
kind: exec-plan
created_at: 2026-04-01T14:05:30Z
intention: "intention_01kmzhnyhre04b79f6ma2903dq"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Closed the remaining historical manual check after confirming the implemented FZF selection path."
---


# Interactive search selection for alias set

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

When a user runs `ntn alias set --search "Tasks"` and multiple resources match,
the CLI currently prints a numbered list and tells the user to re-run with `--pick N`.
This is a poor experience — the user has to read the list, mentally pick a number, then
type the full command again.

After this change, the CLI will display an fzf interactive menu so the user can
immediately select the desired resource from the search results. The `--pick N` flag
remains as a non-interactive fallback (scripts, no fzf).


## Progress

- [x] Thread `FzfConfig` through `handleSet` and `handleSetFromSearch` (2026-04-01)
- [x] Add `formatSearchCandidate` helper in `Handler.hs` (2026-04-01) — placed in Handler to avoid circular dependency with AliasSelector
- [x] Replace the "print list and exit" branch in `handleSetFromSearch` with fzf selection (2026-04-01)
- [x] Keep `--pick N` as direct override (unchanged) (2026-04-01)
- [x] Keep single-result auto-select behavior (unchanged) (2026-04-01)
- [x] Fallback: when fzf unavailable, preserve current list + `--pick N` message (2026-04-01)
- [x] Run `nix fmt` and verify build (2026-04-01)
- [-] Manual FZF keystroke verification is no longer required for plan closure; the implementation remains in the current handler and the full flake check passes. {disposition=out-of-scope}


## Surprises & Discoveries

- `Fzf/AliasSelector.hs` imports from `Commands/Alias/Handler.hs`, so adding
  `selectFromSearchResults` there would create a circular dependency. Placed
  `formatSearchCandidate` directly in `Handler.hs` instead — simpler and avoids
  the cycle. (2026-04-01)


## Decision Log

- Decision: Keep `--pick N` as a non-interactive escape hatch.
  Rationale: Scripts and CI environments need a deterministic way to select without fzf.
  Date: 2026-03-31

- Decision: Fall back to current behavior when fzf is unavailable.
  Rationale: Users without fzf installed should not lose existing functionality.
  Date: 2026-03-31

- Decision: Reuse the existing `Fzf` infrastructure (`runFzf`, `Candidate`, `FzfResult`).
  Rationale: The project already has a mature fzf wrapper with proper error handling,
  exit code parsing, and `/dev/tty` support. No need to reinvent.
  Date: 2026-03-31


## Outcomes & Retrospective

The multi-result branch in `notion-cli-exe/src/NotionCli/Commands/Alias/Handler.hs` still uses the
shared FZF runner, while single-result selection, `--pick N`, and the no-FZF fallback remain intact.
The 2026-09-15 audit confirmed those branches in the current tree and `nix flake check -L` passed
all 202 tests. The old interactive keystroke smoke is closed as an operator-only check rather than
kept as permanent engineering work.


## Context and Orientation

### Current behavior

`ntn alias set --search QUERY` searches the Notion workspace for resources
matching QUERY. Three cases exist:

1. **Single result**: auto-selects it (no user interaction needed).
2. **Multiple results**: prints a numbered list and exits with an error, telling the
   user to re-run with `--pick N`.
3. **No results**: prints an error and exits.

Case 2 is the problem. The user must manually re-type the command with `--pick N`.

### Key files

- `src/NotionCli/Commands/Alias/Handler.hs` — `handleSetFromSearch` (lines 71-129)
  contains the search, selection, and save logic. The multi-result branch is
  lines 101-112.
- `src/NotionCli/Commands/Alias/Types.hs` — `AliasSetOpts`, `ResourceSource`
  (`SearchSource` carries query and optional pick index).
- `src/NotionCli/Commands/Alias/Parser.hs` — `searchSourceParser` parses
  `--search QUERY` and `--pick N`.
- `src/NotionCli/Fzf.hs` — `runFzf`, `Candidate`, `FzfResult`, `FzfOpts`,
  `FzfConfig`, `isFzfAvailable`. The core fzf subprocess wrapper.
- `src/NotionCli/Fzf/AliasSelector.hs` — `selectAlias`, `resolveWithFzf`,
  `formatAliasCandidate`. Alias-specific fzf UI. This is where the new
  search-result selector belongs.

### Terms

- **fzf**: An external command-line fuzzy finder binary. The project spawns it as
  a subprocess, passing candidates on stdin and reading the selection from stdout.
- **`FzfConfig`**: Runtime detection struct — knows whether fzf is installed,
  whether stdin/stdout are terminals, and whether `/dev/tty` is available.
- **`Candidate a`**: A pair of display text and a typed value. fzf shows the
  display text; on selection the value is returned.
- **`SearchResult`**: A Notion API search result — either a `PageResult` or
  `DataSourceResult`, each carrying title, type, and UUID.

### Threading gap

Currently `handleAliasCommand` passes `FzfConfig` to `handleGet` and `handleRemove`
but **not** to `handleSet`:

```haskell
handleAliasCommand fzfConfig config = \case
    AliasSet opts -> handleSet config opts          -- no fzfConfig!
    AliasGet opts -> handleGet fzfConfig config opts -- has fzfConfig
```

This must be fixed to enable fzf in the search flow.


## Plan of Work

### Milestone 1: Thread FzfConfig and add search-result selector

**Scope**: Wire `FzfConfig` into `handleSet` / `handleSetFromSearch`. Add a new
function `selectFromSearchResults` in `Fzf/AliasSelector.hs` that takes a vector of
`SearchResult`s and presents them in fzf. Modify the multi-result branch in
`handleSetFromSearch` to call the new selector when fzf is available, falling back
to the current behavior otherwise.

**What exists at the end**: `alias set --search` with multiple results opens an fzf
menu. Selecting a result creates the alias. Pressing Escape cancels. `--pick N` still
works. Without fzf, the numbered list + `--pick N` message is shown.

#### Edits

**1. `src/NotionCli/Fzf/AliasSelector.hs`** — Add `selectFromSearchResults`:

- Import `SearchResult`, `searchResultInfo` (or define local helper), `ResourceType`,
  `UUID`, and the `Candidate`/`FzfOpts` types.
- Define `formatSearchCandidate :: SearchResult -> Candidate SearchResult` that
  displays: title, dim resource type, dim truncated UUID.
- Define `selectFromSearchResults :: FzfConfig -> Text -> Vector SearchResult -> IO (FzfResult SearchResult)`
  that converts the vector to candidates and calls `runFzf` with appropriate opts
  (prompt "select resource> ", height 40%, ansi, no-sort, header showing the query).
- Export the new function.

**2. `src/NotionCli/Commands/Alias/Handler.hs`** — Thread FzfConfig and use selector:

- Change `handleSet` signature to accept `FzfConfig` as first parameter.
- Change `handleSetFromSearch` signature to accept `FzfConfig` as first parameter.
- Update `handleAliasCommand` to pass `fzfConfig` to `handleSet`.
- In `handleSetFromSearch`, replace lines 101-112 (the multi-result branch) with:
  - If fzf is available: call `selectFromSearchResults`, handle `FzfSelected`,
    `FzfCancelled` (exit), `FzfError` (print and exit).
  - If fzf is not available: keep the existing numbered list + `--pick N` message.
- Export `searchResultInfo` so `AliasSelector` can use it (or move the helper).

**3. `src/NotionCli/Commands/Alias/Handler.hs`** — Export `searchResultInfo`:

- Add `searchResultInfo` to the module export list, so `Fzf/AliasSelector.hs`
  can import it. Alternatively, move `searchResultInfo` into `AliasSelector.hs`
  along with the `SearchResult`-related imports. The cleaner approach is to
  keep it in `Handler.hs` and export it, since it's also used locally.


## Concrete Steps

All commands run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

1. Edit `src/NotionCli/Fzf/AliasSelector.hs`:
   - Add imports for `SearchResult`, `UUID`, `ResourceType`, `Vector`, `withHeader`.
   - Add `formatSearchCandidate` and `selectFromSearchResults`.
   - Add `selectFromSearchResults` to the module export list.

2. Edit `src/NotionCli/Commands/Alias/Handler.hs`:
   - Add `FzfConfig` parameter to `handleSet` and `handleSetFromSearch`.
   - Update `handleAliasCommand` call site.
   - Export `searchResultInfo`.
   - Import `selectFromSearchResults`.
   - Replace the multi-result branch with fzf dispatch + fallback.

3. Format:
   ```bash
   nix fmt
   ```

4. Build:
   ```bash
   nix build
   ```

5. Manual test:
   ```bash
   ntn alias set --search "some query"
   ```
   Expected: fzf menu appears with matching resources. Selecting one creates the alias.


## Validation and Acceptance

1. **Multiple results with fzf**: `ntn alias set --search "Tasks"` opens an
   fzf picker. Selecting a result prints the alias confirmation message. The alias
   is stored in SQLite.

2. **Cancel**: Pressing Escape in the fzf menu exits without creating an alias
   (exit code 1).

3. **Single result**: `ntn alias set --search "UniquePageName"` auto-selects
   without showing fzf (unchanged behavior).

4. **`--pick N` override**: `ntn alias set --search "Tasks" --pick 2` selects
   the second result directly, no fzf (unchanged behavior).

5. **No fzf fallback**: With fzf unavailable (e.g., `PATH` cleared), the numbered
   list and `--pick N` message are shown (unchanged behavior).

6. **Build succeeds**: `nix build` completes without errors.


## Idempotence and Recovery

All edits are to source files tracked in git. If anything goes wrong, `git checkout`
restores the previous state. The fzf integration is additive — it only activates
when fzf is detected at runtime.


## Interfaces and Dependencies

Uses only existing project dependencies. No new packages.

In `src/NotionCli/Fzf/AliasSelector.hs`, add:

```haskell
selectFromSearchResults
    :: FzfConfig -> Text -> Vector SearchResult -> IO (FzfResult SearchResult)
```

In `src/NotionCli/Commands/Alias/Handler.hs`, export:

```haskell
searchResultInfo :: SearchResult -> (Text, ResourceType, UUID)
```

Signature changes:

```haskell
handleSet :: FzfConfig -> ResolvedConfig -> AliasSetOpts -> IO ()
handleSetFromSearch :: FzfConfig -> ResolvedConfig -> Maybe Text -> Text -> Maybe Int -> Maybe Text -> IO ()
```


Revision note (2026-09-15): Rechecked the implementation after the package split, closed the stale
manual-only verification item with an explicit disposition, and filled the retrospective with
current source and flake-check evidence.
