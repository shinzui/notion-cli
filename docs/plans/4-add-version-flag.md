---
id: 4
slug: add-version-flag
title: "Add --version Flag with Embedded Git SHA"
kind: exec-plan
created_at: 2026-03-30T03:08:18Z
intention: "intention_01kmyafst5ejbs8daqxk1n4cfa"
---


# Add --version Flag with Embedded Git SHA

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, a user can run `notion-cli --version` and see output like
`notion-cli v0.1.0.0 (a1b2c3d)`, where `0.1.0.0` comes from the `.cabal` file and
`a1b2c3d` is the short git commit hash at which the binary was built. This gives users
a reliable way to identify the exact build they are running — useful for bug reports,
troubleshooting, and verifying that an update took effect.

Two build contexts are supported with different strategies for obtaining the git hash:

- **`cabal build` (local development):** The `.git/` directory is available, so
  Template Haskell (via the `githash` library) reads the commit hash at compile time.

- **`nix build` (CI / release):** Nix strips `.git/` from the build sandbox, so the
  git hash is injected as a CPP flag (`-DGIT_HASH`) derived from the flake's
  `self.shortRev`.

If neither source is available (e.g. building from a source tarball), the version
string omits the commit suffix gracefully: `notion-cli v0.1.0.0`.


## Progress

- [x] Create `src/NotionCli/Version.hs` with `appVersion`, `gitCommitShort`, and `appVersionWithGit`. (2026-03-29)
- [x] Add `githash` dependency to `notion-cli.cabal` and register the new module. (2026-03-29)
- [x] Add `Paths_notion_cli` to `autogen-modules` and `other-modules` in cabal file. (2026-03-29)
- [x] Wire `--version` into the CLI parser in `src/NotionCli/Cli.hs`. (2026-03-29)
- [x] Verify `cabal build` succeeds and `notion-cli --version` shows version with git hash. (2026-03-29)
- [x] Update `flake.nix` to thread `gitRev` into the overlay. (2026-03-29)
- [x] Update `nix/haskell-overlay.nix` to pass `-DGIT_HASH` from the flake's `self.shortRev`. (2026-03-29)
- [x] Verify `nix build` succeeds and the resulting binary shows version with git hash. (2026-03-29)


## Surprises & Discoveries

- On arm64 (Apple Silicon), using `Paths_notion_cli` via Template Haskell without
  listing it in `autogen-modules` and `other-modules` in the cabal file causes a
  linker error: `Absolute addressing not allowed in arm64 code`. Adding both
  `autogen-modules: Paths_notion_cli` and `other-modules: Paths_notion_cli` to the
  library stanza resolved it.


## Decision Log

- Decision: Use the dual-strategy approach (Template Haskell + CPP fallback) from
  the `version-with-git-sha` recipe rather than a simpler build-time approach.
  Rationale: The project already has a Nix build (`flake.nix`, `nix/haskell-overlay.nix`)
  and a local `cabal build` workflow. A single strategy cannot cover both contexts
  because Nix strips `.git/`. The dual approach handles both gracefully with a clean
  fallback chain.
  Date: 2026-03-29

- Decision: Name the module `NotionCli.Version` to match the project's flat module
  convention under `NotionCli.*`.
  Rationale: All project modules live under `NotionCli.` (e.g. `NotionCli.Cli`,
  `NotionCli.Config`). A top-level `Version` module would break the pattern.
  Date: 2026-03-29


## Outcomes & Retrospective

All milestones completed successfully on 2026-03-29.

- `cabal build` produces a binary that shows `notion-cli v0.1.0.0 (435fbc7)` — the
  TH path works correctly, reading the git hash from `.git/` at compile time.
- `nix build` with uncommitted changes produces `notion-cli v0.1.0.0 (dirty)` — the
  CPP fallback path works. Once changes are committed, `self.shortRev` will supply the
  actual 7-char hash.
- `--help` output includes the `--version` option and all existing commands are
  unaffected.
- Surprise: `Paths_notion_cli` must be explicitly listed in `autogen-modules` and
  `other-modules` on arm64 to avoid a linker error. This is documented in the
  Surprises section.


## Context and Orientation

The project is a Haskell CLI application called `notion-cli`. Here are the key files
relevant to this plan:

`notion-cli.cabal` — the Cabal package descriptor at the repository root. It declares
the library (with source in `src/`) and the executable (with entry point `app/Main.hs`).
The package version is `0.1.0.0`. The library stanza lists all exposed modules and
build dependencies. The GHC language level is `GHC2024`.

`src/NotionCli/Cli.hs` — the CLI entry point, exported as `runCli`. It defines a
`FullCommand` type pairing `GlobalOpts` (currently just `--workspace`) with a `Command`
sum type. The top-level parser is built with `optparse-applicative` and exposed through
the `opts :: ParserInfo FullCommand` binding. The `helper` combinator (which adds
`--help`) is already applied via `<**> helper`. We will add a `--version` info option
in the same position.

`app/Main.hs` — simply calls `runCli`.

`flake.nix` — the Nix flake. It builds the Haskell package through a `haskellPackages`
override set. The flake receives `self` in its outputs, which provides `self.shortRev`
(a 7-character git SHA when the working tree is clean) or `self.rev` (full 40-char SHA).
Currently, no git revision information is passed to the Haskell build.

`nix/haskell-overlay.nix` — the Haskell package overlay. It currently accepts `pkgs`
and `notion-client-src` as arguments. The `notion-cli` derivation is built with
`callCabal2nix` and has `dontCheck` / `doJailbreak` applied. We will add
`overrideCabal` to inject the `-DGIT_HASH` CPP flag here.

`src/NotionCli/Prelude.hs` — re-exports common modules. It includes `Data.Text (Text)`.

**Key terms:**

- **Template Haskell (TH):** A GHC feature that runs Haskell code at compile time to
  generate code. The `githash` library uses TH to read `.git/` and embed the commit
  hash as a string literal in the compiled binary.

- **CPP (C Pre-Processor):** GHC can process `#ifdef` / `#endif` directives. A define
  like `-DGIT_HASH="abc1234"` makes the macro `GIT_HASH` expand to the string
  `"abc1234"` inside any module that uses `{-# LANGUAGE CPP #-}`.

- **`Paths_notion_cli`:** A module auto-generated by Cabal that provides
  `version :: Version` (the package version from the `.cabal` file). We import it in
  our Version module.

- **`githash`:** A Haskell library that provides `tGitInfoCwdTry`, a Template Haskell
  splice. At compile time it attempts to read `.git/` in the current working directory.
  It returns `Either String GitInfo`; from `GitInfo` you can extract `giHash :: String`
  (the full 40-char SHA).


## Plan of Work

The work proceeds in two milestones.


### Milestone 1: Version Module and CLI Flag (cabal build)

This milestone creates the `NotionCli.Version` module, wires `--version` into the CLI
parser, and verifies that `cabal build && cabal run notion-cli -- --version` produces
the expected output.

**Create `src/NotionCli/Version.hs`.**

This module needs two language pragmas: `CPP` (for the `#ifdef GIT_HASH` fallback) and
`TemplateHaskell` (for the `githash` TH splice). It exports three bindings:

- `appVersion :: Text` — the base version string from `Paths_notion_cli.version`,
  formatted via `Data.Version.showVersion`.

- `gitCommitShort :: Maybe Text` — the first 7 characters of the git commit hash.
  It first tries the TH-embedded `gitInfo` (which succeeds when `.git/` was present at
  compile time), then falls back to the CPP macro `GIT_HASH` (which is defined during
  Nix builds). If neither is available, returns `Nothing`.

- `appVersionWithGit :: Text` — the user-facing version string, e.g.
  `"notion-cli v0.1.0.0 (a1b2c3d)"`. It combines `appVersion` with `gitCommitShort`.

The module body follows the pattern from the reference recipe, adapted for
`notion-cli`:

    {-# LANGUAGE CPP #-}
    {-# LANGUAGE TemplateHaskell #-}

    module NotionCli.Version
      ( appVersion,
        appVersionWithGit,
        gitCommitShort,
      )
    where

    import Data.Text (Text, pack)
    import Data.Version (showVersion)
    import GitHash (GitInfo, giHash, tGitInfoCwdTry)
    import Paths_notion_cli (version)

    appVersion :: Text
    appVersion = pack (showVersion version)

    gitInfo :: Either String GitInfo
    gitInfo = $$tGitInfoCwdTry

    nixGitHash :: Maybe Text
    #ifdef GIT_HASH
    nixGitHash = Just GIT_HASH
    #else
    nixGitHash = Nothing
    #endif

    gitCommitShort :: Maybe Text
    gitCommitShort = case gitInfo of
      Right gi -> Just $ pack $ take 7 $ giHash gi
      Left _   -> nixGitHash

    appVersionWithGit :: Text
    appVersionWithGit = "notion-cli v" <> appVersion <> commitSuffix
      where
        commitSuffix = maybe "" (\c -> " (" <> c <> ")") gitCommitShort

**Update `notion-cli.cabal`.**

Add `githash ^>=0.1` to the library's `build-depends`. Add `NotionCli.Version` to the
`exposed-modules` list.

**Wire `--version` into `src/NotionCli/Cli.hs`.**

Import `appVersionWithGit` from `NotionCli.Version` and `Data.Text qualified as T`
(T is not currently imported but `Text.unpack` is needed). In the `opts` binding,
chain a `simpleVersioner`-style info option alongside `helper`:

    opts :: ParserInfo FullCommand
    opts =
        info
            (fullCommandParser <**> helper <**> versionOpt)
            (fullDesc <> header "notion-cli - CLI for interacting with a Notion workspace")

    versionOpt :: Parser (a -> a)
    versionOpt =
        infoOption
            (Text.unpack appVersionWithGit)
            (long "version" <> help "Show version information")

The `infoOption` combinator from `optparse-applicative` prints the given string and
exits when `--version` is passed. It composes with `<**>` just like `helper`.

**Verification.** Run:

    cabal build

Then:

    cabal run notion-cli -- --version

Expected output (the exact hash will vary):

    notion-cli v0.1.0.0 (a1b2c3d)


### Milestone 2: Nix Build Integration

This milestone ensures `nix build` produces a binary with the git hash embedded via CPP.

**Update `flake.nix`.**

Capture `self.shortRev` (or fall back to `"dirty"`) and pass it to the overlay. In the
`let` block, add:

    gitRev = self.shortRev or "dirty";

Then pass `gitRev` as an argument to the overlay import:

    (import ./nix/haskell-overlay.nix {
      inherit pkgs gitRev;
      inherit (inputs) notion-client-src;
    });

**Update `nix/haskell-overlay.nix`.**

Accept `gitRev` as a new parameter. Wrap the `notion-cli` derivation with
`overrideCabal` to inject the CPP flag:

    notion-cli = overrideCabal
      (drv: {
        configureFlags = (drv.configureFlags or [ ]) ++ [
          "--ghc-option=-DGIT_HASH=\"${builtins.substring 0 7 gitRev}\""
        ];
      })
      (dontCheck (doJailbreak (final.callCabal2nix "notion-cli" ../. { })));

Note: `overrideCabal` from `pkgs.haskell.lib.compose` takes the override function
first and the derivation second (compose-style).

**Verification.** From the repository root, with a clean git state, run:

    nix build

Then:

    ./result/bin/notion-cli --version

Expected output:

    notion-cli v0.1.0.0 (a1b2c3d)

If the working tree has uncommitted changes, `self.shortRev` is unavailable and the
fallback `"dirty"` is used, producing:

    notion-cli v0.1.0.0 (dirty)


## Concrete Steps

All commands are run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

**Step 1:** Create `src/NotionCli/Version.hs` with the contents shown in Milestone 1.

**Step 2:** Edit `notion-cli.cabal`:
- Add `NotionCli.Version` to `exposed-modules` (alphabetically, after `NotionCli.Pretty`).
- Add `githash ^>=0.1,` to `build-depends`.

**Step 3:** Edit `src/NotionCli/Cli.hs`:
- Add import: `import NotionCli.Version (appVersionWithGit)`
- Add a `versionOpt` binding.
- Modify `opts` to include `<**> versionOpt`.

**Step 4:** Build and test:

    cabal build

    cabal run notion-cli -- --version

Expected:

    notion-cli v0.1.0.0 (a1b2c3d)

**Step 5:** Edit `flake.nix`:
- Add `gitRev = self.shortRev or "dirty";` in the `let` block.
- Pass `inherit gitRev;` to the overlay import.

**Step 6:** Edit `nix/haskell-overlay.nix`:
- Add `gitRev` parameter.
- Wrap `notion-cli` with `overrideCabal` to inject `--ghc-option=-DGIT_HASH=...`.

**Step 7:** Build and test with Nix:

    nix build
    ./result/bin/notion-cli --version

Expected:

    notion-cli v0.1.0.0 (<7-char hash or "dirty">)


## Validation and Acceptance

The feature is accepted when all of the following hold:

1. `cabal build` completes without errors.
2. `cabal run notion-cli -- --version` prints a version string matching the pattern
   `notion-cli v0.1.0.0 (<7-char hex hash>)`.
3. `notion-cli --help` still works and does not show any regression.
4. `nix build` completes without errors.
5. `./result/bin/notion-cli --version` prints a version string with the git hash
   (or `dirty` if uncommitted changes exist).
6. Running `notion-cli` without `--version` behaves exactly as before (no regressions
   in subcommand dispatch).


## Idempotence and Recovery

All steps are safe to repeat. `cabal build` is incremental. `nix build` is
deterministic. If the `githash` TH splice fails (e.g. the `.git/` directory is
corrupt), it returns `Left` and the code falls back to the CPP path, then to
no-hash-at-all. There is no destructive step in this plan.

If a step fails partway, fix the issue and re-run the same command. No rollback is
needed because we are only adding new code and modifying existing declarations in
an additive way.


## Interfaces and Dependencies

**New dependency:** `githash ^>=0.1` (Hackage). Provides Template Haskell splices for
embedding git information at compile time. Key types and functions:

- `GitHash.GitInfo` — opaque type holding git metadata.
- `GitHash.giHash :: GitInfo -> String` — full 40-character commit hash.
- `GitHash.tGitInfoCwdTry :: Code Q (Either String GitInfo)` — TH splice that reads
  `.git/` in the current working directory. Returns `Right GitInfo` on success,
  `Left String` with an error message on failure.

**New module:** `src/NotionCli/Version.hs` exporting:

    appVersion :: Text
    appVersionWithGit :: Text
    gitCommitShort :: Maybe Text

**Modified modules:**

- `src/NotionCli/Cli.hs` — new import of `NotionCli.Version`, new `versionOpt` binding,
  `opts` updated to include `<**> versionOpt`.

**Modified Nix files:**

- `flake.nix` — new `gitRev` binding, passed to overlay.
- `nix/haskell-overlay.nix` — new `gitRev` parameter, `overrideCabal` on `notion-cli`.
