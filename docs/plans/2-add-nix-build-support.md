---
id: 2
slug: add-nix-build-support
title: "Add Nix Build Support Using Shared Haskell-Nix Infrastructure"
kind: exec-plan
created_at: 2026-03-30T02:06:28Z
---


# Add Nix Build Support Using Shared Haskell-Nix Infrastructure

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, running `nix build` in the notion-cli repository will produce a
working `notion-cli` executable. The build will use the shared `shinzui/haskell-nix`
flake for Haskell package patches (the same infrastructure that the rei project uses),
ensuring consistent GHC 9.12.2 compatibility fixes across projects. The `notion-client`
library is on Hackage but not in the nixpkgs Haskell package set, so it will be added
to the nix overlay via a flake input pointing to its GitHub source.

**User-visible outcome:** `nix build` succeeds and produces
`./result/bin/notion-cli` that behaves identically to a cabal-built binary.


## Progress

- [x] Upgrade GHC version string from `ghc912` to `ghc9122` in `flake.nix`. (2026-03-29)
- [x] Add `haskell-nix` flake input to `flake.nix`. (2026-03-29)
- [x] Add `notion-client-src` flake input pointing to GitHub (on Hackage but not in nixpkgs). (2026-03-29)
- [x] Create `nix/haskell-overlay.nix` with notion-client and notion-cli package definitions. (2026-03-29)
- [x] Remove `optional-packages` from `cabal.project` (use Hackage version for cabal too). (2026-03-29)
- [x] Wire `haskellPackages` override in `flake.nix` using `composeExtensions` pattern. (2026-03-29)
- [x] Update `treefmt.nix` to accept and use `ghcVersion` parameter (align with rei pattern). (2026-03-29)
- [x] Update `treefmt` evaluation in `flake.nix` to pass `ghcVersion` and `pkgs`. (2026-03-29)
- [x] Update `packages.default` to reference the overridden `haskellPackages.notion-cli`. (2026-03-29)
- [x] Run `nix build` and verify the binary works. (2026-03-29)
- [x] Run `nix develop` and verify the dev shell still works — GHC 9.12.2 confirmed. (2026-03-29)
- [x] Run `nix flake check` and verify formatting/hooks pass. (2026-03-29)
- [x] Run `nix fmt` to apply cabal-gild formatting to .cabal and Haskell files. (2026-03-29)


## Surprises & Discoveries

- Switching from `cabal-fmt` to `cabal-gild` reformats the `.cabal` file and Haskell
  source files. `nix fmt` must be run after the switch to avoid pre-commit check
  failures. 7 files were reformatted. (2026-03-29)


## Decision Log

- Decision: Use a GitHub flake input for notion-client in nix; use Hackage for cabal.
  Rationale: notion-client is published on Hackage but is not present in the nixpkgs
  Haskell package set. For nix, we need a flake input to provide the source so
  `callCabal2nix` can build it. For cabal, the Hackage version should be used directly
  (no local path override). The previous `optional-packages` local path in
  `cabal.project` should be removed.
  Date: 2026-03-29

- Decision: Align GHC version to `ghc9122` (matching rei and haskell-nix).
  Rationale: The shared haskell-nix patches target GHC 9.12.2. The current `ghc912`
  string in notion-cli's flake.nix resolves to GHC 9.12.1 (or the nixpkgs default for
  that attribute). Aligning to `ghc9122` ensures the patches apply correctly and
  matches the version notion-client is tested with.
  Date: 2026-03-29

- Decision: Switch treefmt.nix from `cabal-fmt` to `cabal-gild` to match rei.
  Rationale: The rei project uses `cabal-gild` (a more capable cabal file formatter).
  Aligning the formatter ensures consistency across projects that share infrastructure.
  Date: 2026-03-29


## Outcomes & Retrospective

All milestones completed successfully:
- `nix build` produces a working `notion-cli` binary at `./result/bin/notion-cli`.
- `nix develop` provides a dev shell with GHC 9.12.2, cabal, HLS, and pre-commit hooks.
- `nix flake check` passes all formatting and pre-commit checks.
- The shared `shinzui/haskell-nix` infrastructure is wired in via `composeExtensions`,
  matching the rei project pattern exactly.
- notion-client is built from GitHub source via flake input (pinned to 0.3.1.0 release).
- `cabal.project` no longer references a local path for notion-client.


## Context and Orientation

### Repository Layout

The notion-cli project is a Haskell CLI application at
`/Users/shinzui/Keikaku/bokuno/notion-cli/`. Key files:

- `flake.nix` — Nix flake defining inputs, dev shell, formatter, and packages.
- `treefmt.nix` — Formatter configuration (nixpkgs-fmt, fourmolu, cabal-fmt).
- `notion-cli.cabal` — Cabal package definition. Single package, library + executable.
- `cabal.project` — Cabal project file; declares notion-client as an optional local package.
- `app/Main.hs` — Executable entry point.
- `src/NotionCli/` — All library source modules.

### Current Build State

The flake currently declares `packages.default = haskellPackages.notion-cli` but does
**not** override `haskellPackages` with any custom overlays. This means `nix build`
will attempt to find `notion-cli` and all its dependencies (including `notion-client`)
in the stock nixpkgs Haskell package set — which fails because `notion-client` is on
Hackage but not in nixpkgs.

The dev shell works because it only provides GHC and tools; actual building is done
by cabal, which resolves notion-client from Hackage.

### Key Dependency: notion-client

`notion-client` (version 0.3.1.0) is a Haskell library published on Hackage. Its
source is also on GitHub. It provides the Notion API client used by notion-cli.

It is **not** in the nixpkgs Haskell package set, so nix cannot resolve it
automatically. A flake input is needed to fetch its source so the overlay can build
it via `callCabal2nix`. Its dependencies are standard (aeson, servant,
servant-client, http-client-tls, etc.) and are available in nixpkgs.

The `cabal.project` currently has an `optional-packages` entry pointing to a local
clone. This should be removed so cabal resolves notion-client from Hackage.

### Shared Infrastructure: haskell-nix

The `shinzui/haskell-nix` flake (local clone at
`/Users/shinzui/Keikaku/bokuno/haskell-nix/`) provides a reusable Haskell package
overlay that fixes GHC 9.12.2 compatibility issues for common packages. It exports:

```
inputs.haskell-nix.lib.haskellExtension :: haskellLib -> pkgs -> hself -> hsuper -> { ... }
```

This function returns a Haskell package set overlay that applies version pins,
jailbreaks, and patches for packages that don't build cleanly with GHC 9.12.2.
Notable patches include: optparse-applicative 0.19, hasql ecosystem, tool jailbreaks
(fourmolu, hlint, ormolu, cabal-gild, etc.).

### The rei Pattern

The rei project (`/Users/shinzui/Keikaku/bokuno/rei-project/rei/`) demonstrates the
target pattern:

1. `flake.nix` imports `haskell-nix` as a flake input.
2. Private dependencies are declared as flake inputs with `flake = false`.
3. A `nix/haskell-overlay.nix` file defines local package overrides using
   `callCabal2nix`, `dontCheck`, and `doJailbreak`.
4. `haskellPackages` is constructed by composing the shared `haskellExtension` with
   the local overlay using `lib.composeExtensions`.
5. `packages.default` references a package from the overridden set.


## Plan of Work

### Milestone 1: Wire Up Nix Build Infrastructure

**Scope:** Add haskell-nix and notion-client as flake inputs, create the local
haskell overlay, and update flake.nix to produce a buildable package.

**What exists at the end:** `nix build` produces `./result/bin/notion-cli`.

**Acceptance:** Run `nix build` successfully, then run `./result/bin/notion-cli --help`
and observe usage output.

#### Step 1: Update `flake.nix` inputs

Add two new inputs to the `inputs` block in `flake.nix`:

```nix
# Shared Haskell patch management
haskell-nix.url = "github:shinzui/haskell-nix";

# On Hackage but not in nixpkgs — fetch source for callCabal2nix
notion-client-src = { url = "github:shinzui/notion-client/<COMMIT_SHA>"; flake = false; };
```

The `notion-client-src` input must be pinned to a specific commit matching the
Hackage release version (0.3.1.0). Determine the appropriate commit from the
notion-client repo before writing the input.

#### Step 0 (prerequisite): Remove local path from `cabal.project`

Remove the `optional-packages` section from `cabal.project` so cabal resolves
notion-client from Hackage:

```
packages:
  .
```

#### Step 2: Update GHC version

In `flake.nix`, change `ghcVersion = "ghc912"` to `ghcVersion = "ghc9122"`.

#### Step 3: Create `nix/haskell-overlay.nix`

Create a new file `nix/haskell-overlay.nix` following the rei pattern:

```nix
{ pkgs
, notion-client-src
}:
let
  inherit (pkgs.haskell.lib.compose) doJailbreak dontCheck;
in
final: prev: {
  notion-client = dontCheck (doJailbreak (final.callCabal2nix "notion-client"
    notion-client-src
    { }));

  notion-cli = dontCheck (doJailbreak (final.callCabal2nix "notion-cli" ../. { }));
}
```

This overlay:
- Builds `notion-client` from the flake input source.
- Builds `notion-cli` from the current project root.
- Applies `dontCheck` (skip tests in nix) and `doJailbreak` (relax version bounds)
  to both, matching the rei convention.

#### Step 4: Wire `haskellPackages` override in `flake.nix`

Replace the simple `haskellPackages = pkgs.haskell.packages."${ghcVersion}";` with:

```nix
haskellPackages = pkgs.haskell.packages.${ghcVersion}.override {
  overrides = lib.composeExtensions
    (inputs.haskell-nix.lib.haskellExtension pkgs.haskell.lib.compose pkgs)
    (import ./nix/haskell-overlay.nix {
      inherit pkgs;
      inherit (inputs) notion-client-src;
    });
};
```

This composes the shared haskell-nix patches (first) with the local overlay (second),
matching the rei pattern exactly.

Also add `lib = pkgs.lib;` to the `let` block and update the `outputs` function
signature to use `@inputs` pattern (or add `...` to capture extra inputs).

#### Step 5: Update `treefmt.nix`

Change `treefmt.nix` to accept `ghcVersion` and `pkgs` parameters and switch from
`cabal-fmt` to `cabal-gild`:

```nix
{ pkgs, ghcVersion, ... }:
let
  haskellPkgs = pkgs.haskell.packages."${ghcVersion}";
in
{
  projectRootFile = "flake.nix";
  programs.nixpkgs-fmt.enable = true;
  programs.fourmolu.enable = true;
  programs.fourmolu.package = haskellPkgs.fourmolu;
  programs.cabal-gild.enable = true;
  programs.cabal-gild.package = haskellPkgs.cabal-gild;
}
```

Update the `treefmtEval` line in `flake.nix` to pass the new parameters:

```nix
treefmtEval = treefmt-nix.lib.evalModule pkgs (import ./treefmt.nix { inherit pkgs ghcVersion; });
```

#### Step 6: Update outputs function signature

Change the outputs function from:

```nix
outputs = { self, nixpkgs, flake-utils, treefmt-nix, pre-commit-hooks }:
```

to:

```nix
outputs = { self, nixpkgs, flake-utils, treefmt-nix, pre-commit-hooks, ... }@inputs:
```

This allows accessing `inputs.haskell-nix` and `inputs.notion-client-src` inside the
function body.


### Milestone 2: Validate

**Scope:** Run nix build, nix develop, and nix flake check to confirm everything works.

**Acceptance:** All three commands succeed. The built binary prints help output.

#### Validation Commands

From the project root (`/Users/shinzui/Keikaku/bokuno/notion-cli`):

```bash
# Build the package
nix build

# Verify the binary exists and runs
./result/bin/notion-cli --help
# Expected: Usage information for notion-cli

# Verify dev shell still works
nix develop --command bash -c "cabal --version && ghc --version"
# Expected: cabal and GHC version output

# Verify flake checks pass
nix flake check
# Expected: no errors
```


## Concrete Steps

All commands are run from `/Users/shinzui/Keikaku/bokuno/notion-cli`.

1. Remove the `optional-packages` section from `cabal.project` so cabal uses
   the Hackage version of notion-client.

2. Determine the commit SHA for the notion-client release matching version 0.3.1.0
   (check the repo's tags or git log).

3. Create the `nix/` directory:
   ```bash
   mkdir -p nix
   ```

3. Edit `flake.nix` — add inputs, update outputs signature, wire haskellPackages
   (see Milestone 1, Steps 1–4, 6 for exact content).

4. Create `nix/haskell-overlay.nix` (see Milestone 1, Step 3 for exact content).

5. Edit `treefmt.nix` (see Milestone 1, Step 5 for exact content).

6. Update the flake lock:
   ```bash
   nix flake update
   ```
   Expected: lock file updated with new inputs (haskell-nix, notion-client-src).

7. Build:
   ```bash
   nix build
   ```
   Expected: build completes, `./result/bin/notion-cli` exists.

8. Smoke test:
   ```bash
   ./result/bin/notion-cli --help
   ```
   Expected: help/usage output.

9. Dev shell test:
   ```bash
   nix develop --command bash -c "ghc --version"
   ```
   Expected: `The Glorious Glasgow Haskell Compilation System, version 9.12.2`.

10. Flake check:
    ```bash
    nix flake check
    ```
    Expected: passes without errors.


## Validation and Acceptance

1. **Build succeeds:** `nix build` completes without error.
2. **Binary works:** `./result/bin/notion-cli --help` prints usage information.
3. **Dev shell works:** `nix develop` drops into a shell with GHC 9.12.2 and cabal.
4. **Checks pass:** `nix flake check` reports no failures.
5. **Formatter works:** `nix fmt` runs without error (uses updated treefmt config).


## Idempotence and Recovery

All steps are idempotent:

- `nix flake update` can be re-run safely; it just refreshes the lock file.
- `nix build` is deterministic and cached; re-running is a no-op if nothing changed.
- File edits (flake.nix, treefmt.nix, haskell-overlay.nix) can be re-applied.
- If the build fails, inspect the error, fix the overlay or inputs, and re-run
  `nix build`. No rollback is needed since we are only adding/editing files.

To revert all changes: `git checkout -- flake.nix treefmt.nix && rm -rf nix/`.


## Interfaces and Dependencies

### External Flake Inputs

- **`github:shinzui/haskell-nix`** — Shared Haskell patch management. Provides
  `lib.haskellExtension` which returns a Haskell package set overlay fixing GHC 9.12.2
  compatibility for common packages (optparse-applicative, hasql, fourmolu, etc.).

- **`github:shinzui/notion-client/<SHA>`** — Notion API client library. Published on
  Hackage but not in nixpkgs. Fetched as a non-flake source (`flake = false`). Built
  via `callCabal2nix`.

### Key Nix Functions Used

- `pkgs.haskell.packages.ghc9122.override { overrides = ...; }` — Override the GHC
  9.12.2 package set with custom package definitions.
- `lib.composeExtensions` — Compose two Haskell package set overlays into one.
- `pkgs.haskell.lib.compose.dontCheck` — Skip test suites during nix build.
- `pkgs.haskell.lib.compose.doJailbreak` — Remove Cabal version upper bounds.
- `final.callCabal2nix "name" src {}` — Build a Haskell package from a cabal file
  found in `src`.

### Files Created or Modified

| File | Action | Purpose |
|------|--------|---------|
| `cabal.project` | Modified | Remove optional-packages local path (use Hackage) |
| `flake.nix` | Modified | Add inputs, wire haskellPackages override, update treefmt eval |
| `nix/haskell-overlay.nix` | Created | Define notion-client and notion-cli packages |
| `treefmt.nix` | Modified | Accept ghcVersion param, switch to cabal-gild |
