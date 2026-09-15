---
id: 28
slug: kit-install-fzf-selector
title: "Add FZF interactive selector to kit install"
kind: exec-plan
created_at: 2026-04-07T01:38:15Z
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Verified named and FZF-driven installation in an isolated project."
---


# Add FZF interactive selector to `kit install`

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

When a user runs `ntn kit install` without specifying a name, the command currently
fails because `NAME` is a required positional argument in the parser. After this
change, omitting the name will launch an FZF interactive menu showing all available
skills and subagents from the kit manifest, letting the user browse and select one.
If FZF is not available, the command prints a helpful error message directing the
user to install FZF or supply a name explicitly.


## Progress

- [x] Make the `itemName` field in `KitInstallOpts` optional (`Maybe Text`). (2026-04-06)
- [x] Update `installParser` to use `optional (strArgument ...)` instead of a required argument. (2026-04-06)
- [x] Update `handleKitCommand` dispatch to pass the new type through. (2026-04-06)
- [x] Add FZF imports (`NotionCli.Fzf`, `NotionCli.Pretty`) to `Kit.hs`. (2026-04-06)
- [x] Add `formatKitCandidate` function to build `Candidate KitItem` values with styled display. (2026-04-06)
- [x] Implement `selectKitItem` function: detect FZF, build candidates from manifest, run FZF picker. (2026-04-06)
- [x] Rewrite `installItem` to branch: if name provided, look up directly; if omitted, launch FZF selector. (2026-04-06)
- [x] Handle fallback: when FZF is unavailable and no name given, print error with install hint. (2026-04-06)
- [x] Build and verify compilation with `cabal build`. (2026-04-06)
- [x] Manual test: `ntn kit install --project` selects through FZF. (2026-09-15: an isolated TTY run filtered to `resolve-comments`, selected it, and installed it.)
- [x] Manual test: named installation still works. (2026-09-15: `ntn kit install resolve-comments --project` installed into an isolated temporary project; the old `exec-plan` example is no longer present in the current kit manifest.)
- [x] Run `nix fmt` before committing. (2026-04-06)


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Make `itemName` an `optional` argument rather than adding a separate subcommand or flag.
  Rationale: This matches the existing pattern used by `kit update` (`KitUpdateOpts` already uses `Maybe Text` for its name field) and is the simplest user experience — just omit the name to get the menu.
  Date: 2026-04-06

- Decision: Reuse the existing `NotionCli.Fzf` module and follow the `AliasSelector` pattern.
  Rationale: The codebase already has a well-tested FZF integration with `Candidate`, `FzfResult`, `runFzf`, and terminal detection. Following the same pattern keeps the code consistent.
  Date: 2026-04-06

- Decision: Keep the FZF selector inline in `Kit.hs` rather than creating a separate `Fzf/KitSelector.hs` module.
  Rationale: The kit selector is small (one formatting function + one selection function). A separate module is warranted only if it grows or is reused elsewhere.
  Date: 2026-04-06


## Outcomes & Retrospective

Interactive and named installation both work in the current CLI. A 2026-09-15 isolated TTY smoke
used FZF's non-interactive filter to select `resolve-comments`, and a separate named invocation
installed the same item directly. Both wrote only to a temporary project and were removed after
verification. The old `exec-plan` sample item has left the current notion-kit manifest, so current
examples should use an item returned by `ntn kit list`. `nix flake check -L` passed all 202 tests.


## Context and Orientation

### Project overview

This is a Haskell CLI tool (`ntn`) built with Cabal and `optparse-applicative`. It
manages Notion resources and includes a `kit` subcommand for distributing Claude Code
skills and subagents.

### Key files

- `src/NotionCli/Commands/Kit.hs` — All kit subcommands (list, install, update,
  uninstall, status). The install parser is at line 121, the `installItem` handler at
  line 190, and `KitInstallOpts` at line 44.

- `src/NotionCli/Fzf.hs` — FZF integration module. Exports `FzfConfig`,
  `detectFzfConfig`, `isFzfAvailable`, `FzfOpts` builders (`withPrompt`, `withHeader`,
  `withHeight`, `withAnsi`, `withNoSort`), `Candidate`, `FzfResult`, and `runFzf`.

- `src/NotionCli/Fzf/AliasSelector.hs` — Reference implementation of an FZF selector.
  Shows the pattern: format candidates with styled text, build default opts, call
  `runFzf`, handle `FzfSelected`/`FzfNoMatch`/`FzfCancelled`/`FzfError`.

- `src/NotionCli/Pretty.hs` — ANSI formatting helpers: `bold`, `dim`.

### Key types

```haskell
-- Current (to be changed):
data KitInstallOpts = KitInstallOpts
    { itemName :: !Text          -- required name
    , projectScope :: !Bool
    }

-- KitItem (skills and agents wrapped in a sum type):
data KitItem = KitSkillItem !SkillEntry | KitAgentItem !AgentEntry

-- FZF types (from NotionCli.Fzf):
data Candidate a = Candidate { candidateDisplay :: !Text, candidateValue :: !a }
data FzfResult a = FzfSelected !a | FzfNoMatch | FzfCancelled | FzfError !Text
```

### Term definitions

- **Kit manifest**: A `kit.json` file in the cached `notion-kit` git repository
  listing available skills and agents with their names, descriptions, and paths.
- **FzfConfig**: Runtime detection of whether `fzf` binary exists and whether a
  terminal is available for interactive input.
- **Candidate**: A selectable item in the FZF list, pairing display text with a
  typed value.


## Plan of Work

### Milestone 1: Make name optional and add FZF selection

**Scope**: Change the install parser to accept an optional name. When no name is
given, detect FZF and show an interactive picker. When FZF is unavailable, print a
clear error. The existing named-install path must continue to work unchanged.

**What exists at the end**: `ntn kit install` without arguments opens an FZF menu
of available kit items. `ntn kit install <name>` works exactly as before.

**Acceptance criteria**:
1. `ntn kit install` (no args) shows FZF menu with all skills and agents.
2. Selecting an item from the menu installs it.
3. Pressing Escape cancels without error.
4. `ntn kit install exec-plan` still installs the named item directly.
5. When FZF is not installed, `ntn kit install` prints an error with install hint.
6. `cabal build` succeeds.
7. `nix fmt` passes.

#### Edits

**File: `src/NotionCli/Commands/Kit.hs`**

1. **Add imports** (top of file, after existing imports):
   ```haskell
   import NotionCli.Fzf (Candidate (..), FzfResult (..), detectFzfConfig, isFzfAvailable, runFzf, withAnsi, withHeight, withNoSort, withPrompt)
   import NotionCli.Pretty (bold, dim)
   ```

2. **Change `KitInstallOpts.itemName`** from `!Text` to `!(Maybe Text)` (line 45):
   ```haskell
   data KitInstallOpts = KitInstallOpts
       { itemName :: !(Maybe Text)
       , projectScope :: !Bool
       }
   ```

3. **Update `installParser`** (lines 121-127) to use `optional`:
   ```haskell
   installParser :: Parser KitCommand
   installParser =
       KitInstall
           <$> ( KitInstallOpts
                   <$> optional (strArgument (metavar "NAME" <> help "Name of the skill or subagent to install (omit for interactive selection)"))
                   <*> switch (long "project" <> help "Install to project scope (.ntn/agents/) instead of user scope")
               )
   ```

4. **Update `handleKitCommand`** dispatch (line 151):
   ```haskell
   KitInstall (KitInstallOpts n proj) -> installItem n (scopeFromBool proj)
   ```
   The dispatch line stays the same since `installItem` will accept `Maybe Text`.

5. **Add `formatKitCandidate`** function (in the `kit install` section, before `installItem`):
   ```haskell
   formatKitCandidate :: KitItem -> Candidate KitItem
   formatKitCandidate item =
       Candidate
           { candidateDisplay = display
           , candidateValue = item
           }
     where
       display = case item of
           KitSkillItem entry ->
               bold (skillName entry) <> "  " <> dim "skill" <> "  " <> dim (skillDesc entry)
           KitAgentItem entry ->
               bold (agentNameOf entry) <> "  " <> dim "agent" <> "  " <> dim (agentDesc entry)
   ```
   This also requires two new accessor functions in the record-field-accessors section:
   ```haskell
   skillDesc :: SkillEntry -> Text
   skillDesc (SkillEntry _ d _ _) = d

   agentDesc :: AgentEntry -> Text
   agentDesc (AgentEntry _ d _) = d
   ```

6. **Add `selectKitItem`** function (after `formatKitCandidate`):
   ```haskell
   selectKitItem :: KitManifest -> IO KitItem
   selectKitItem manifest = do
       fzfConfig <- detectFzfConfig
       if isFzfAvailable fzfConfig
           then do
               let items = map KitSkillItem (skills manifest)
                        ++ map KitAgentItem (agents manifest)
                   candidates = map formatKitCandidate items
                   opts = withPrompt "install kit item> "
                       <> withHeight "40%"
                       <> withAnsi
                       <> withNoSort
               result <- runFzf fzfConfig opts candidates
               case result of
                   FzfSelected item -> pure item
                   FzfNoMatch -> do
                       hPutStrLn stderr "No items available in the kit."
                       exitFailure
                   FzfCancelled -> exitFailure
                   FzfError msg -> do
                       hPutStrLn stderr $ "Error: " <> T.unpack msg
                       exitFailure
           else do
               hPutStrLn stderr "No item name specified. Install fzf for interactive selection: https://github.com/junegunn/fzf"
               hPutStrLn stderr "Usage: ntn kit install NAME"
               exitFailure
   ```

7. **Rewrite `installItem`** signature and body (lines 190-205):
   ```haskell
   installItem :: Maybe Text -> KitScope -> IO ()
   installItem mName scope = do
       repoDir <- ensureKitRepo
       manifest <- loadManifest repoDir
       item <- case mName of
           Just itemN -> case lookupItem itemN manifest of
               Nothing -> do
                   hPutStrLn stderr $ "Error: '" <> T.unpack itemN <> "' not found in kit manifest."
                   exitFailure
               Just i -> pure i
           Nothing -> selectKitItem manifest
       doInstall repoDir item scope
       let (typeLabel, itemN) = case item of
               KitSkillItem entry -> ("skill", skillName entry)
               KitAgentItem entry -> ("agent", agentNameOf entry)
       targetBase <- resolveTargetDir scope
       TIO.putStrLn $
           "Installed " <> typeLabel <> " '" <> itemN <> "' to " <> T.pack targetBase
   ```


## Concrete Steps

All commands run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

1. Edit `src/NotionCli/Commands/Kit.hs` with the changes described above.

2. Build:
   ```bash
   cabal build
   ```
   Expected: compilation succeeds with no errors.

3. Format:
   ```bash
   nix fmt
   ```
   Expected: exits 0, possibly reformats the edited file.

4. Verify interactive mode:
   ```bash
   cabal run ntn -- kit install
   ```
   Expected: FZF menu appears with available kit items listed as `name  type  description`.

5. Verify named mode still works:
   ```bash
   cabal run ntn -- kit install resolve-comments
   ```
   Expected: installs the `resolve-comments` skill without opening fzf.


## Validation and Acceptance

1. **Interactive selection**: Run `ntn kit install` with no arguments. An FZF menu
   appears. Select an item with Enter — it installs and prints the success message.

2. **Cancel**: Run `ntn kit install`, press Escape. The command exits silently (no
   crash, no installation).

3. **Direct install**: Run `ntn kit install exec-plan`. The skill installs exactly as
   before this change.

4. **Bad name**: Run `ntn kit install nonexistent`. Error message appears:
   `Error: 'nonexistent' not found in kit manifest.`

5. **No FZF fallback**: Temporarily rename the `fzf` binary or set `PATH` to exclude
   it, then run `ntn kit install`. Error message appears:
   `No item name specified. Install fzf for interactive selection: ...`

6. **Build clean**: `cabal build` exits 0.

7. **Format clean**: `nix fmt` exits 0 with no diff.


## Idempotence and Recovery

All edits are to a single file (`Kit.hs`). If anything goes wrong, `git checkout src/NotionCli/Commands/Kit.hs` restores the original. The change is purely additive — no existing behavior is removed, only a new code path is added when the name argument is absent.


## Interfaces and Dependencies

**Existing modules used (no new dependencies)**:

- `NotionCli.Fzf`: `FzfConfig`, `detectFzfConfig`, `isFzfAvailable`, `FzfOpts` builders, `Candidate (..)`, `FzfResult (..)`, `runFzf`
- `NotionCli.Pretty`: `bold`, `dim`

**Changed signatures**:

In `src/NotionCli/Commands/Kit.hs`:

```haskell
-- Before:
installItem :: Text -> KitScope -> IO ()

-- After:
installItem :: Maybe Text -> KitScope -> IO ()
```

**New functions** (all in `src/NotionCli/Commands/Kit.hs`):

```haskell
formatKitCandidate :: KitItem -> Candidate KitItem
selectKitItem :: KitManifest -> IO KitItem
skillDesc :: SkillEntry -> Text
agentDesc :: AgentEntry -> Text
```


Revision note (2026-09-15): Completed both deferred install smokes in an isolated project, replaced
the stale `exec-plan` example with the currently published `resolve-comments` item, and filled the
retrospective with current evidence.
