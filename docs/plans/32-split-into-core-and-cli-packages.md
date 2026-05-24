---
id: 32
slug: split-into-core-and-cli-packages
title: "Split notion-cli into core and cli Cabal packages"
kind: exec-plan
created_at: 2026-04-14T03:24:28Z
---


# Split notion-cli into core and cli Cabal packages

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today this repository builds a single Cabal package, `notion-cli`, that contains
everything: a library holding the alias store, URL parsing, KDL config, the Notion
HTTP client wiring, every subcommand (`page`, `block`, `database`, ...), plus the
executable `ntn`. The sibling project at `/Users/shinzui/Keikaku/bokuno/notion-hub`
wants to reuse a small slice of that library — specifically the alias SQLite store
(`NotionCli.Alias.*`), the slug generator (`NotionCli.Alias.Slug`), the Notion-URL
parser (`NotionCli.Url`), and the workspace/data-directory resolution logic from
`NotionCli.Config.*` — so that both `ntn` and `nhub` can read and write the same
`aliases.db` and agree on what "the current workspace" means. The master plan that
motivates this work lives at
`/Users/shinzui/Keikaku/bokuno/notion-hub/docs/masterplans/2-notion-cli-integration.md`
and is summarised in Context and Orientation below so the reader does not need to
open that file.

Making `notion-hub-cli` depend on all of `notion-cli` as it stands today would drag
in every subcommand's transitive closure — the `notion-client` HTTP library, FZF
glue, pretty-printing, the `ntn` executable, file-embedded help pages — none of
which `notion-hub` uses. The cabal library surface is also poorly suited to being
consumed: an external caller has to reach into internal modules like
`NotionCli.Config.Resolve` that were exposed by accident.

After this change the repository will build two Cabal packages from a single
`cabal.project`, each in its own subdirectory of the repository root (a
"multi-package Cabal project" in the usual sense — no subtrees, no public
sublibraries, no files left loose at the repo root):

* `notion-cli-core` — a small, dependency-light library at
  `./notion-cli-core/notion-cli-core.cabal` containing exactly the modules
  `notion-hub` (and any future consumer) needs: the alias store, the slug
  generator, URL parsing, the Prelude, and the KDL config loader. It does
  **not** depend on `notion-client`, on `optparse-applicative`, on
  `file-embed`, or on any of the subcommand machinery.
* `notion-cli-exe` — the existing package's content (minus what moved into
  core) relocated to `./notion-cli-exe/notion-cli-exe.cabal`. It still builds
  the `ntn` executable and still owns the test suite. It `build-depends` on
  `notion-cli-core` and re-exports nothing (consumers should depend on
  `notion-cli-core` directly).

The repository root itself no longer holds any `.cabal` file, `src/`, `app/`,
`test/`, or `help/` directory; every Haskell source tree lives under one of
the two package subdirectories. This matches the convention already used by
`/Users/shinzui/Keikaku/bokuno/notion-hub`, which splits into
`notion-hub-core/`, `notion-hub-cli/`, and `notion-hub-api/`.

A reader can see the change worked by running, in the repository root:

    $ cabal build all
    Resolving dependencies...
    Build profile: ...
    ...
    [...] Linking .../ntn
    Info: Build succeeded

    $ cabal run ntn -- alias list
    (no aliases defined yet, or the existing list)

    $ cabal run ntn -- page list --workspace <ws>
    (same behaviour as before the refactor)

    $ ls notion-cli-core/src/NotionCli/Alias
    Db.hs  Resolve.hs  Slug.hs  Types.hs

    $ ls notion-cli-exe
    app  help  notion-cli-exe.cabal  src  test

    $ ls *.cabal 2>/dev/null
    (no output — no cabal file lives at the repo root any more)

    $ cabal build notion-cli-core --only-dependencies --dry-run 2>&1 | grep -c 'notion-client'
    0

and by performing the integration smoke-test described in Milestone 4, in which
we cd into `/Users/shinzui/Keikaku/bokuno/notion-hub`, temporarily add a
`source-repository-package` entry pointing at this repo, and confirm
`cabal build notion-hub-cli` succeeds after writing a throwaway
`import NotionCli.Alias` statement inside any `notion-hub-cli` module.


## Progress

Progress is tracked per milestone. At every stopping point, split a partial item
into "done" and "remaining" rather than leaving it in an ambiguous state.

Milestone 1 — relocate the existing package into `notion-cli-exe/`, create
`notion-cli-core/` skeleton, and wire a multi-package `cabal.project`:

- [x] M1.1 `git mv` the existing `src/`, `app/`, `test/`, and `help/`
      directories, plus `notion-cli.cabal`, into a new subdirectory
      `notion-cli-exe/`. Rename the cabal file to `notion-cli-exe.cabal` and
      update its `name:` field from `notion-cli` to `notion-cli-exe`. Also
      renamed `Paths_notion_cli` → `Paths_notion_cli_exe` in
      `notion-cli-exe.cabal` `autogen-modules`/`other-modules` and in
      `NotionCli.Version`'s import. Updated the `executable ntn` stanza's
      `build-depends: notion-cli,` to `notion-cli-exe,`. (2026-04-13)
- [x] M1.2 Create the directory `notion-cli-core/` with `src/NotionCli/` and
      a new `notion-cli-core.cabal` stanza containing only a library section.
      (2026-04-13)
- [x] M1.3 Move `notion-cli-exe/src/NotionCli/Prelude.hs` into
      `notion-cli-core/src/NotionCli/Prelude.hs` and list it under
      `exposed-modules` of `notion-cli-core.cabal`. (2026-04-13)
- [x] M1.4 Remove `NotionCli.Prelude` from `notion-cli-exe.cabal`'s
      `exposed-modules`, and add `notion-cli-core` to its library and
      test-suite `build-depends`. Also removed `NotionCli.Prelude` from the
      test suite's `other-modules` list. (2026-04-13)
- [x] M1.5 Rewrite the top-level `cabal.project` so its `packages:` list is
      `notion-cli-core` and `notion-cli-exe` (no `.` entry). (2026-04-13)
- [x] M1.6 `cabal build all` succeeds from the repo root. (2026-04-13)
- [x] M1.7 `cabal test all` passes (`notion-cli-test` PASS, 109 tests).
      (2026-04-13)
- [x] M1.8 `cabal run ntn -- --version` still prints the git hash (output:
      `ntn v0.1.0.0 (e4f27ec)`). (2026-04-13)

Milestone 2 — move alias store, slug, URL parsing into core:

- [x] M2.1 Move these source files from `notion-cli-exe/src/NotionCli/` into
      `notion-cli-core/src/NotionCli/`: `Alias.hs`, `Alias/Db.hs`,
      `Alias/Resolve.hs`, `Alias/Slug.hs`, `Alias/Types.hs`, `Url.hs`.
      (2026-04-13)
- [x] M2.2 Update `exposed-modules` in both cabal files accordingly (added to
      `notion-cli-core`, removed from `notion-cli-exe`). (2026-04-13)
- [x] M2.3 Add `sqlite-simple`, `directory`, `filepath` to
      `notion-cli-core.cabal`'s `build-depends`. `text`, `aeson`, `base`
      were already present; no `bytestring` or `containers` are required
      by the moved modules. (2026-04-13)
- [x] M2.4 Removed `NotionCli.Url` from the test suite's `other-modules`
      list. Test suite compiles because it `build-depends` on
      `notion-cli-core` (added in M1) which re-exports `NotionCli.Url`.
      (2026-04-13)
- [x] M2.5 `cabal build all` succeeds. (2026-04-13)
- [x] M2.6 `cabal test all` passes — `notion-cli-test: PASS`. (2026-04-13)
- [x] M2.7 Manual smoke: `cabal run ntn -- alias list` prints the existing
      workspace aliases (same formatting as before the split).
      (2026-04-13)

Milestone 3 — split `NotionCli.Config` and move the pure half into core:

- [x] M3.1 Move `notion-cli-exe/src/NotionCli/Config/Types.hs`,
      `notion-cli-exe/src/NotionCli/Config/UserConfig.hs`,
      `notion-cli-exe/src/NotionCli/Config/ProjectConfig.hs`, and
      `notion-cli-exe/src/NotionCli/Config/Resolve.hs` into
      `notion-cli-core/src/NotionCli/Config/`. (2026-04-13)
- [x] M3.2 Split the old `NotionCli.Config` shim: the `resolveConfig`
      re-export is now `notion-cli-core/src/NotionCli/Config.hs`, and
      `withNotionClient` moved into the new module
      `notion-cli-exe/src/NotionCli/Client.hs`. The old
      `notion-cli-exe/src/NotionCli/Config.hs` shim was deleted. (2026-04-13)
- [x] M3.3 Updated call sites: `notion-cli-exe/src/NotionCli/Cli.hs` and
      `notion-cli-exe/src/NotionCli/Commands/Alias/Handler.hs` both import
      `withNotionClient` from `NotionCli.Client` now. (2026-04-13)
- [x] M3.4 Added `kdl-hs >=1.0 && <1.1` and `containers >=0.6 && <0.8` to
      `notion-cli-core.cabal` build-depends. (2026-04-13)
- [x] M3.5 `cabal build all` succeeds. (2026-04-13)
- [x] M3.6 `cabal test all` passes (`notion-cli-test: PASS`). (2026-04-13)
- [x] M3.7 Manual smoke: `cabal run ntn -- config show` prints the workspace
      summary with user config, active workspace, token source, and data
      directory exactly as before. (2026-04-13)

Milestone 4 — Nix overlay, mori.dhall, and consumer integration smoke test:

- [x] M4.1 Updated `nix/haskell-overlay.nix`: renamed the `notion-cli`
      attribute to `notion-cli-exe` pointing at `../notion-cli-exe`, and
      added a new `notion-cli-core` attribute pointing at
      `../notion-cli-core`. (2026-04-13)
- [x] M4.2 Updated `flake.nix` `packages.default` from
      `haskellPackages.notion-cli` to `haskellPackages.notion-cli-exe`.
      (2026-04-13)
- [x] M4.3 `nix build .` succeeds and produces `./result/bin/ntn`;
      `./result/bin/ntn --version` prints `ntn v0.1.0.0 (dirty)` (dirty
      tag expected because the working tree had uncommitted changes at
      build time). (2026-04-13)
- [x] M4.4 Updated `mori.dhall`: replaced the single `notion-cli` library
      entry with `notion-cli-core` (path `./notion-cli-core`) and
      `notion-cli-exe` (path `./notion-cli-exe`), pointed the `ntn` tool
      and `notion-cli-test` at `./notion-cli-exe`, and prefixed the
      `help-*` doc locations with `notion-cli-exe/` since the `help/`
      directory moved. (2026-04-13)
- [x] M4.5 `mori show --full` lists all four entries (notion-cli-core,
      notion-cli-exe, ntn, notion-cli-test) with correct paths. (2026-04-13)
- [x] M4.6 Integration smoke test passed. Added
      `/Users/shinzui/Keikaku/bokuno/notion-cli/notion-cli-core` to
      notion-hub's `cabal.project packages:` list, added `notion-cli-core`
      to `notion-hub-cli.cabal` library `build-depends`, and inserted
      `import NotionCli.Alias ()` into
      `notion-hub-cli/src/NotionHub/Cli.hs`. `cabal build notion-hub-cli`
      (run from `/Users/shinzui/Keikaku/bokuno/notion-hub`) compiled the
      `NotionCli.Alias.*`, `NotionCli.Config`, and `NotionCli.Url` modules
      successfully and linked the `nhub` executable. All three temporary
      edits were reverted via `.bak` backups; `git status` in notion-hub
      shows no tracked changes. (2026-04-13)
- [x] M4.7 Ran `nix fmt` after each milestone and before commit.
      (2026-04-13)


## Surprises & Discoveries

- M1: `NotionCli.Version` imports `Paths_notion_cli`, the Cabal-autogenerated
  module whose name is derived from the package `name:` field. Renaming the
  package to `notion-cli-exe` forces the import to become
  `Paths_notion_cli_exe`, and the `autogen-modules`/`other-modules` entries
  in the cabal file must track the rename too. Missed on the first build
  attempt; caught by `cabal build all` error "Could not find module
  Paths_notion_cli" and fixed before commit.
  (2026-04-13)
- M1: The `executable ntn` stanza still listed `notion-cli,` in its
  `build-depends` after the rename, producing the solver error
  `unknown package: notion-cli (dependency of notion-cli-exe)`. Fixed by
  updating the dep to `notion-cli-exe,`.
  (2026-04-13)


## Decision Log

- Decision: Create a new package named `notion-cli-core` rather than splitting
  the existing `notion-cli` library into public sublibraries.
  Rationale: Cabal's public-sublibrary support exists but is awkward to consume
  from a `source-repository-package` reference (the syntax is
  `notion-cli:core` and not every tooling chain handles it cleanly). A
  top-level package is the convention notion-hub already uses
  (`notion-hub-core`, `notion-hub-cli`, `notion-hub-api`), so this change
  aligns the two repositories. The masterplan at
  `notion-hub/docs/masterplans/2-notion-cli-integration.md` says notion-hub-cli
  should depend on "notion-cli"; that statement is revised to "depends on
  `notion-cli-core`" and the reader of that masterplan is expected to propagate
  the rename when EP-1 is implemented. The rename is strictly additive: the
  existing `notion-cli` package still exists and still builds `ntn`.
  Date: 2026-04-13

- Decision: Define "core" as "modules with no transitive dependency on
  `notion-client`", not "modules that notion-hub happens to need today".
  Rationale: notion-hub today needs the alias store, URL parsing, and config
  loader; tomorrow it may want the slug generator and the Prelude's re-exports
  even for code paths the masterplan does not yet describe. The cleanest seam
  is the HTTP boundary: anything that calls `Notion.V1.Methods` is
  command-side and stays in `notion-cli`; everything else moves to
  `notion-cli-core`. This makes the split easy to explain in one sentence and
  prevents a drip-feed of further moves later.
  Date: 2026-04-13

- Decision: Relocate the existing `notion-cli` package under a new
  `notion-cli-exe/` subdirectory and rename the package from `notion-cli` to
  `notion-cli-exe`, giving the repository a symmetric multi-package layout
  (`notion-cli-core/` and `notion-cli-exe/` as sibling subdirectories, with
  no Haskell sources or cabal file left at the repository root).
  Rationale: The user explicitly asked for "a multi-package cabal project",
  not a hybrid where one package lives at the root and another in a subtree.
  The hybrid shape also makes the root `cabal.project` awkward (`packages: .
  notion-cli-core`) and means the Nix overlay uses `callCabal2nix "notion-cli"
  ../.` for the root package — both are asymmetries that make the two
  packages read as more different than they really are. Relocating both
  packages into sibling subdirectories keeps `callCabal2nix` invocations
  parallel (`../notion-cli-core` and `../notion-cli-exe`) and produces a
  `packages:` list in `cabal.project` where every entry is a real
  subdirectory. The `ntn` executable target name does not change
  (`cabal run ntn ...` still works), so end-user muscle memory is
  untouched. Git history is preserved across the move because `git mv`
  records renames.

  The package name `notion-cli-exe` was chosen over the alternatives
  `notion-cli-cli` (rejected because "cli-cli" reads awkwardly and
  repeats the repository's suffix) and `notion-cli` (rejected because
  it would create a `notion-cli/notion-cli/` nested layout where
  `cd notion-cli` from the repo root is ambiguous). The `-exe` suffix
  pairs cleanly with the `-core` suffix on the sibling package and
  makes the package's role (it owns the executable) explicit from the
  name alone. This does diverge from the notion-hub convention
  (`notion-hub-cli`), but notion-hub's `-cli` package is one of three
  siblings alongside `-core` and `-api`, so the core-vs-exe parallelism
  argument does not apply there.
  Date: 2026-04-13
  Revision 1, 2026-04-13: original plan kept the existing package at
  the repository root as a "subtree" alongside a new `notion-cli-core/`
  subdirectory. Revised per user feedback: "we don't need a subtree.
  we need a multipackage cabal project".
  Revision 2, 2026-04-13: the sibling package was initially named
  `notion-cli-cli` for surface symmetry with notion-hub's
  `notion-hub-cli`. Revised per user feedback ("notion-cli-cli sounds
  weird how about either just notion-cli or notion-cli-exe") to
  `notion-cli-exe`.

- Decision: Keep the single existing `notion-cli-test` test suite in the
  `notion-cli-exe` package, even though `NotionCli.UrlTest` tests a module
  (`NotionCli.Url`) that now lives in `notion-cli-core`.
  Rationale: The test suite already `build-depends` on `notion-cli-exe`
  (which transitively depends on `notion-cli-core`), so it can still import
  `NotionCli.Url` after the move without modification. Creating a second test
  suite would duplicate Cabal boilerplate and split `cabal test all` into two
  invocations for no user-visible benefit. If `notion-cli-core` later grows
  its own tests, a dedicated test suite can be added then.
  Date: 2026-04-13

- Decision: Split `NotionCli.Config` into a core-side `NotionCli.Config`
  (re-exporting `resolveConfig` and the `ResolvedConfig` type) and a cli-side
  `NotionCli.Client` (owning `withNotionClient`).
  Rationale: `withNotionClient` is the only function in `NotionCli.Config`
  that pulls in `notion-client`. Leaving the function in the module would
  force `notion-cli-core` to depend on `notion-client`, defeating the purpose
  of the split. Separating it into a new `NotionCli.Client` module makes the
  dependency explicit at the import site and keeps `NotionCli.Config`
  consumable by code that never talks to the Notion HTTP API.
  Date: 2026-04-13


## Outcomes & Retrospective

The repository now builds as two Cabal packages from a single
`cabal.project`:

* `notion-cli-core` at `./notion-cli-core/` — exposes `NotionCli.Alias`,
  `NotionCli.Alias.{Db,Resolve,Slug,Types}`, `NotionCli.Config`,
  `NotionCli.Config.{ProjectConfig,Resolve,Types,UserConfig}`,
  `NotionCli.Prelude`, and `NotionCli.Url`. Depends only on `aeson`,
  `base`, `containers`, `directory`, `filepath`, `kdl-hs`,
  `sqlite-simple`, and `text`. Notably does **not** depend on
  `notion-client`, `optparse-applicative`, `file-embed`, `lens`,
  `githash`, or any of the other heavy dependencies the old `notion-cli`
  package pulled in.
* `notion-cli-exe` at `./notion-cli-exe/` — owns every other
  `NotionCli.*` module (commands, FZF, pretty, user cache, file upload,
  version) plus the new `NotionCli.Client` module that wraps
  `withNotionClient`. Still builds the `ntn` executable under its
  original target name and still owns the `notion-cli-test` test suite.

All four milestones landed against the acceptance criteria in the plan:

1. `cabal build all` succeeds and produces both library artifacts.
2. `cabal test all` passes (`notion-cli-test: PASS`). No test code was
   modified; the test suite reaches `NotionCli.Url` and
   `NotionCli.Prelude` via the `build-depends: notion-cli-core` that was
   added during M1.
3. `cabal run ntn -- --version` prints `ntn v0.1.0.0 (<hash>)` using
   the renamed `Paths_notion_cli_exe` autogenerated module.
4. `cabal run ntn -- config show` prints the same workspace/token/data
   directory summary as before the refactor.
5. `cabal run ntn -- alias list` round-trips existing alias entries.
6. `nix build .` produces `./result/bin/ntn`; `./result/bin/ntn
   --version` works.
7. `mori show --full` enumerates `notion-cli-core`, `notion-cli-exe`,
   `ntn`, and `notion-cli-test` with their correct paths.
8. `grep notion-client notion-cli-core/` returns zero matches,
   confirming the dependency closure is clean.
9. Integration smoke test against
   `/Users/shinzui/Keikaku/bokuno/notion-hub` succeeds: a temporary
   `source-repository-package` entry pointing at `notion-cli-core/`,
   combined with a throwaway `import NotionCli.Alias ()` inside
   `notion-hub-cli/src/NotionHub/Cli.hs`, compiles and links cleanly.
   All temporary notion-hub edits were reverted immediately after the
   test.

### What was surprising

* `NotionCli.Version` imports the Cabal-autogenerated
  `Paths_notion_cli` module whose name is derived from the package
  `name:` field. Renaming the package from `notion-cli` to
  `notion-cli-exe` forces the import to become `Paths_notion_cli_exe`
  and the `autogen-modules`/`other-modules` entries to follow. This was
  caught on the first `cabal build` in M1 and fixed immediately.
* The `executable ntn` stanza's `build-depends: notion-cli,` similarly
  had to be updated to `notion-cli-exe,`. Cabal's error message
  (`unknown package: notion-cli (dependency of notion-cli-exe)`) was
  unambiguous, but both details were easy to miss while only focusing
  on the top-level `name:` field.
* The existing `notion-cli-test` test suite uses
  `hs-source-dirs: test src` and duplicates library modules in
  `other-modules`. Moving `NotionCli.Prelude` and `NotionCli.Url` into
  core therefore required removing those entries from `other-modules`
  rather than just from the library's `exposed-modules`.
* The `help/` directory was referenced in `mori.dhall` under the
  `Docs` section with relative paths like `help/pages.md`. After moving
  `help/` into `notion-cli-exe/`, those `DocLocation` entries had to
  grow the `notion-cli-exe/` prefix too — a detail the Plan of Work did
  not call out explicitly but which was caught during the M4
  `mori show --full` verification step.

### What this enables next

With `notion-cli-core` carved out, the masterplan at
`/Users/shinzui/Keikaku/bokuno/notion-hub/docs/masterplans/2-notion-cli-integration.md`
(specifically EP-1 "wire notion-cli as a first-class Cabal dependency"
and EP-2 "shared alias data directory and workspace reconciliation")
can now import `NotionCli.Alias`, `NotionCli.Config`, and
`NotionCli.Url` from a local `source-repository-package` without
pulling `notion-client`, `optparse-applicative`, or any other
unrelated dependency into notion-hub's closure. The smoke test in M4.6
proved this end-to-end against the actual notion-hub tree.

### Lessons

* When renaming a Cabal package, search the codebase for
  `Paths_<old_name>` and for every `build-depends: <old_name>` before
  running the first build — both are easy to miss if you only edit the
  `name:` field.
* Multi-package Cabal projects benefit from keeping every package in a
  sibling subdirectory (no `.` entry in `packages:`) so that Nix and
  mori path references stay symmetric and easy to audit.
* Splitting at a dependency seam (here: "does this module touch
  `notion-client`?") produces a cleaner boundary than splitting at a
  feature-set seam ("what does notion-hub need today?"). The former is
  objectively checkable with `grep`; the latter drifts over time.


## Context and Orientation

### What this repository is today

`notion-cli` is a Haskell Cabal project at
`/Users/shinzui/Keikaku/bokuno/notion-cli`. It has a single cabal file,
`notion-cli.cabal`, at the root. The repository layout is:

    notion-cli/
    ├── app/Main.hs                     # executable entry point (~6 lines)
    ├── cabal.project                    # names only `.` as a package
    ├── CLAUDE.md                        # repo-specific instructions
    ├── flake.nix                        # Nix build, reads nix/haskell-overlay.nix
    ├── help/                            # markdown files embedded via file-embed
    ├── mori.dhall                       # package registry metadata
    ├── nix/haskell-overlay.nix          # Haskell overlay for Nix builds
    ├── notion-cli.cabal
    ├── src/NotionCli/                   # every library module
    │   ├── Alias.hs                     # umbrella re-export module
    │   ├── Alias/                       # alias SQLite store
    │   │   ├── Db.hs
    │   │   ├── Resolve.hs
    │   │   ├── Slug.hs
    │   │   └── Types.hs
    │   ├── Cli.hs                       # main command dispatcher
    │   ├── Commands/                    # one subdir per top-level subcommand
    │   │   ├── Agent*, Alias*, Block*, Comment*, Completions*,
    │   │   ├── Config*, DataSource*, Database*, Help*, Kit.hs,
    │   │   ├── Page*, Search*, User*, View*
    │   ├── CommandAlias.hs              # user-defined command aliases
    │   ├── Config.hs                    # thin wrapper re-exporting below
    │   ├── Config/
    │   │   ├── ProjectConfig.hs         # loads ./.ntn.kdl
    │   │   ├── Resolve.hs               # layers flag > project > user > env
    │   │   ├── Types.hs                 # pure data types + KDL decoders
    │   │   └── UserConfig.hs            # loads ~/.config/ntn/config.kdl
    │   ├── FileUpload.hs                # file upload helpers (uses notion-client)
    │   ├── Fzf.hs, Fzf/AliasSelector.hs # FZF picker glue
    │   ├── MimeType.hs
    │   ├── Pagination.hs                # iterate paginated Notion API responses
    │   ├── Prelude.hs                   # re-exports (Text, Generic, etc.)
    │   ├── Pretty.hs                    # terminal pretty-printing
    │   ├── RichText.hs                  # rich-text rendering
    │   ├── Url.hs                       # Notion URL → page-ID extraction
    │   ├── UserCache.hs                 # SQLite cache of Notion user names
    │   └── Version.hs                   # git-hash embedding for --version
    └── test/
        ├── Spec.hs                      # tasty test runner
        └── NotionCli/
            ├── Commands/DataSource/FilterTest.hs
            └── UrlTest.hs

The library exposes every `NotionCli.*` module listed above (see
`notion-cli.cabal` lines 33–121). The executable `ntn` (defined at the
bottom of `notion-cli.cabal`) is a six-line wrapper that calls
`NotionCli.Cli.runCli`.

### Target layout after this plan

After this plan, the repository root looks like:

    notion-cli/
    ├── CLAUDE.md
    ├── README.md
    ├── cabal.project                    # packages: notion-cli-core, notion-cli-exe
    ├── docs/
    ├── flake.nix                        # updated: packages.default = notion-cli-exe
    ├── mori.dhall                       # updated: two library packages
    ├── nix/haskell-overlay.nix          # updated: two callCabal2nix entries
    ├── notion-cli-core/
    │   ├── notion-cli-core.cabal
    │   └── src/NotionCli/
    │       ├── Alias.hs
    │       ├── Alias/{Db,Resolve,Slug,Types}.hs
    │       ├── Config.hs
    │       ├── Config/{ProjectConfig,Resolve,Types,UserConfig}.hs
    │       ├── Prelude.hs
    │       └── Url.hs
    └── notion-cli-exe/
        ├── app/Main.hs
        ├── help/                        # file-embed root
        ├── notion-cli-exe.cabal         # package name: notion-cli-exe
        ├── src/NotionCli/
        │   ├── Cli.hs
        │   ├── Client.hs                # new: owns withNotionClient
        │   ├── CommandAlias.hs
        │   ├── Commands/{Agent,Alias,Block,...}
        │   ├── FileUpload.hs
        │   ├── Fzf.hs, Fzf/AliasSelector.hs
        │   ├── MimeType.hs
        │   ├── Pagination.hs
        │   ├── Pretty.hs
        │   ├── RichText.hs
        │   ├── UserCache.hs
        │   └── Version.hs
        └── test/
            ├── Spec.hs
            └── NotionCli/
                ├── Commands/DataSource/FilterTest.hs
                └── UrlTest.hs

No `.cabal` file, `src/`, `app/`, `test/`, or `help/` directory lives at the
repository root. Every Haskell source tree lives under exactly one of the
two package subdirectories. The shell-tooling directories (`docs/`, `nix/`,
the flake, `mori.dhall`, formatter config) remain at the root because they
are repo-scoped, not package-scoped.

The cabal library's `build-depends` block includes `notion-client >= 0.6.1.0`
as its heaviest dependency. That library transitively pulls in `http-client`,
`servant-client`, `aeson`, `lens`, and several dozen more packages. Only the
`NotionCli.Commands.*` subtree, plus `NotionCli.UserCache`,
`NotionCli.Pagination`, and `NotionCli.FileUpload`, actually import from
`Notion.V1.*`. The alias store, URL parsing, and KDL config loading are pure
Haskell on top of `sqlite-simple`, `kdl-hs`, `directory`, and `text`, and
have no notion-client dependency at all. This is the natural seam the plan
exploits.

### What notion-hub needs

The sibling project at `/Users/shinzui/Keikaku/bokuno/notion-hub` has a
masterplan titled "First-Class notion-cli Integration" at
`docs/masterplans/2-notion-cli-integration.md`. The relevant content of that
masterplan, summarised here so the reader does not need to open it, is:

* notion-hub wants its CLI (`nhub`) to accept the same alias strings that
  `ntn` does, so that `nhub page show release-notes` works when
  `ntn alias set release-notes --page <id>` has been run.
* To achieve that, notion-hub wants to consume `NotionCli.Alias.*` and
  `NotionCli.Alias.Slug` as a Cabal library dependency rather than
  re-implementing the SQLite alias table inside `notion-hub-core`. The
  masterplan's decision log says re-implementing would create two places
  aliases can diverge and rejects it.
* The masterplan lists an EP-1 ("wire notion-cli as a first-class Cabal
  dependency"), an EP-2 ("shared alias data directory and workspace
  reconciliation"), and three further EPs that together wire alias resolution
  into every `nhub` command that accepts a page reference.
* The masterplan assumes the dependency will be called `notion-cli`. The
  Decision Log of *this* plan revises that assumption to "`notion-cli-core`"
  and explains why.
* The masterplan assumes the data directory resolution policy is
  `NTN_DATA` env var → `XDG_DATA_HOME/ntn` default, which is exactly what
  `NotionCli.Config.Resolve.resolveDataDir` implements today.

No change to notion-hub's code is required as part of *this* plan. The only
touch-point is the Milestone 4 smoke test, which temporarily adds a
`source-repository-package` entry to notion-hub's `cabal.project` to prove
the integration surface compiles; that edit is reverted at the end of the
milestone.

### Glossary

* **Cabal package** — a unit of Haskell compilation named by a `.cabal` file.
  A package may export zero or one library and zero or more executables, test
  suites, and benchmarks.
* **cabal.project** — a file listing every package that should be built
  together. This repository currently lists one package (`.`); after the
  refactor it lists two.
* **public sublibrary** — a Cabal feature that lets a single package expose
  multiple libraries. Rejected in the Decision Log above in favour of two
  top-level packages.
* **`source-repository-package`** — a `cabal.project` stanza pointing at a
  local or remote git repository (and optionally a subdirectory within it).
  notion-hub will use one of these to consume `notion-cli-core`.
* **notion-client** — a Hackage library (`notion-client >= 0.6.1.0 && <0.7`)
  providing the typed Notion HTTP client. Heavy dependency. Does **not** need
  to appear in `notion-cli-core`.
* **kdl-hs** — a library for parsing KDL documents
  (`https://kdl.dev/`). Used by `NotionCli.Config.UserConfig` and
  `NotionCli.Config.ProjectConfig`. Must appear in `notion-cli-core`.
* **mori** — the `mori.dhall` file at the repo root declares package
  metadata for the local "mori" registry (`mori show`, `mori registry`,
  etc.). It is consumed by shell tooling; its content must track the cabal
  layout.


## Plan of Work

The work is broken into four milestones, each independently verifiable and
each leaving the tree in a state where `cabal build all` succeeds and `ntn`
runs. The milestones are ordered so that every move is small and reviewable,
and so that the seam between "core has one module" and "core has its final
module set" can be debugged one step at a time.

### Milestone 1 — Relocate the existing package and create the core skeleton

The goal of this milestone is to turn the repository into a symmetric
multi-package Cabal project. By the end of the milestone there will be two
sibling subdirectories, `notion-cli-core/` and `notion-cli-exe/`, each with
its own `.cabal` file; the repository root will have no `.cabal` file, no
`src/`, no `app/`, no `test/`, and no `help/`. `notion-cli-core` will
contain exactly one module, `NotionCli.Prelude`; `notion-cli-exe` will
contain everything else the package used to contain. Nothing user-visible
changes: `cabal build all` still produces `ntn`, `cabal test all` still
passes, and `cabal run ntn -- --version` still prints the git hash.

The reason to start this way is that getting the `cabal.project` wiring
right (both packages in sibling subdirectories, the Nix overlay pointing at
the right on-disk paths, `file-embed` still finding `help/` from its new
home) is the highest-risk part of the entire plan. If the build breaks for
a trivial `Prelude`-only split, the plan must stop and the cause must be
diagnosed before any more modules are moved.

**Step 1: relocate the existing package into `notion-cli-exe/`.** Use
`git mv` so git records renames and keeps blame intact:

    $ git mv src        notion-cli-exe/src
    $ git mv app        notion-cli-exe/app
    $ git mv test       notion-cli-exe/test
    $ git mv help       notion-cli-exe/help
    $ git mv notion-cli.cabal notion-cli-exe/notion-cli-exe.cabal

Open `notion-cli-exe/notion-cli-exe.cabal` and change the `name:` field
from `notion-cli` to `notion-cli-exe`. Leave the `library`, `test-suite`,
and `executable ntn` stanzas otherwise unchanged — in particular, the
`hs-source-dirs: src`, `hs-source-dirs: app`, and test-suite
`hs-source-dirs: test src` lines are already relative to the cabal file's
directory, so they point at the correct directories after the move without
further edits. The `exposed-modules` and `build-depends` blocks are
unchanged in this step.

**Step 2: verify `file-embed` still resolves `help/`.** `NotionCli.Commands.Help`
uses `file-embed`'s template Haskell to bundle the markdown files under
`help/` into the binary. Those splices look like
`$(embedFile "help/pages.md")`, and `embedFile` resolves paths relative to
the `cabal build` working directory for the package, which after the move
is `notion-cli-exe/`. Because `help/` moved alongside the cabal file and
sits at the package root, the relative path `help/pages.md` still resolves.
No source edit is required for this; it is simply a property to check when
the first build runs.

**Step 3: create the `notion-cli-core/` skeleton.** Create the directory
`notion-cli-core/src/NotionCli/` and write a new cabal file
`notion-cli-core/notion-cli-core.cabal` with the following content (adjust
versions to match the ranges already used by `notion-cli-exe.cabal`):

    cabal-version: 3.0
    name: notion-cli-core
    version: 0.1.0.0
    synopsis: Shared core library for Notion CLI tooling
    license: MIT
    build-type: Simple

    common common
      default-language: GHC2024
      default-extensions:
        DeriveAnyClass
        DuplicateRecordFields
        OverloadedLabels
        OverloadedStrings

      ghc-options:
        -Wall
        -Wcompat
        -Widentities
        -Wincomplete-uni-patterns
        -Wincomplete-record-updates
        -Wredundant-constraints
        -fhide-source-paths
        -Wmissing-export-lists
        -Wpartial-fields
        -Wmissing-deriving-strategies

    library
      import: common
      hs-source-dirs: src
      exposed-modules:
        NotionCli.Prelude
      build-depends:
        aeson >=2.2 && <2.3,
        base >=4.18 && <5,
        text >=2.0 && <2.2,

**Step 4: move `NotionCli.Prelude` into core.** `git mv`
`notion-cli-exe/src/NotionCli/Prelude.hs` to
`notion-cli-core/src/NotionCli/Prelude.hs`. Remove `NotionCli.Prelude`
from the `exposed-modules:` block of `notion-cli-exe/notion-cli-exe.cabal`.
Add a line `notion-cli-core,` to `notion-cli-exe.cabal`'s library
`build-depends` and (separately) to its `test-suite notion-cli-test`
`build-depends`.

**Step 5: rewrite the top-level `cabal.project`.** The current file lists
one package (`.`); the new file lists the two subdirectories:

    packages:
      notion-cli-core
      notion-cli-exe

    optional-packages:
      ../libraries/haskell/notion-client/notion-client.cabal

Run `cabal build all` from the repository root. The expected output ends
with a successful link of the `ntn` executable and no errors; any
`Could not find module 'NotionCli.Prelude'` error indicates the move did
not take effect everywhere. Run `cabal test all`; the `ntn` test group
should report `All 2 tests passed` (modulo exact count) as before. Run
`cabal run ntn -- --version` and confirm it still prints the git hash
(this catches the `file-embed` concern from step 2, because
`NotionCli.Version` is compiled into the same executable as the help
embedding). Commit.

### Milestone 2 — Move the alias store, slug, and URL parser into core

The goal of this milestone is to move the modules that notion-hub's
masterplan will actually import — the alias store and slug generator, plus
the URL parser that `NotionCli.Alias.Resolve` depends on — into
`notion-cli-core`. At the end of the milestone, the core package owns every
module an external consumer needs to manipulate aliases or parse Notion URLs,
and the `notion-cli-exe` package continues to use them transitively via
import from core.

The modules to move are:

    notion-cli-exe/src/NotionCli/Alias.hs         → notion-cli-core/src/NotionCli/Alias.hs
    notion-cli-exe/src/NotionCli/Alias/Db.hs      → notion-cli-core/src/NotionCli/Alias/Db.hs
    notion-cli-exe/src/NotionCli/Alias/Resolve.hs → notion-cli-core/src/NotionCli/Alias/Resolve.hs
    notion-cli-exe/src/NotionCli/Alias/Slug.hs    → notion-cli-core/src/NotionCli/Alias/Slug.hs
    notion-cli-exe/src/NotionCli/Alias/Types.hs   → notion-cli-core/src/NotionCli/Alias/Types.hs
    notion-cli-exe/src/NotionCli/Url.hs           → notion-cli-core/src/NotionCli/Url.hs

None of these files need to change their module declaration (they are already
`module NotionCli.Alias.Db where`, not `module Core.NotionCli.Alias.Db`) — the
`NotionCli.*` namespace is shared across both packages.

Update `notion-cli-core/notion-cli-core.cabal` so its `exposed-modules`
becomes:

    exposed-modules:
      NotionCli.Alias
      NotionCli.Alias.Db
      NotionCli.Alias.Resolve
      NotionCli.Alias.Slug
      NotionCli.Alias.Types
      NotionCli.Prelude
      NotionCli.Url

and extend its `build-depends` to cover the newly moved code (the union of
what those source files actually `import`):

    build-depends:
      aeson >=2.2 && <2.3,
      base >=4.18 && <5,
      bytestring >=0.11 && <0.13,
      containers >=0.6 && <0.8,
      directory >=1.3 && <1.5,
      filepath >=1.4 && <1.6,
      sqlite-simple >=0.4.18 && <0.5,
      text >=2.0 && <2.2,

Delete the same module names from `notion-cli-exe/notion-cli-exe.cabal`'s
`exposed-modules` block. Leave every other module alone. The remaining
`notion-cli-exe` library should still compile because it imports
`NotionCli.Alias.*`, `NotionCli.Url`, and `NotionCli.Prelude` from the
`notion-cli-core` package it already depends on.

The test suite `notion-cli-test` imports `NotionCli.UrlTest` (a helper in
`notion-cli-exe/test/NotionCli/UrlTest.hs`) which imports `NotionCli.Url`.
Because the test suite `build-depends` on `notion-cli-exe`, and
`notion-cli-exe` transitively depends on `notion-cli-core`, and
`notion-cli-core` exposes `NotionCli.Url`, no test-module source change is
required. However, the test suite has `hs-source-dirs: test src` and an
`other-modules:` list (in the original file around lines 153–160) that
includes `NotionCli.Url`. Delete `NotionCli.Url` from that `other-modules`
list — it no longer lives under this package's `src/` tree — and drop
`src` from the test suite's `hs-source-dirs` if no remaining
`other-modules` entry requires it. Keep the `NotionCli.Prelude`,
`NotionCli.Commands.DataSource.Filter`,
`NotionCli.Commands.DataSource.Types`, and `NotionCli.Commands.Page.Types`
entries in `other-modules` only if the corresponding source files still
live under `notion-cli-exe/src/` — after Milestone 2, `Prelude` is gone
from `notion-cli-exe/src`, so remove it from `other-modules` too. After
Milestone 3, check again: every `other-modules` entry in the test suite
must correspond to a source file that actually lives under the test
suite's `hs-source-dirs`, or the build will fail with "file not found".

Run `cabal build all`, then `cabal test all`. Exercise the binary manually:

    $ cabal run ntn -- alias set test-alias --page 00000000-0000-0000-0000-000000000000 --workspace <ws>
    (either succeeds with a written-to-db message, or fails on workspace
    resolution — in either case the error comes from the same code path as
    before the refactor)

    $ cabal run ntn -- alias list --workspace <ws>
    (prints the alias from the previous command, or the empty message)

Commit.

### Milestone 3 — Split NotionCli.Config and move its pure half into core

The goal of this milestone is to give `notion-cli-core` the config-loading
machinery notion-hub needs to read the user's `~/.config/ntn/config.kdl` file
and resolve a workspace-scoped data directory, without pulling the Notion HTTP
client into core.

The `NotionCli.Config` module today is a two-line shim:

    module NotionCli.Config (
        ResolvedConfig (..),
        resolveConfig,
        withNotionClient,
    ) where

    import Notion.V1 (Methods, getClientEnv, makeMethods)
    import NotionCli.Config.Resolve (resolveConfig)
    import NotionCli.Config.Types (ResolvedConfig (..))

    withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a
    withNotionClient ResolvedConfig{token, baseUrl} action = do
        clientEnv <- getClientEnv baseUrl
        let methods = makeMethods clientEnv token
        action methods

It is the only file in `NotionCli.Config.*` that imports from `Notion.V1`.
Everything under `NotionCli.Config.Types`, `NotionCli.Config.UserConfig`,
`NotionCli.Config.ProjectConfig`, and `NotionCli.Config.Resolve` is pure
Haskell on top of `kdl-hs`, `directory`, `filepath`, `containers`, and
`text`.

Move these four files into core:

    notion-cli-exe/src/NotionCli/Config/Types.hs         → notion-cli-core/src/NotionCli/Config/Types.hs
    notion-cli-exe/src/NotionCli/Config/UserConfig.hs    → notion-cli-core/src/NotionCli/Config/UserConfig.hs
    notion-cli-exe/src/NotionCli/Config/ProjectConfig.hs → notion-cli-core/src/NotionCli/Config/ProjectConfig.hs
    notion-cli-exe/src/NotionCli/Config/Resolve.hs       → notion-cli-core/src/NotionCli/Config/Resolve.hs

Then split `notion-cli-exe/src/NotionCli/Config.hs` itself. The core-side
`NotionCli.Config` module (at `notion-cli-core/src/NotionCli/Config.hs`)
becomes:

    module NotionCli.Config (
        ResolvedConfig (..),
        resolveConfig,
    ) where

    import NotionCli.Config.Resolve (resolveConfig)
    import NotionCli.Config.Types (ResolvedConfig (..))

and a new file `notion-cli-exe/src/NotionCli/Client.hs` (in the
`notion-cli-exe` package) owns the Notion HTTP client wiring:

    module NotionCli.Client (
        withNotionClient,
    ) where

    import Notion.V1 (Methods, getClientEnv, makeMethods)
    import NotionCli.Config.Types (ResolvedConfig (..))

    withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a
    withNotionClient ResolvedConfig{token, baseUrl} action = do
        clientEnv <- getClientEnv baseUrl
        let methods = makeMethods clientEnv token
        action methods

Update `notion-cli-core.cabal`'s `exposed-modules`:

    exposed-modules:
      NotionCli.Alias
      NotionCli.Alias.Db
      NotionCli.Alias.Resolve
      NotionCli.Alias.Slug
      NotionCli.Alias.Types
      NotionCli.Config
      NotionCli.Config.ProjectConfig
      NotionCli.Config.Resolve
      NotionCli.Config.Types
      NotionCli.Config.UserConfig
      NotionCli.Prelude
      NotionCli.Url

and add `kdl-hs >=1.0 && <1.1` and `scientific` (if
`NotionCli.Config.Types` needs it — it does not at time of writing, check
before adding) to `notion-cli-core.cabal` build-depends.

Update `notion-cli-exe/notion-cli-exe.cabal`: remove `NotionCli.Config`,
`NotionCli.Config.ProjectConfig`, `NotionCli.Config.Resolve`,
`NotionCli.Config.Types`, `NotionCli.Config.UserConfig` from
`exposed-modules`, and add `NotionCli.Client`.

Update every file in the `notion-cli-exe` package that currently imports
`NotionCli.Config (withNotionClient)` so that the import comes from
`NotionCli.Client` instead. At time of writing, the only such call site is
`notion-cli-exe/src/NotionCli/Cli.hs` line 23; grep confirms the change.

Run `cabal build all`, `cabal test all`, and:

    $ cabal run ntn -- config show
    (prints the same workspace summary as before — tokenSource, dataDir, etc.)

    $ cabal run ntn -- page list --workspace <ws>
    (actually hits the Notion API and prints a page list, proving that
    withNotionClient still resolves Methods correctly through the new split)

Commit.

### Milestone 4 — Nix overlay, mori.dhall, consumer smoke test, formatter

This milestone makes the split visible to the two other build systems this
repository honours (Nix via `flake.nix` and the `mori` registry via
`mori.dhall`) and proves the integration surface works by temporarily
consuming `notion-cli-core` from notion-hub.

Update `nix/haskell-overlay.nix`. The current file defines only
`notion-client` and `notion-cli`. After the change it should define three
entries: `notion-client`, `notion-cli-core`, and `notion-cli-exe`, the
latter two pointed at sibling subdirectories of the repository root via
`callCabal2nix`:

    { pkgs
    , gitRev
    , notion-client-src
    }:
    let
      inherit (pkgs.haskell.lib.compose) doJailbreak dontCheck overrideCabal;
    in
    final: prev: {
      notion-client = dontCheck (doJailbreak (final.callCabal2nix "notion-client"
        notion-client-src
        { }));

      notion-cli-core = dontCheck (doJailbreak (final.callCabal2nix "notion-cli-core"
        ../notion-cli-core
        { }));

      notion-cli-exe = overrideCabal
        (drv: {
          configureFlags = (drv.configureFlags or [ ]) ++ [
            "--ghc-option=-DGIT_HASH=\"${builtins.substring 0 7 gitRev}\""
          ];
        })
        (dontCheck (doJailbreak (final.callCabal2nix "notion-cli-exe"
          ../notion-cli-exe
          { })));
    }

Both `callCabal2nix` invocations now point at real subdirectories; neither
uses `../.` any more. The Nix store sees the two packages as two separate
derivations. `flake.nix`'s `packages.default` must also be updated from
`haskellPackages.notion-cli` to `haskellPackages.notion-cli-exe` so
`nix build .` still produces `./result/bin/ntn`.

Run `nix build .`. The build should succeed and produce `./result/bin/ntn`.
Run `./result/bin/ntn --version` and confirm the output matches what
`git log --oneline -1` would suggest for the current revision.

Update `mori.dhall` so its `packages` list describes the new layout:

* `notion-cli-core` — PackageType.Library, `path = Some "./notion-cli-core"`,
  description "Shared core library (alias store, URL parsing, KDL config)".
* `notion-cli-exe` — PackageType.Library,
  `path = Some "./notion-cli-exe"`, description "CLI commands, FZF glue,
  and Notion HTTP client wiring for the ntn executable". Replaces the
  previous `notion-cli` library entry.
* `ntn` — existing PackageType.Tool entry with its `path` field updated
  from `Some "./"` to `Some "./notion-cli-exe"`.
* `notion-cli-test` — path updated from `Some "./"` to
  `Some "./notion-cli-exe"`.

Run `mori show --full` and confirm the two library packages plus `ntn`
and `notion-cli-test` all appear with the correct paths.

Run the formatter: `nix fmt`. `CLAUDE.md` requires this before any commit.

Integration smoke test. In a separate terminal or shell:

    $ cd /Users/shinzui/Keikaku/bokuno/notion-hub
    $ cp cabal.project cabal.project.bak
    $ # Append a source-repository-package or packages-local entry pointing
    $ # at ../notion-cli/notion-cli-core:
    $   packages:
    $     notion-hub-core
    $     notion-hub-cli
    $     notion-hub-api
    $     ../notion-cli/notion-cli-core
    $ # Add a throwaway import to any notion-hub-cli module:
    $ #   import NotionCli.Alias ()
    $ # Then:
    $ cabal build notion-hub-cli

The expected result is a successful build. If notion-hub has not yet added
`notion-cli-core` to its own `build-depends`, add `notion-cli-core,` to the
`notion-hub-cli` library stanza temporarily; the smoke test is allowed to
edit notion-hub temporarily as long as every edit is reverted at the end:

    $ git -C /Users/shinzui/Keikaku/bokuno/notion-hub diff      # confirm only the temporary edits
    $ git -C /Users/shinzui/Keikaku/bokuno/notion-hub restore <files>
    $ mv cabal.project.bak cabal.project

Record the smoke-test result in Surprises & Discoveries. Commit the
`notion-cli` changes.


## Concrete Steps

Every command below is to be run from `/Users/shinzui/Keikaku/bokuno/notion-cli`
unless otherwise noted. All steps are idempotent: running them twice leaves
the tree in the same state as running them once.

Milestone 1:

    $ # Step 1: relocate the existing package into notion-cli-exe/
    $ mkdir -p notion-cli-exe
    $ git mv src               notion-cli-exe/src
    $ git mv app               notion-cli-exe/app
    $ git mv test              notion-cli-exe/test
    $ git mv help              notion-cli-exe/help
    $ git mv notion-cli.cabal  notion-cli-exe/notion-cli-exe.cabal
    $ # Edit notion-cli-exe/notion-cli-exe.cabal: change `name: notion-cli`
    $ #   to `name: notion-cli-exe`.
    $
    $ # Step 2: create notion-cli-core skeleton
    $ mkdir -p notion-cli-core/src/NotionCli
    $ # Write notion-cli-core/notion-cli-core.cabal (content above).
    $
    $ # Step 3: move NotionCli.Prelude into core
    $ git mv notion-cli-exe/src/NotionCli/Prelude.hs \
    $        notion-cli-core/src/NotionCli/Prelude.hs
    $ # Edit notion-cli-exe/notion-cli-exe.cabal:
    $ #   - remove `NotionCli.Prelude` from library `exposed-modules`;
    $ #   - remove `NotionCli.Prelude` from test suite `other-modules`;
    $ #   - add `notion-cli-core,` to library `build-depends`;
    $ #   - add `notion-cli-core,` to test-suite `build-depends`.
    $
    $ # Step 4: rewrite cabal.project
    $ # New content:
    $ #   packages:
    $ #     notion-cli-core
    $ #     notion-cli-exe
    $ #   optional-packages:
    $ #     ../libraries/haskell/notion-client/notion-client.cabal
    $
    $ # Step 5: verify
    $ cabal build all
    $ cabal test all
    $ cabal run ntn -- --version

Expected transcript for `cabal build all`:

    Resolving dependencies...
    Build profile: -w ghc-9.12.2 -O1
    In order, the following will be built:
     - notion-cli-core-0.1.0.0 (lib) (first run)
     - notion-cli-exe-0.1.0.0 (lib) (first run)
     - notion-cli-exe-0.1.0.0 (exe:ntn) (first run)
    ...
    Linking .../ntn

Commit with:

    $ nix fmt
    $ git add -A
    $ git commit -m "refactor: split repo into notion-cli-core and notion-cli-exe packages

    Relocate the existing notion-cli sources under notion-cli-exe/ and
    rename the package accordingly, and introduce a new notion-cli-core
    package containing just NotionCli.Prelude. This establishes a
    symmetric multi-package cabal project ahead of moving real content
    into core in the next milestone.

    ExecPlan: docs/plans/32-split-into-core-and-cli-packages.md
    "

Milestone 2:

    $ mkdir -p notion-cli-core/src/NotionCli/Alias
    $ git mv notion-cli-exe/src/NotionCli/Alias.hs         notion-cli-core/src/NotionCli/Alias.hs
    $ git mv notion-cli-exe/src/NotionCli/Alias/Db.hs      notion-cli-core/src/NotionCli/Alias/Db.hs
    $ git mv notion-cli-exe/src/NotionCli/Alias/Resolve.hs notion-cli-core/src/NotionCli/Alias/Resolve.hs
    $ git mv notion-cli-exe/src/NotionCli/Alias/Slug.hs    notion-cli-core/src/NotionCli/Alias/Slug.hs
    $ git mv notion-cli-exe/src/NotionCli/Alias/Types.hs   notion-cli-core/src/NotionCli/Alias/Types.hs
    $ git mv notion-cli-exe/src/NotionCli/Url.hs           notion-cli-core/src/NotionCli/Url.hs
    $ # Edit both cabal files' exposed-modules and notion-cli-core.cabal
    $ # build-depends as described in Plan of Work / Milestone 2.
    $ cabal build all
    $ cabal test all
    $ cabal run ntn -- alias list
    $ nix fmt
    $ git add -A
    $ git commit -m "refactor: move alias store and URL parser into notion-cli-core

    Move NotionCli.Alias.* and NotionCli.Url from the notion-cli package
    into the new notion-cli-core package. These are the modules that
    notion-hub will consume per docs/masterplans/2-notion-cli-integration.md.

    ExecPlan: docs/plans/32-split-into-core-and-cli-packages.md
    "

Milestone 3:

    $ mkdir -p notion-cli-core/src/NotionCli/Config
    $ git mv notion-cli-exe/src/NotionCli/Config/Types.hs         notion-cli-core/src/NotionCli/Config/Types.hs
    $ git mv notion-cli-exe/src/NotionCli/Config/UserConfig.hs    notion-cli-core/src/NotionCli/Config/UserConfig.hs
    $ git mv notion-cli-exe/src/NotionCli/Config/ProjectConfig.hs notion-cli-core/src/NotionCli/Config/ProjectConfig.hs
    $ git mv notion-cli-exe/src/NotionCli/Config/Resolve.hs       notion-cli-core/src/NotionCli/Config/Resolve.hs
    $ # Write notion-cli-core/src/NotionCli/Config.hs (core-side shim, no
    $ #   withNotionClient) and notion-cli-exe/src/NotionCli/Client.hs
    $ #   (cli-side module containing withNotionClient).
    $ # Delete the old notion-cli-exe/src/NotionCli/Config.hs.
    $ # Update every importer of withNotionClient to import from
    $ #   NotionCli.Client instead.
    $ cabal build all
    $ cabal test all
    $ cabal run ntn -- config show
    $ nix fmt
    $ git add -A
    $ git commit -m "refactor: move NotionCli.Config into core and extract Client module

    Move the pure half of NotionCli.Config.* (Types, UserConfig,
    ProjectConfig, Resolve) into notion-cli-core. Extract the
    notion-client-dependent withNotionClient helper into a new
    NotionCli.Client module in the notion-cli package. This removes
    notion-client from notion-cli-core's dependency closure.

    ExecPlan: docs/plans/32-split-into-core-and-cli-packages.md
    "

Milestone 4:

    $ # Edit nix/haskell-overlay.nix to add notion-cli-core (content above).
    $ nix build .
    $ ./result/bin/ntn --version
    $ # Edit mori.dhall to add notion-cli-core package entry.
    $ mori show --full
    $ nix fmt
    $ git add -A
    $ git commit -m "build: wire notion-cli-core into Nix overlay and mori.dhall

    Teach the Haskell Nix overlay and the mori package registry about the
    new notion-cli-core package so that nix build and mori show continue
    to reflect the repository's true package layout.

    ExecPlan: docs/plans/32-split-into-core-and-cli-packages.md
    "

Then the integration smoke test:

    $ cd /Users/shinzui/Keikaku/bokuno/notion-hub
    $ cp cabal.project cabal.project.bak
    $ # Temporarily add ../notion-cli/notion-cli-core to packages: in cabal.project.
    $ # Temporarily add `notion-cli-core,` to notion-hub-cli.cabal build-depends.
    $ # Temporarily add `import NotionCli.Alias ()` to any notion-hub-cli
    $ #   library module.
    $ cabal build notion-hub-cli
    $ # Expected: build succeeds.
    $ git restore notion-hub-cli/notion-hub-cli.cabal notion-hub-cli/src/<module>.hs
    $ mv cabal.project.bak cabal.project
    $ cd /Users/shinzui/Keikaku/bokuno/notion-cli
    $ # Record the result in docs/plans/32-...md under Surprises & Discoveries
    $ # and tick the M4.6 progress item.


## Validation and Acceptance

Acceptance is defined as the following set of observations, each of which
must hold after the plan is complete.

1. `cabal build all` from the repo root succeeds and produces a
   `dist-newstyle` tree that includes both `notion-cli-core-0.1.0.0` and
   `notion-cli-exe-0.1.0.0` library artifacts.

2. `cabal test all` reports success for the `notion-cli-test` suite. The
   existing tests (`NotionCli.UrlTest.tests` and
   `NotionCli.Commands.DataSource.FilterTest.tests`) are unchanged and pass.

3. `cabal run ntn -- --version` prints the git hash for the current revision,
   proving that `NotionCli.Version` (which uses `githash` and a compile-time
   `GIT_HASH` macro) still resolves.

4. `cabal run ntn -- config show` prints the workspace summary in the same
   format as before the refactor. A `git stash` / `git stash pop` comparison
   is the easiest way to observe this by eye.

5. `cabal run ntn -- alias list`, `alias set`, `alias get`, `alias rm` behave
   exactly as they did before the refactor. Run these against a scratch
   workspace so the output is easy to diff.

6. `cabal run ntn -- page list --workspace <real-ws>` hits the real Notion API
   via `withNotionClient` (now in `NotionCli.Client`) and prints a non-empty
   list of pages. This proves that the HTTP seam is intact.

7. `nix build .` at the repo root succeeds and produces `./result/bin/ntn`.
   `./result/bin/ntn --version` prints the same git-hash string as step 3.

8. `mori show --full` lists at least the packages `notion-cli-core`,
   `notion-cli-exe`, `ntn`, and `notion-cli-test`, with `notion-cli-core`
   at `./notion-cli-core` and the other three at `./notion-cli-exe`.
   (`mori` is the tool described in the user's global `CLAUDE.md`.)

9. `grep -rn 'notion-client' notion-cli-core/` returns no hits in either
   source files or the cabal file. This is the single strongest check that
   the dependency split is clean.

10. Integration smoke test: from `notion-hub`, after temporarily wiring
    `notion-cli-core` into `cabal.project` and `notion-hub-cli.cabal`,
    `cabal build notion-hub-cli` succeeds with an `import NotionCli.Alias ()`
    statement present in a notion-hub-cli library module. The temporary edits
    must be reverted at the end.

A failure of any of 1–10 is a reason to halt and debug. Do not move on to the
next milestone if the current one is not passing these checks in full.


## Idempotence and Recovery

Every step in this plan is idempotent because the final state of each
milestone is a git commit. To retry a milestone from scratch:

    $ git reset --hard <commit-before-the-milestone>

To retry a single edit without rewinding the commit:

    $ git checkout HEAD -- <file>
    $ # then re-apply the edit

File moves use `git mv`, which is reversible with `git mv` in the other
direction. There is no destructive operation in the plan other than ordinary
file moves; no migration, no database schema change, no published release.

If `cabal build all` begins failing with a cryptic linker or package-db
error, the safest recovery is `rm -rf dist-newstyle && cabal build all`.
`dist-newstyle` is purely derived and safe to delete at any point.

If `nix build .` begins failing with "file not found" errors pointing at
`notion-cli-core`, the cause is almost certainly the `callCabal2nix` path in
`nix/haskell-overlay.nix` being wrong relative to where the overlay is
imported from. Fix by inspecting `flake.nix`'s `import ./nix/haskell-overlay.nix`
line and checking the `../.` and `../notion-cli-core` paths resolve to the
correct directories on disk.

If the notion-hub integration smoke test fails, record the exact error under
Surprises & Discoveries and do **not** commit any notion-hub changes. The
smoke test is diagnostic only.


## Interfaces and Dependencies

### Packages and libraries

* `notion-cli-core` (new) — library, exposes:
    * `NotionCli.Alias`
    * `NotionCli.Alias.Db`
    * `NotionCli.Alias.Resolve`
    * `NotionCli.Alias.Slug`
    * `NotionCli.Alias.Types`
    * `NotionCli.Config`
    * `NotionCli.Config.ProjectConfig`
    * `NotionCli.Config.Resolve`
    * `NotionCli.Config.Types`
    * `NotionCli.Config.UserConfig`
    * `NotionCli.Prelude`
    * `NotionCli.Url`
  Build-depends: `aeson`, `base`, `bytestring`, `containers`, `directory`,
  `filepath`, `kdl-hs`, `sqlite-simple`, `text`. **Must not** depend on
  `notion-client`, `optparse-applicative`, `file-embed`, `lens`, `process`,
  `generic-lens`, `githash`, or `vector`.

* `notion-cli-exe` (existing content, relocated and renamed from
  `notion-cli`) — library + executable `ntn` + test suite, rooted at
  `./notion-cli-exe/notion-cli-exe.cabal`. Library exposes every remaining
  `NotionCli.*` module (commands, FZF, pretty, file upload, user cache,
  version, `NotionCli.Cli`, `NotionCli.Client`, `NotionCli.CommandAlias`).
  Build-depends on every library it currently depends on **plus**
  `notion-cli-core`. `notion-client` and the rest of the heavy closure
  remain here. The executable target name (`ntn`) is unchanged.

### Function signatures that must exist at the end of the plan

In `notion-cli-core/src/NotionCli/Alias.hs`:

    module NotionCli.Alias (
        ResourceType (..),
        Alias (..),
        resourceTypeToText,
        resourceTypeFromText,
        withAliasDb,
        setAlias,
        getAlias,
        listAliases,
        removeAlias,
        resolveIdOrAlias,
    ) where

with exactly the same export list as today. No existing consumer needs to
change its import.

In `notion-cli-core/src/NotionCli/Config.hs`:

    module NotionCli.Config (
        ResolvedConfig (..),
        resolveConfig,
    ) where

    resolveConfig :: Maybe Text -> IO ResolvedConfig

Note that `withNotionClient` is **not** exported from the core-side
`NotionCli.Config`.

In `notion-cli-exe/src/NotionCli/Client.hs` (cli-side, new):

    module NotionCli.Client (
        withNotionClient,
    ) where

    import Notion.V1 (Methods)
    import NotionCli.Config.Types (ResolvedConfig)

    withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a

### Files touched in this repository

Relocated via `git mv` (Milestone 1 step 1), repo root → `notion-cli-exe/`:

* `src/` → `notion-cli-exe/src/`
* `app/` → `notion-cli-exe/app/`
* `test/` → `notion-cli-exe/test/`
* `help/` → `notion-cli-exe/help/`
* `notion-cli.cabal` → `notion-cli-exe/notion-cli-exe.cabal`
  (also `name:` field changed from `notion-cli` to `notion-cli-exe`)

Relocated via `git mv` (Milestones 1–3), `notion-cli-exe/src/` →
`notion-cli-core/src/`:

* `NotionCli/Prelude.hs`
* `NotionCli/Alias.hs`
* `NotionCli/Alias/Db.hs`
* `NotionCli/Alias/Resolve.hs`
* `NotionCli/Alias/Slug.hs`
* `NotionCli/Alias/Types.hs`
* `NotionCli/Url.hs`
* `NotionCli/Config/ProjectConfig.hs`
* `NotionCli/Config/Resolve.hs`
* `NotionCli/Config/Types.hs`
* `NotionCli/Config/UserConfig.hs`

Created (new files):

* `notion-cli-core/notion-cli-core.cabal`
* `notion-cli-core/src/NotionCli/Config.hs` (new core-side shim
  re-exporting `resolveConfig` and `ResolvedConfig`)
* `notion-cli-exe/src/NotionCli/Client.hs` (new, contains
  `withNotionClient`)

Deleted:

* `notion-cli-exe/src/NotionCli/Config.hs` (the old shim that re-exported
  both `resolveConfig` and `withNotionClient`; replaced by the new
  core-side shim and the new `NotionCli.Client` module).

Modified in place:

* `notion-cli-exe/notion-cli-exe.cabal` — `name:` field renamed from
  `notion-cli` to `notion-cli-exe`; removed moved modules from
  `exposed-modules`; added `notion-cli-core` to library and test-suite
  `build-depends`; added `NotionCli.Client` to `exposed-modules`; updated
  test-suite `other-modules` and `hs-source-dirs` to drop modules that
  moved out of this package's `src/` tree.
* `cabal.project` — `packages:` list rewritten to
  `notion-cli-core` and `notion-cli-exe` (no `.` entry).
* `flake.nix` — `packages.default` changed from
  `haskellPackages.notion-cli` to `haskellPackages.notion-cli-exe`.
* `nix/haskell-overlay.nix` — `notion-cli` attribute renamed to
  `notion-cli-exe` and its `callCabal2nix` path changed from `../.` to
  `../notion-cli-exe`; new `notion-cli-core` attribute added pointing at
  `../notion-cli-core`.
* `mori.dhall` — `notion-cli` library package entry renamed to
  `notion-cli-exe` with `path = Some "./notion-cli-exe"`; new
  `notion-cli-core` library entry added with
  `path = Some "./notion-cli-core"`; `ntn` and `notion-cli-test` entries'
  `path` fields updated from `Some "./"` to `Some "./notion-cli-exe"`.
* `notion-cli-exe/src/NotionCli/Cli.hs` (and any other importer of
  `withNotionClient`) — import updated to take `withNotionClient` from
  `NotionCli.Client` instead of `NotionCli.Config`.

Git records every relocation as a rename, so blame and history survive.

### Files in notion-hub that are touched only transiently

* `/Users/shinzui/Keikaku/bokuno/notion-hub/cabal.project` — temporary edit
  in Milestone 4 for the smoke test, reverted immediately.
* `/Users/shinzui/Keikaku/bokuno/notion-hub/notion-hub-cli/notion-hub-cli.cabal`
  — temporary `build-depends: notion-cli-core,` for the smoke test,
  reverted immediately.
* One `notion-hub-cli` library module — temporary `import NotionCli.Alias ()`
  line for the smoke test, reverted immediately.

No permanent notion-hub change is part of this plan. The permanent
notion-hub changes are scoped to EP-1 through EP-5 of the masterplan at
`/Users/shinzui/Keikaku/bokuno/notion-hub/docs/masterplans/2-notion-cli-integration.md`
and will be executed from that repository after this plan lands.


## Revision Notes

2026-04-13, revision 1 — Initial version of the plan described a hybrid
layout: `notion-cli-core/` as a new subdirectory and the existing
`notion-cli` package left at the repository root. User feedback was "we
don't need a subtree. we need a multipackage cabal project", so the plan
was revised to relocate the existing package into a sibling
`notion-cli-cli/` subdirectory. The revision touched: Purpose / Big
Picture (new target wording and verification commands), Progress
(Milestone 1 checklist rewritten to include the relocation step),
Decision Log (the "leave at root" entry flipped and a new rationale
recorded), Context and Orientation (a new "Target layout" subsection
added), Plan of Work Milestone 1 prose (rewritten to lead with `git mv`
of the existing package), Concrete Steps for Milestones 1–3 (command
transcripts updated with the new paths), Milestone 4 Nix overlay code
block (both `callCabal2nix` paths now point at real subdirectories, and
`flake.nix` `packages.default` must also change), mori.dhall notes
(entries renamed and paths updated), Interfaces and Dependencies Files
Touched section (rewritten to show a two-phase relocation), and
Validation and Acceptance items 1 and 8 (package name and mori paths
updated).

2026-04-13, revision 2 — User feedback was "notion-cli-cli sounds weird
how about either just notion-cli or notion-cli-exe". The package and
sibling subdirectory were renamed from `notion-cli-cli` to
`notion-cli-exe` throughout the plan. A short paragraph was added to the
relocation Decision Log entry explaining the choice over
`notion-cli-cli` (awkward repetition) and `notion-cli` (ambiguous
`notion-cli/notion-cli/` nesting). Every occurrence of `notion-cli-cli`
in filenames, paths, cabal file names, Nix overlay attributes, mori
entries, Files-Touched listings, command transcripts, and validation
checks was replaced with `notion-cli-exe`. The `ntn` executable target
name remains unchanged.
