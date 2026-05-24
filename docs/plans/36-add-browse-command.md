---
id: 36
slug: add-browse-command
title: "Add ntn browse command to open a Notion page in the browser"
kind: exec-plan
created_at: 2026-04-16T21:33:34Z
intention: "intention_01kpc20qm7enhbnr8cav2t5vnr"
---


# Add `ntn browse` command to open a Notion page in the browser

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, the CLI gains a new top-level subcommand `ntn browse` whose job is
to open a Notion page in the user's default web browser. A user can type

    ntn browse weekly

and, if they have an alias named `weekly` pointing to a page in the current workspace,
the corresponding Notion page opens — in the native Notion desktop app when it is
installed, and in the browser otherwise (the Notion app registers the `notion://`
URL scheme on install). They can also pass a raw page UUID or a Notion share URL:

    ntn browse 33299d8a-8dd8-8145-99ba-f6670eaf100d
    ntn browse https://www.notion.so/example/Weekly-33299d8a8dd8814599baf6670eaf100d

If the argument is omitted entirely, an interactive fzf menu appears listing every
page-kind alias in the current workspace; the user moves to a row, presses Enter, and
that page opens:

    ntn browse

This turns the terminal into a jump-launcher for the Notion UI. You can see the
feature working by creating a page alias with `ntn alias set <key> --page <uuid>`
and then running `ntn browse <key>`; the desktop app (or browser, when the app
is absent) opens at `notion://www.notion.so/<uuid-without-dashes>`.


## Progress

This section is the authoritative record of what has and has not been done. Keep it
in sync with reality at every stopping point.

- [x] Milestone 1 — Scaffolding and URL resolution (prints URL). 2026-04-16.
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Browse/Types.hs`.
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Browse/Parser.hs`.
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Browse/Handler.hs` (initial
          version: resolves page, prints URL to stdout).
    - [x] Create `notion-cli-exe/src/NotionCli/Commands/Browse.hs` (aggregator).
    - [x] Register the four new modules in `notion-cli-exe/notion-cli-exe.cabal`
          under `exposed-modules` (alphabetical).
    - [x] Wire `Browse` into `notion-cli-exe/src/NotionCli/Cli.hs`: `Browse`
          constructor added to `Command`, `command "browse"` added to
          `commandsParser`, and dispatched in `runCli` alongside `Agent`
          (pre-client tier). Unreachable arm added in `handleCommand`.
    - [x] Build and smoke-test: `cabal build all` clean; `cabal run -v0 ntn --
          browse 33299d8a-8dd8-8145-99ba-f6670eaf100d` prints the expected URL
          (the scheme was later changed from `https://` to `notion://` per
          user request; see Decision Log).
- [x] Milestone 2 — Open the URL in the browser. 2026-04-16.
    - [x] Added `openInBrowser :: Text -> IO ()` in `Browse/Handler.hs` dispatching
          on `System.Info.os` (`open` / `xdg-open` / `cmd /c start`).
    - [x] Replaced the URL print with the opener call.
    - [ ] Manual validation (`ntn browse <alias>` opens a browser tab) — left to
          the user; skipped during implementation to avoid popping unexpected
          tabs. Build is clean.
- [x] Milestone 3 — Help documentation. 2026-04-16.
    - [x] Created `notion-cli-exe/help/browse.md`.
    - [x] Registered `browseTopicContent` in `Help/Handler.hs` and added it to
          `helpTopics` between `aliases` and `command-aliases`.
    - [x] Added `help-browse` `DocRef` entry to `mori.dhall`.
    - [x] Verified `ntn help` lists `browse` and `ntn help browse` prints the
          content.
- [x] Milestone 4 — Unit test for URL construction. 2026-04-16.
    - [x] Extracted `buildPageUrl` from `Browse/Handler.hs` into a new pure
          module `NotionCli.Commands.Browse.Url` (see Surprises).
    - [x] Added `test/NotionCli/Commands/Browse/UrlTest.hs` with three cases.
    - [x] Registered `NotionCli.Commands.Browse.Url` and
          `NotionCli.Commands.Browse.UrlTest` in the test-suite
          `other-modules`; imported and included in `test/Spec.hs`.
    - [x] `cabal test notion-cli-test` reports 66/66 passing, including the
          three new `Browse.buildPageUrl` tests.
- [x] Run `nix fmt` and commit. 2026-04-16 (commit `f9ec4d3`).
- [x] Milestone 5 — Scope extension: databases. 2026-04-16.
    - [x] Added `resolveIdOrAliasAmong :: FilePath -> Text -> [ResourceType] ->
          Text -> IO Text` to `NotionCli.Alias.Resolve` and re-exported from
          `NotionCli.Alias`. Empty list means any type; non-empty list gates
          the alias by membership, with an error naming the allowed types
          joined by " or ".
    - [x] Made `resolveIdOrAlias` a thin wrapper over the new multi-type form.
    - [x] Added `selectAliasAmong` and `resolveWithFzfAmong` to
          `NotionCli.Fzf.AliasSelector`; generalized `defaultAliasOpts`,
          `noAliasesMessage`, `noIdMessage`, and `flagForType` to take a list.
          Existing singular helpers kept as wrappers so other callers
          (page/block/database/view/comment/datasource handlers) are
          undisturbed.
    - [x] `Browse/Handler.hs` now calls
          `resolveWithFzfAmong ... [PageResource, DatabaseResource]`.
    - [x] Renamed `buildPageUrl` → `buildNotionUrl` in
          `NotionCli.Commands.Browse.Url` and its test (URL form is identical
          for pages and databases; the old name was misleading). Tests
          updated to `Browse.buildNotionUrl` group name.
    - [x] Parser metavar changed to `PAGE_OR_DATABASE`; help text updated.
          `progDesc` in `Cli.hs` updated to "Open a Notion page or database
          in the Notion app or browser".
    - [x] `help/browse.md` extended with page-and-database examples and an
          explicit note that data-source and view aliases are not offered.
    - [x] Renamed `BrowseOpts.pageRef` → `BrowseOpts.targetRef` for accuracy.
    - [x] Verified: `ntn browse --help` shows the new metavar and description;
          `ntn help browse` renders the updated content; `cabal test
          notion-cli-test` reports 66/66 passing.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence (short transcripts or log excerpts).

- Testing against `buildPageUrl` required extracting it from `Browse/Handler.hs`
  into a new module `NotionCli.Commands.Browse.Url`. The test-suite configures
  `hs-source-dirs: test src`, so importing any symbol from `Handler.hs` would
  pull `NotionCli.Fzf` and `NotionCli.Fzf.AliasSelector` into the test build
  graph, which in turn require `process` and `directory` — libraries the
  test-suite does not currently list in `build-depends`. The existing test-suite
  convention (see `notion-cli-exe.cabal` `other-modules` list) already avoids
  any `*/Handler.hs` module, so extraction fits the established pattern rather
  than expanding test-suite deps. Evidence (pre-extraction build error):

        src/NotionCli/Fzf.hs:29:1: error: [GHC-87110]
            Could not load module 'System.Directory'.
            It is a member of the hidden package 'directory-1.3.9.0'.
            Perhaps you need to add 'directory' to the build-depends in your .cabal file.

- Running `cabal test` without a target fails with Cabal-7134 ("No targets
  given and there is no package in the current directory"). The correct
  invocation from the project root is either `cabal test all` or
  `cabal test notion-cli-test`. Worth noting for future plans.


## Decision Log

- Decision: Do not call the Notion HTTP API in the browse handler; construct the
  URL locally from the resolved 32-hex UUID.

  Rationale: The URL form `notion://www.notion.so/<32-hex-id>` (no title slug)
  resolves correctly when handled by the Notion desktop app or the web client,
  and every alias already stores the UUID. Skipping the API call makes the
  command fast, works even when the Notion integration token is not configured,
  and avoids a network round-trip per invocation. The human-readable slug is
  cosmetic for a redirect that happens downstream.

  Date: 2026-04-16.

- Decision: Emit the `notion://` URL scheme (rather than `https://`) so the
  native Notion desktop app handles the link when it is installed.

  Rationale: The Notion desktop app registers `notion://` on install; opening a
  `notion://` URL routes to the app when present and falls back to the browser
  on platforms where the OS resolves unregistered schemes against `https://`
  handlers (or surfaces a mild "no handler" notice otherwise). Emitting
  `https://` would always open in the browser regardless of whether the user
  has the app. The user explicitly asked for native-app behavior.

  Date: 2026-04-16 (revised after initial implementation used `https://`).

- Decision: Dispatch `Browse` *before* the Notion client is constructed, alongside
  `Alias`, `Help`, `Config`, `Kit`, `Completions`.

  Rationale: With the decision above, browse needs only the alias database and the
  fzf selector — both local. Wiring it next to `Alias` in `runCli` keeps it usable
  without a valid integration token. See `notion-cli-exe/src/NotionCli/Cli.hs` lines
  123–137 for the existing split; the `_ -> ... withNotionClient ...` fallback
  handles the HTTP-using commands.

  Date: 2026-04-16.

- Decision: Reuse `NotionCli.Fzf.AliasSelector.resolveWithFzf` rather than re-deriving
  fzf integration.

  Rationale: That helper already implements the exact three-way dispatch we need
  (raw ID/URL → resolve; alias key → DB lookup; missing argument → fzf picker
  filtered by resource type, with fallback error when fzf is unavailable). It
  returns the resolved UUID as `Text`, which is all we need to build a URL.

  Date: 2026-04-16.

- Decision: Use the native platform opener chosen at runtime by inspecting
  `System.Info.os`.

  Rationale: Darwin developers use `open`, Linux users use `xdg-open`, and Windows
  uses `start` (via `cmd /c start "" <url>`). This is a small, well-known mapping;
  the codebase does not yet have a shared browser-launcher, so introducing one
  inside `Browse/Handler.hs` is appropriate. If a future command needs the same,
  we can promote it to a shared module.

  Date: 2026-04-16.

- Decision: Register `browse` as a help topic and embed the help file at compile
  time via `embedStringFile`, mirroring the pattern used by `pages`, `kit`, etc.

  Rationale: This makes `ntn help browse` work the same way as every other topic
  and keeps help content inside the binary (no runtime file lookup).

  Date: 2026-04-16.

- Decision: Split `buildPageUrl` into its own pure module
  `NotionCli.Commands.Browse.Url` (distinct from `Browse.Handler`).

  Rationale: Keeps it importable by the test-suite without pulling `Fzf`,
  `process`, or `directory` through the test's module graph. Mirrors the
  existing convention that the test-suite never imports a `*/Handler.hs`
  module. See Surprises for the GHC error that motivated the split.

  Date: 2026-04-16.

- Decision: Extend browse to accept database aliases, UUIDs, and URLs in
  addition to pages.

  Rationale: User request during the same session. Notion pages and databases
  share the same URL form (`notion://www.notion.so/<id>` routes by ID
  regardless of kind), so the only real change is the alias-type filter. Data
  sources and views are deliberately excluded: data sources are internal to
  databases, and views need a `?v=<view-id>` query parameter that browse does
  not synthesize.

  Date: 2026-04-16.

- Decision: Introduce `*Among :: [ResourceType]` variants
  (`resolveIdOrAliasAmong`, `resolveWithFzfAmong`, `selectAliasAmong`) rather
  than breaking the existing `Maybe ResourceType` signatures.

  Rationale: Six other handlers (Page, Block, Comment, DataSource, Database,
  View) call the singular forms. Adding parallel `*Among` functions and making
  the originals thin wrappers leaves every existing caller untouched while
  giving browse the multi-type resolver it needs. Callers that later need
  multi-type resolution can adopt the new variant one at a time.

  Date: 2026-04-16.

- Decision: Rename `buildPageUrl` → `buildNotionUrl`.

  Rationale: The function now produces URLs for pages and databases, and
  "Page" in the name was misleading. No external consumers — safe rename.

  Date: 2026-04-16.


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original purpose.

- 2026-04-16, milestones 1–4 complete. `ntn browse [PAGE_ID_OR_ALIAS]` is a
  top-level subcommand; with an argument it resolves the page UUID from the
  alias DB / URL / raw form and opens `notion://www.notion.so/<32hex>` via
  `open`/`xdg-open`/`cmd /c start` (desktop app when installed, browser
  fallback otherwise); without an argument it delegates to `resolveWithFzf` to
  show a page-alias picker. `ntn help browse` renders the embedded reference.
  Test suite: 66/66 passing.
- Remaining: manual validation that clicking through actually opens a browser
  tab on the user's machine (intentionally skipped during implementation to
  avoid popping an unexpected tab during an automated session).
- Lesson: when adding a test for a helper currently colocated with IO code in a
  `*/Handler.hs` module, extract it into a pure sibling module first. The
  existing test-suite is deliberately factored to avoid Handler imports.
- 2026-04-16, Milestone 5 (follow-up): browse now accepts database aliases
  too. Implemented via parallel `*Among` variants of `resolveIdOrAlias`,
  `resolveWithFzf`, and `selectAlias` that take `[ResourceType]` (empty =
  any). `buildPageUrl` renamed to `buildNotionUrl`. Help text, metavar, and
  the top-level `progDesc` in `Cli.hs` updated. 66/66 tests pass. Data
  sources and views remain out of scope for the reasons recorded in the
  Decision Log.


## Context and Orientation

This section assumes you have just cloned the repository and have never worked in
it before. It tells you where things live so the edits below are unambiguous.

**Repository layout.** The working directory is `/Users/shinzui/Keikaku/bokuno/notion-cli`.
The project is a Haskell multi-package Cabal project with a flake-based Nix
environment. There are two Haskell packages:

- `notion-cli-core/` — shared library: alias database, URL parsing, KDL config
  loader. Exports live under `NotionCli.*` (e.g., `NotionCli.Alias`,
  `NotionCli.Url`, `NotionCli.Config`).
- `notion-cli-exe/` — the CLI library plus the `ntn` executable. Each subcommand
  (page, block, alias, kit, etc.) is a directory under
  `notion-cli-exe/src/NotionCli/Commands/`.

The `ntn` executable entry point is `notion-cli-exe/app/Main.hs`, which just calls
`runCli` from `notion-cli-exe/src/NotionCli/Cli.hs`. `Cli.hs` is where all top-level
subcommands are registered and dispatched.

**Subcommand conventions.** The project follows a four-file-per-command pattern.
Using `User` as a reference (it's small and typical):

- `NotionCli/Commands/User/Types.hs` — defines the `UserCommand` sum type and any
  option records (e.g., `UserListOpts`).
- `NotionCli/Commands/User/Parser.hs` — defines `userCommandParser :: Parser
  UserCommand` using `optparse-applicative`'s `subparser` and `command` combinators.
- `NotionCli/Commands/User/Handler.hs` — defines `handleUserCommand` which pattern
  matches on the sum and runs the real work.
- `NotionCli/Commands/User.hs` — a tiny aggregator that re-exports the type, parser,
  and handler so `Cli.hs` only needs one import per subcommand.

The aggregator for the `User` command looks like this, verbatim:

        module NotionCli.Commands.User (
            UserCommand,
            userCommandParser,
            handleUserCommand,
        ) where

        import NotionCli.Commands.User.Handler (handleUserCommand)
        import NotionCli.Commands.User.Parser (userCommandParser)
        import NotionCli.Commands.User.Types (UserCommand)

We will follow this exact shape for `Browse`.

**Alias database.** Notion resource aliases are SQLite-backed and scoped per
workspace. Relevant modules live in `notion-cli-core`:

- `NotionCli.Alias.Types` — `ResourceType = PageResource | DatabaseResource |
  DataSourceResource | ViewResource`; `Alias { key, workspace, resourceType,
  resourceId, description, createdAt }`.
- `NotionCli.Alias.Db` — `withAliasDb`, `listAliases`, `getAlias`, `setAlias`.
- `NotionCli.Alias.Resolve` — `resolveIdOrAlias :: FilePath -> Text -> Maybe
  ResourceType -> Text -> IO Text`. Accepts a raw 32/36-char UUID, a Notion URL,
  or an alias key; returns the 32-hex UUID as `Text`. Enforces resource-type
  match when `expectedType` is `Just`. On failure (unknown alias, bad URL, wrong
  type) it prints to stderr and calls `exitFailure`.
- `NotionCli.Alias` — re-exports all of the above.

**Fzf picker.** `notion-cli-exe/src/NotionCli/Fzf.hs` defines a small, typed
wrapper around the `fzf` binary: `FzfConfig`, `Candidate`, `FzfResult`, `runFzf`,
`detectFzfConfig`, `isFzfAvailable`. `notion-cli-exe/src/NotionCli/Fzf/AliasSelector.hs`
builds on that with two helpers:

- `selectAlias :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> IO
  (FzfResult Alias)` — shows a picker listing all aliases (optionally filtered by
  resource type). Returns the selected `Alias` or one of the non-selected outcomes.
- `resolveWithFzf :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> Maybe
  Text -> IO Text` — three-way dispatcher. If the last argument is `Just idText`,
  it delegates to `resolveIdOrAlias`. If it is `Nothing` and fzf is available, it
  launches the picker and returns the selected alias's `resourceId`. If `Nothing`
  and fzf is unavailable, it prints a helpful "install fzf" message and exits.
  On `FzfCancelled` or `FzfNoMatch` it exits as well. This is exactly the
  behavior we want for `ntn browse`, and the `Page`, `Block`, `Comment`, and
  `View` commands already use it the same way.

**URL shape of Notion pages.** Notion's web app accepts either the "pretty" URL
with a title slug (`https://www.notion.so/some-title-<32hex>`) or the bare form
`https://www.notion.so/<32hex>`. Both redirect to the canonical URL on load.
Since the alias database stores only the UUID, and calling the API solely to
learn the title would add a network round-trip and require authentication, we
will emit the bare form.

**Existing URL utilities.** `notion-cli-core/src/NotionCli/Url.hs` already exposes
`looksLikeNotionUrl :: Text -> Bool` and `extractIdFromUrl :: Text -> Maybe Text`.
It does not currently expose a builder for Notion page URLs; our `Browse/Handler.hs`
will define one locally (a one-liner) and unit-test it.

**Process spawning.** The `process` package is already in `build-depends` for
`notion-cli-exe`. `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs` shows
the idiomatic pattern for using it (see `launchClaude`). For the browser opener
we prefer the simpler `System.Process.callProcess` / `spawnProcess` since we do
not need to inherit stdin/stdout or wait on exit codes interactively — we just
want to launch the opener and return.

**Help topics.** Per-command human help lives in `notion-cli-exe/help/*.md` and is
compiled into the binary via the `file-embed` package. The list is registered in
`notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs` inside `helpTopics`.
Every topic needs: (a) a markdown file in `help/`, (b) an embedded `Text` binding
defined with `embedStringFile`, (c) an entry in the `helpTopics` list. Topics are
also declared in `mori.dhall` under `docs` for external tooling.

**Cabal wiring.** Each library module must be listed in `notion-cli-exe.cabal`
under `library.exposed-modules`. Test modules go under `test-suite
notion-cli-test.other-modules`. Dependencies (`process`, `text`, `directory`,
`notion-cli-core`) are already declared. The test harness uses `tasty` +
`tasty-hunit`; the existing `UrlTest.hs` is a good reference.

**Formatting.** `CLAUDE.md` mandates `nix fmt` before every commit. The flake
supplies a treefmt formatter configured in `treefmt.nix`; running `nix fmt` at
the repo root reformats Haskell (with `fourmolu`), Dhall, and Nix files.


## Plan of Work

Work proceeds in four milestones. Each milestone is independently verifiable:
after each one, the tree compiles and existing behavior is unbroken.

### Milestone 1 — Scaffolding and URL resolution

At the end of this milestone, the `ntn` executable accepts `ntn browse [PAGE]`
as a subcommand and prints the resolved Notion URL to stdout (no browser opening
yet). If `PAGE` is omitted the fzf alias picker appears and prints the URL of
the chosen alias. This verifies all the wiring is correct in isolation from the
platform-dependent browser-launch code.

Files to create:

- `notion-cli-exe/src/NotionCli/Commands/Browse/Types.hs`:

        module NotionCli.Commands.Browse.Types (
            BrowseCommand (..),
            BrowseOpts (..),
        ) where

        import NotionCli.Prelude

        newtype BrowseCommand = Browse BrowseOpts
            deriving stock (Show)

        newtype BrowseOpts = BrowseOpts
            { pageRef :: Maybe Text
            }
            deriving stock (Show)

  We wrap `BrowseOpts` inside a `BrowseCommand` sum even though there is only one
  constructor today. This matches the shape other commands use (`UserCommand`,
  `KitCommand`) and leaves room for adding flags or subcommands later without
  breaking the dispatcher.

- `notion-cli-exe/src/NotionCli/Commands/Browse/Parser.hs`:

        module NotionCli.Commands.Browse.Parser (
            browseCommandParser,
        ) where

        import Data.Text qualified as Text
        import NotionCli.Commands.Browse.Types (BrowseCommand (..), BrowseOpts (..))
        import NotionCli.Prelude
        import Options.Applicative

        browseCommandParser :: Parser BrowseCommand
        browseCommandParser = Browse <$> browseOptsParser

        browseOptsParser :: Parser BrowseOpts
        browseOptsParser =
            BrowseOpts
                <$> optional
                    ( Text.pack
                        <$> strArgument
                            ( metavar "PAGE_ID_OR_ALIAS"
                                <> help "A Notion page ID, alias, or share URL. If omitted, an fzf picker of page aliases is shown."
                            )
                    )

- `notion-cli-exe/src/NotionCli/Commands/Browse/Handler.hs` (milestone-1 form):

        module NotionCli.Commands.Browse.Handler (
            handleBrowseCommand,
            buildPageUrl,
        ) where

        import Data.Text qualified as Text
        import Data.Text.IO qualified as TextIO
        import NotionCli.Alias.Types (ResourceType (..))
        import NotionCli.Commands.Browse.Types (BrowseCommand (..), BrowseOpts (..))
        import NotionCli.Config.Types (ResolvedConfig (..))
        import NotionCli.Fzf (FzfConfig)
        import NotionCli.Fzf.AliasSelector (resolveWithFzf)
        import NotionCli.Prelude

        handleBrowseCommand :: FzfConfig -> ResolvedConfig -> BrowseCommand -> IO ()
        handleBrowseCommand fzfConfig config (Browse BrowseOpts{pageRef}) = do
            let ResolvedConfig{dataDir, workspaceName = ws} = config
            resolvedId <- resolveWithFzf fzfConfig dataDir ws (Just PageResource) pageRef
            let url = buildPageUrl resolvedId
            TextIO.putStrLn url

        -- | Build the Notion deep-link for a page UUID.
        --
        -- Accepts either a hyphenated 36-character UUID or a 32-hex bare form,
        -- and produces "notion://www.notion.so/<32hex>". The Notion desktop
        -- app registers this scheme on install; when the app is not present
        -- the OS typically falls back to the equivalent https handler.
        buildPageUrl :: Text -> Text
        buildPageUrl uuid =
            "notion://www.notion.so/" <> Text.filter (/= '-') uuid

- `notion-cli-exe/src/NotionCli/Commands/Browse.hs`:

        module NotionCli.Commands.Browse (
            BrowseCommand,
            browseCommandParser,
            handleBrowseCommand,
        ) where

        import NotionCli.Commands.Browse.Handler (handleBrowseCommand)
        import NotionCli.Commands.Browse.Parser (browseCommandParser)
        import NotionCli.Commands.Browse.Types (BrowseCommand)

Files to edit:

- `notion-cli-exe/notion-cli-exe.cabal`: in the `library.exposed-modules` list
  (currently at lines 33–110), insert the following four modules in alphabetical
  position (they sort between `Block.Types` and `Comment`):

        NotionCli.Commands.Browse
        NotionCli.Commands.Browse.Handler
        NotionCli.Commands.Browse.Parser
        NotionCli.Commands.Browse.Types

- `notion-cli-exe/src/NotionCli/Cli.hs`:

  1. Add an import (keep alphabetical order among sibling imports):

            import NotionCli.Commands.Browse (BrowseCommand, browseCommandParser, handleBrowseCommand)

  2. Add a constructor to the `Command` sum (`data Command = ...`, around line 40):

            | Browse !BrowseCommand

  3. Add a `command` entry to `commandsParser` (around lines 76–93). A good slot
     is right after `"block"`, though any slot is fine:

            <> command "browse" (info (Browse <$> browseCommandParser <**> helper) (progDesc "Open a Notion page in the default browser"))

  4. Dispatch it in `runCli` **before** the `_ -> ... withNotionClient ...`
     fallback (around lines 123–137). Browse does not need the Notion HTTP client,
     so it belongs alongside `Alias`:

            Browse browseCmd -> do
                config <- resolveConfig mWorkspace
                handleBrowseCommand fzfConfig config browseCmd

  5. For completeness, also add an `unreachable` arm in `handleCommand` (the
     fallback dispatcher used when a command *does* need `methods`) to keep the
     pattern-match exhaustive:

            Browse _ -> error "unreachable: browse commands handled before client creation"

Verification for milestone 1:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build all

Expected: a clean build with no warnings. Then:

    cabal run ntn -- browse --help

Expected transcript (approximate):

    Usage: ntn browse [PAGE_ID_OR_ALIAS]
      Open a Notion page in the default browser

    Available options:
      PAGE_ID_OR_ALIAS         A Notion page ID, alias, or share URL. If omitted,
                               an fzf picker of page aliases is shown.
      -h,--help                Show this help text

Create or identify a known page alias (for example `ntn alias list --page` or
`ntn alias set demo --page 33299d8a-8dd8-8145-99ba-f6670eaf100d`) and run:

    cabal run ntn -- browse demo

Expected output:

    https://www.notion.so/33299d8a8dd8814599baf6670eaf100d

Running with no argument, in a terminal that has fzf installed:

    cabal run ntn -- browse

Expected: fzf opens listing only page-kind aliases; selecting one prints its URL.
Cancelling exits nonzero. When no page aliases exist the error message from
`resolveWithFzf` prints the alias-creation hint.


### Milestone 2 — Open the URL in the browser

Now we replace the `putStrLn` with an actual call to the platform's URL opener.
At the end of this milestone, running `ntn browse <alias>` launches a browser
tab.

Edit `notion-cli-exe/src/NotionCli/Commands/Browse/Handler.hs`:

1. Add imports:

        import System.Info (os)
        import System.Process (callProcess)

2. Replace the `TextIO.putStrLn url` line with:

        openInBrowser url

3. Remove the now-unused `import Data.Text.IO qualified as TextIO`.

4. Define `openInBrowser`:

        -- | Launch the OS-default URL opener on the given URL.
        --
        -- macOS uses "open", Linux uses "xdg-open", Windows uses "cmd /c start".
        -- We call the opener synchronously but do not care about its exit code:
        -- "open" and "xdg-open" return immediately after dispatching to the
        -- registered handler.
        openInBrowser :: Text -> IO ()
        openInBrowser url = callProcess cmd args
          where
            (cmd, args) = case os of
                "darwin" -> ("open", [Text.unpack url])
                "mingw32" -> ("cmd", ["/c", "start", "", Text.unpack url])
                _ -> ("xdg-open", [Text.unpack url])

  Notes on this choice:
  - `System.Info.os` is a compile-time constant string provided by `base`; no new
    dependency is needed.
  - On Windows, `start` is a builtin of `cmd`, not a standalone binary; the empty
    `""` after `start` is the title argument — it prevents `start` from
    interpreting a quoted URL as the window title.
  - `callProcess` raises an `IOException` if the opener is missing from `PATH`;
    that propagates as a normal non-zero exit with a diagnostic, which is
    acceptable behavior.

Verification for milestone 2:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build all
    cabal run ntn -- browse <some-page-alias>

Expected: a browser tab opens at `https://www.notion.so/<uuid>`. The CLI exits
with status 0 and produces no stdout (the opener handles logging). If the user
cancels the fzf picker, the CLI exits with a non-zero status and no tab opens.


### Milestone 3 — Help documentation

Add a help topic so `ntn help browse` prints a human-readable usage reference,
matching the behavior of every other subcommand.

1. Create `notion-cli-exe/help/browse.md` with this body (mirror the prose style
   used in `help/pages.md` and `help/kit.md`):

        BROWSE

          The "browse" command opens a Notion page in your default web browser.

        OPENING A PAGE

          ntn browse PAGE_ID_OR_ALIAS

          The argument can be a page alias (see "ntn help aliases"), a full
          32-hex UUID, a hyphenated UUID, or a Notion share URL:

            ntn browse weekly
            ntn browse 33299d8a-8dd8-8145-99ba-f6670eaf100d
            ntn browse https://www.notion.so/workspace/Weekly-33299d8a8dd8814599baf6670eaf100d

          The resolved URL is of the form

            https://www.notion.so/<32-hex-id>

          which Notion redirects to the canonical page URL on load.

        INTERACTIVE SELECTION

          ntn browse

          When you omit the argument and fzf is installed, an interactive menu
          of all page aliases in the current workspace appears. Select one with
          Enter to open it in the browser. See "ntn help fzf" for the interactive
          selection reference.

          Without fzf, an argument is required.

        WORKSPACE

          Browse uses the same workspace resolution as every other command and
          only offers page-kind aliases from that workspace. Use --workspace /
          -w to target a different workspace.

        RELATED

          ntn help aliases       Managing aliases for resource IDs
          ntn help fzf           Interactive selection with fzf
          ntn page get           Fetch and render a page in the terminal

2. Edit `notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs`:

   - Add a `browseTopicContent` binding next to the existing ones (alphabetical):

            browseTopicContent :: Text
            browseTopicContent = $(embedStringFile "help/browse.md")

   - Insert a new row in `helpTopics` in alphabetical order (between
     `command-aliases` and `config`):

            , HelpTopic "browse" "Opening pages in the browser" browseTopicContent

3. Edit `mori.dhall`: add a new `DocRef` entry in the `docs` list, after the
   existing `help-*` entries:

            , Schema.DocRef::{ key = "help-browse"
              , kind = Schema.DocKind.Guide
              , audience = Schema.DocAudience.User
              , description = Some "Browse command reference"
              , location = Schema.DocLocation.LocalFile "notion-cli-exe/help/browse.md"
              }

Verification for milestone 3:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build all
    cabal run ntn -- help

Expected: the topic list now includes a `browse` row. Then:

    cabal run ntn -- help browse

Expected: the content of `help/browse.md` prints verbatim.


### Milestone 4 — Unit test for URL construction

Add a small tasty test to lock in the UUID-stripping behavior of `buildPageUrl`.
This is cheap and catches the easy regression (for example, if someone later
writes `Text.replace "-" ""` wrong, or emits a wrong prefix).

1. Create `notion-cli-exe/test/NotionCli/Commands/Browse/UrlTest.hs`:

        module NotionCli.Commands.Browse.UrlTest (tests) where

        import NotionCli.Commands.Browse.Handler (buildPageUrl)
        import Test.Tasty
        import Test.Tasty.HUnit

        tests :: TestTree
        tests =
            testGroup
                "Browse.buildPageUrl"
                [ testCase "strips hyphens from hyphenated UUID" $
                    buildPageUrl "33299d8a-8dd8-8145-99ba-f6670eaf100d"
                        @?= "https://www.notion.so/33299d8a8dd8814599baf6670eaf100d"
                , testCase "leaves already-stripped UUID unchanged" $
                    buildPageUrl "33299d8a8dd8814599baf6670eaf100d"
                        @?= "https://www.notion.so/33299d8a8dd8814599baf6670eaf100d"
                , testCase "handles uppercase hex" $
                    buildPageUrl "33299D8A-8DD8-8145-99BA-F6670EAF100D"
                        @?= "https://www.notion.so/33299D8A8DD8814599BAF6670EAF100D"
                ]

2. Edit `notion-cli-exe/test/Spec.hs` to register the new module:

        import NotionCli.Commands.Browse.UrlTest qualified

   and add `NotionCli.Commands.Browse.UrlTest.tests` to the `testGroup "ntn"` list.

3. Edit `notion-cli-exe/notion-cli-exe.cabal` to add the test module to the
   `test-suite notion-cli-test.other-modules` list (lines 143–148):

        NotionCli.Commands.Browse.Handler
        NotionCli.Commands.Browse.Types
        NotionCli.Commands.Browse.UrlTest

   We add `Handler` and `Types` because the test compiles against `buildPageUrl`.
   The test-suite has `hs-source-dirs: test src`, so it will pick those up from
   the library source tree — but cabal still requires each non-`Main` module to
   be declared.

Verification for milestone 4:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal test

Expected: the `ntn` test tree now reports a `Browse.buildPageUrl` group with three
passing tests alongside the existing `URL` and `DataSource.Filter` groups.


### Final step — Format and commit

After all milestones pass, run `nix fmt` and create a commit that includes the
required trailers:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix fmt
    git add notion-cli-exe/src/NotionCli/Commands/Browse \
            notion-cli-exe/src/NotionCli/Commands/Browse.hs \
            notion-cli-exe/src/NotionCli/Cli.hs \
            notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs \
            notion-cli-exe/help/browse.md \
            notion-cli-exe/notion-cli-exe.cabal \
            notion-cli-exe/test/NotionCli/Commands/Browse/UrlTest.hs \
            notion-cli-exe/test/Spec.hs \
            mori.dhall \
            docs/plans/36-add-browse-command.md
    git commit -m "$(cat <<'EOF'
    feat: add `ntn browse` command to open pages in the browser

    `ntn browse <alias|uuid|url>` opens the Notion page in the default
    browser. With no argument, an fzf picker of page-kind aliases is
    shown. The URL is constructed locally from the resolved UUID; no
    API call is made.

    ExecPlan: docs/plans/36-add-browse-command.md
    Intention: intention_01kpc20qm7enhbnr8cav2t5vnr
    EOF
    )"


## Concrete Steps

The `Plan of Work` above already lists exact file contents and exact commands.
This section is kept as a compact checklist of shell commands to run, in order.
Update as work proceeds.

    # Milestone 1
    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    # (create the four Browse/*.hs files and edit Cli.hs + cabal file)
    cabal build all
    cabal run ntn -- browse --help
    cabal run ntn -- browse <known-page-alias>   # should print a URL

    # Milestone 2
    # (edit Browse/Handler.hs to call openInBrowser)
    cabal build all
    cabal run ntn -- browse <known-page-alias>   # should open a tab

    # Milestone 3
    # (create help/browse.md, edit Help/Handler.hs, edit mori.dhall)
    cabal build all
    cabal run ntn -- help
    cabal run ntn -- help browse

    # Milestone 4
    # (create test/NotionCli/Commands/Browse/UrlTest.hs, edit Spec.hs + cabal)
    cabal test

    # Final
    nix fmt
    git status
    git add ...
    git commit -m "..."


## Validation and Acceptance

Acceptance is a user-visible behavior, not an internal property.

**Primary acceptance.** On a machine where an alias named `demo` resolves to the
page UUID `33299d8a-8dd8-8145-99ba-f6670eaf100d`, the command

    ntn browse demo

exits with status 0 and dispatches `notion://www.notion.so/33299d8a8dd8814599baf6670eaf100d`
to the platform URL handler: the Notion desktop app opens at that page when the
app is installed, and the browser falls back to the equivalent `https://` URL
otherwise.

**Fzf path.** With at least one page-kind alias present and fzf installed on
`PATH`, running

    ntn browse

shows the fzf picker with the `page alias>` prompt. Selecting a row with Enter
opens the corresponding page (desktop app preferred). Pressing Ctrl-C or Esc
cancels with a non-zero exit status and does not open anything.

**Raw UUID and URL paths.** The following should all behave identically to the
alias path:

    ntn browse 33299d8a-8dd8-8145-99ba-f6670eaf100d
    ntn browse 33299d8a8dd8814599baf6670eaf100d
    ntn browse https://www.notion.so/workspace/Weekly-33299d8a8dd8814599baf6670eaf100d

**Error paths.** The following should print a helpful stderr message and exit
non-zero *without* opening a browser:

    ntn browse nonexistent-alias       # unknown alias
    ntn browse                         # when fzf is not installed

When the alias exists but points to a non-page resource (for example, a
database), `resolveIdOrAlias` should refuse with a message of the form:

    Error: Alias 'X' points to a database, but a page was expected.

**Help topic.** `ntn help` lists `browse` and `ntn help browse` prints the
content of `help/browse.md`.

**Tests.** `cabal test` reports all existing tests plus three new
`Browse.buildPageUrl` tests, all passing.

**Formatting.** `nix fmt` produces no diff on the HEAD commit.


## Idempotence and Recovery

Every step in this plan is safe to re-run.

- Creating a file that already exists with the same content is a no-op. If a
  partial edit was made, opening the file and inspecting against the snippet in
  this plan is sufficient; re-writing is idempotent.
- `cabal build all`, `cabal run`, `cabal test`, and `nix fmt` are all idempotent.
- `ntn browse` itself has no side effects on the local filesystem and no writes
  to the Notion API; every invocation is independently repeatable.
- If the dispatcher wiring is half-done (for example, a `Command` constructor was
  added but not matched in `handleCommand`), GHC's `-Wincomplete-uni-patterns`
  and `-Wall` flags (enabled in `notion-cli-exe.cabal`) will fail the build
  loudly rather than silently. Following the plan in order avoids this.

There is no risky or destructive operation in this plan.


## Interfaces and Dependencies

**Libraries in use.** All of these are already declared in
`notion-cli-exe/notion-cli-exe.cabal` and require no new dependency:

- `base` — for `System.Info.os`.
- `text` — for `Text` and `Text.filter`.
- `process` — for `System.Process.callProcess`.
- `optparse-applicative` — for `Parser`, `strArgument`, `optional`, `command`,
  `subparser`, `info`, `helper`, `progDesc`, `metavar`, `help`.
- `file-embed` — for `embedStringFile` (Template Haskell).
- `tasty`, `tasty-hunit` — for tests.
- `notion-cli-core` — for `NotionCli.Alias.Types`, `NotionCli.Config.Types`,
  `NotionCli.Prelude`.

**Types and signatures that must exist at the end of each milestone.**

End of Milestone 1 (types fixed; handler stubs URL to stdout):

    module NotionCli.Commands.Browse.Types where
        newtype BrowseCommand = Browse BrowseOpts
        newtype BrowseOpts = BrowseOpts { pageRef :: Maybe Text }

    module NotionCli.Commands.Browse.Parser where
        browseCommandParser :: Parser BrowseCommand

    module NotionCli.Commands.Browse.Handler where
        handleBrowseCommand :: FzfConfig -> ResolvedConfig -> BrowseCommand -> IO ()
        buildPageUrl        :: Text -> Text

    module NotionCli.Commands.Browse where   -- re-exports the above

    -- in NotionCli.Cli:
    data Command = ... | Browse !BrowseCommand
    commandsParser :: Parser Command          -- now has a "browse" entry
    runCli :: IO ()                           -- now dispatches Browse

End of Milestone 2: the signature of `handleBrowseCommand` is unchanged; its body
calls `openInBrowser :: Text -> IO ()` (a new private helper).

End of Milestone 3:

    -- in NotionCli.Commands.Help.Handler:
    browseTopicContent :: Text
    helpTopics :: [HelpTopic]                 -- now contains a "browse" entry

    -- mori.dhall docs list contains a "help-browse" DocRef.

End of Milestone 4:

    module NotionCli.Commands.Browse.UrlTest where
        tests :: TestTree

    -- test/Spec.hs imports and includes this tests value in its top-level group.

**Notion integration.** No. The browse command does not talk to the Notion API.
It reads the alias SQLite DB via `notion-cli-core` and constructs the URL string
locally.

**Filesystem.** The alias DB path comes from `ResolvedConfig.dataDir` (already
produced by `resolveConfig`). No new files or directories are created by browse.

**External programs.** `fzf` is optional (only for the interactive picker);
`resolveWithFzf` already handles the "fzf not installed" case. The browser opener
(`open` / `xdg-open` / `cmd /c start`) must be present on `PATH`; failure to
launch surfaces as a standard `callProcess` IOException with a clear message.


## Revisions

- 2026-04-16 — **Added Milestone 5 (scope extension: databases).** The user
  asked immediately after Milestone 4 for `ntn browse` to accept database
  aliases in addition to page aliases. Extended `NotionCli.Alias.Resolve` and
  `NotionCli.Fzf.AliasSelector` with parallel `*Among :: [ResourceType]`
  functions (empty list = any type); existing singular helpers kept as thin
  wrappers so other command handlers are unaffected. `Browse/Handler.hs` now
  passes `[PageResource, DatabaseResource]`. Renamed `buildPageUrl` →
  `buildNotionUrl` since the function is no longer page-specific, and renamed
  the internal `BrowseOpts.pageRef` → `targetRef`. Parser metavar is now
  `PAGE_OR_DATABASE`; `progDesc` in `Cli.hs` now reads "Open a Notion page or
  database in the Notion app or browser". `help/browse.md` updated with
  page+database examples and an explicit note that data-source and view
  aliases are intentionally not offered (data sources are internal to
  databases; views need a `?v=` query param that browse does not synthesize).
  Code snippets earlier in this document that show the Milestone 1 handler
  and `buildPageUrl` reflect the original shape — refer to the Milestone 5
  checklist and the committed source for the current shape.
