---
id: 42
slug: notion-client-effectful-wrapper
title: "Make the notion-client API ergonomic for effectful-based callers"
kind: exec-plan
created_at: 2026-04-17T22:04:24Z
intention: "intention_01kpep4dqrer7t440qs186mppc"
---


# Make the `notion-client` API ergonomic for `effectful`-based callers

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, callers who want to use the `notion-client` Haskell library — including
every handler in this repository (`notion-cli-exe/src/NotionCli/Commands/*/Handler.hs`)
— must thread a concrete `Notion.V1.Methods` record through every function and
call its fields in `IO`. That works, but it has two costs that get worse as
call sites multiply:

1. **Explicit plumbing.** Every handler takes `Methods -> …` as a parameter and
   passes `methods` to every API call. `src/NotionCli/Commands/Page/Handler.hs`
   alone has `methods` appearing dozens of times. When a new cross-cutting
   concern lands (caching, tracing, retries), it has to be wired in at every
   site by hand.
2. **Poor integration with `effectful`.** `effectful` is a modern Haskell effect
   system (<https://hackage.haskell.org/package/effectful>). It lets code
   participate in effects like `Error NotionError`, `Reader ResolvedConfig`,
   `Log`, `Concurrent` without manually threading them. A function that uses
   `Methods` directly has to be `IO`-typed, so any caller already running in
   `Eff es` must `liftIO` each call and lose the ambient effect context (for
   example, `Error` handlers are bypassed — the underlying code throws
   `NotionError` via `Control.Exception.throwIO`).

"`effectful`" in this repository means: an alternative to the `mtl` pattern,
shipped by the `effectful-core` and `effectful` packages. Users declare the
effects they need in a type-level list (`es`) and write code in `Eff es a`.
Effects are introduced (`send`) and eliminated (`interpret` / `runXxx`) in
terms of `GADT`s. The codebase does **not** currently use `effectful`
anywhere — this plan introduces it as an optional, opt-in surface for
callers who want it.

We already have two mature, in-house examples of how to layer an `effectful`
interface on top of an existing `IO`-based library: `shinzui/pgmq-hs`'s
`pgmq-effectful` package
(`/Users/shinzui/Keikaku/bokuno/libraries/pgmq-hs-project/pgmq-hs/pgmq-effectful`)
and `shinzui/kafka-effectful`. Both follow the same shape — a companion
package, an `Effect` GADT, a single `send`-based smart constructor per
operation, and a default interpreter driven by the underlying
client-library handle. This plan adopts that shape for `notion-client`.

### What the reader can do after this plan lands

After this plan is complete, someone depending on `notion-client-effectful`
will be able to write:

    module Demo where

    import Effectful (Eff, IOE, runEff, (:>))
    import Effectful.Error.Static (Error, runErrorNoCallStack)
    import Notion.V1 (Methods, getClientEnv, makeMethods)
    import Notion.V1.Common (UUID (..))
    import Notion.V1.Effectful (Notion, retrievePage, runNotion)
    import Notion.V1.Error (NotionError)
    import qualified Data.Text as Text
    import qualified System.Environment as Env

    demo :: (Notion :> es, Error NotionError :> es) => UUID -> Eff es Text
    demo pid = do
      page <- retrievePage pid
      pure (Text.pack (show page))

    main :: IO ()
    main = do
      token <- Text.pack <$> Env.getEnv "NOTION_TOKEN"
      env <- getClientEnv "https://api.notion.com/v1"
      let methods = makeMethods env token
      result <- runEff . runErrorNoCallStack @NotionError . runNotion methods $
        demo (UUID "00000000-0000-0000-0000-000000000000")
      print result

They will not have to write `liftIO` anywhere, and `NotionError` responses
from the API will surface as `Left err` from `runErrorNoCallStack` instead of
as an uncaught `IO` exception. In this repository, `NotionCli.Cli.handleCommand`
(`notion-cli-exe/src/NotionCli/Cli.hs:155`) and every per-command handler
will be able to migrate to the same shape when ready — Phase 3 of this plan
demonstrates the migration on a single command group.

The commands in this plan's Validation section show how to exercise the new
package end to end against a real Notion workspace.


## Progress

- [x] Milestone 1 — Spike inside `notion-cli` (`notion-cli-exe/src/NotionCli/Effectful/Spike.hs`) that wraps `Methods` behind a dynamic `Notion` effect and rewrites `handleSearchCommand` as an `Eff`-typed function. _(2026-04-17: spike compiles; `cabal run ntn-spike -- --workspace shinzui` prints the Yunjin bot user and five live search results. See Surprises & Discoveries re: the workspace name used.)_
- [x] Milestone 2 — Promote the spike into a new package `notion-client-effectful` under `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client-effectful/` and register it in that repo's `cabal.project` and `mori.dhall`. _(2026-04-17: package scaffolded with full 40-constructor `Notion` effect, `runNotion` interpreter, and re-export hub. `cabal build`, `cabal haddock` (100% coverage on effect and interpreter), and `cabal sdist` all pass from the notion-client repo. `mori show --full` now lists the package. `ghci :t Notion.V1.Effectful.retrievePage` yields the expected `(Notion :> es) => PageID -> Eff es PageObject`.)_
- [x] Milestone 3 — Migrate `NotionCli.Commands.Search.Handler` in this repo to use the new package, removing the explicit `Methods` parameter from that handler. _(2026-04-17: handler body now runs inside `Eff`, built via new `NotionCli.Effectful.runCli`. `notion-client-effectful` added to the library `build-depends` and to `cabal.project`. Spike module, `app-spike/`, and `ntn-spike` stanza deleted. `cabal build notion-cli-exe` + `cabal test notion-cli-test` (126 passed). Stdout of `ntn search "plan 42" -w shinzui` is byte-identical to master (verified via a `/tmp/plan42-before` worktree checkout of commit `16ed714`). Note: the `Methods -> SearchCommand -> IO ()` signature was kept intact per plan spec — only the body was rewritten.)_
- [x] Milestone 4 — Update docs: `notion-client/README.md` gets an "Effectful usage" section; `notion-client-effectful` ships its own `README.md` and `CHANGELOG.md` starting at `0.1.0.0`. _(2026-04-17: notion-client `README.md` gains a `## Usage with effectful` section before `## API Coverage` that mirrors the plan's worked example and links to the companion package. Companion package README + CHANGELOG were created during Milestone 2; `cabal sdist notion-client-effectful` produces a clean tarball at `dist-newstyle/sdist/notion-client-effectful-0.1.0.0.tar.gz` without `extra-doc-files` warnings.)_
- [x] Milestone 5 — Retrospective entry in Outcomes & Retrospective comparing the before/after call graph in `notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs`. _(2026-04-17: filled Outcomes & Retrospective with before/after line counts, migration observations, and follow-up plan suggestions.)_


## Surprises & Discoveries

- **Workspace used for live validation (2026-04-17).** The plan's prose refers to
  "CLI Test Database", but `~/.config/ntn/config.kdl` on this machine only
  defines `shinzui`, `shinzui-suzuna`, and `tan` workspaces. Milestone 1's live
  run was therefore executed with `--workspace shinzui`. The spike call
  succeeded (bot user `Yunjin` returned; five pages in the search page-0 window)
  and validates the effect+interpreter shape independent of workspace choice.
  Later milestones' validation commands will substitute `shinzui` for
  `CLI Test Database` unless the alias is added.

- **`Notion.V1.ListOf.results` is a `Vector`, not a list (2026-04-17).** The
  spike `Main.hs` initially wrote `take 5 . results` but `results ::
  ListOf a -> Vector a`. Fixed with `Vector.toList`. This does not change any
  design decision but callers of the effect will need to `Vector.toList` when
  slicing; noted so the real migration does not repeat the mistake.

- **`notion-client.cabal` already contains the test-suite and example as
  stanzas (2026-04-17).** The plan's Milestone 2 prose assumed the
  `notion-client` repo has a `cabal.project` referencing separate
  `notion-client`, `notion-client-example`, and `notion-client-test`
  packages. In fact everything lives in a single `notion-client.cabal`
  at the repo root with three stanzas (`library`, `test-suite tasty`,
  `executable notion-client-example`) and no `cabal.project` yet. So
  the Milestone 2 `cabal.project` must read
  `packages: . notion-client-effectful`, not
  `packages: ./ ./notion-client-effectful ./notion-client-example`.


## Decision Log

- Decision: Ship the effectful surface as a **separate companion package**
  (`notion-client-effectful`) rather than behind a cabal flag on `notion-client`
  or as a new module inside `notion-client`.
  Rationale: This matches the shape of `shinzui/pgmq-hs` (which ships
  `pgmq-core`, `pgmq-hasql`, `pgmq-effectful` as siblings) and
  `shinzui/kafka-effectful`. A cabal flag bakes the `effectful` dependency
  into the same `.cabal` that Hackage consumers see; a new top-level package
  lets callers who do not want `effectful` ignore it entirely while still
  publishing to Hackage independently. The base library continues to expose
  `Methods` unchanged, so existing callers (including most of this
  repository, for now) are not affected.
  Date: 2026-04-17

- Decision: Define a **single monolithic `Notion :: Effect`** with one
  constructor per `Methods` field, rather than splitting into
  per-domain effects (`NotionPages`, `NotionBlocks`, …).
  Rationale: `pgmq-effectful` has ~40 constructors in one effect and is
  comfortable to work with. Splitting by domain forces callers to list
  every sub-effect they touch in their `es` row (`(NotionPages :> es,
  NotionBlocks :> es, NotionSearch :> es, …)`) and to compose several
  interpreters. Both costs grow faster than the benefit. If a future
  caller wants finer granularity we can introduce sub-effects as an
  additive change.
  Date: 2026-04-17

- Decision: Use **dynamic dispatch** (`type instance DispatchOf Notion = 'Dynamic`)
  rather than static dispatch.
  Rationale: Dynamic dispatch allows alternative interpreters (mock,
  traced, recording) without touching the constructor definitions. The
  performance overhead is negligible compared to the network round-trip
  each operation performs, and every comparable in-house effect library
  (`pgmq-effectful`, `kafka-effectful`) uses `'Dynamic`. Static dispatch
  is only worth choosing when the operations are sub-microsecond and
  numerous; Notion API calls are multi-millisecond HTTP.
  Date: 2026-04-17

- Decision: Hand-write the smart constructors rather than generate them
  with `Effectful.TH.makeEffect`.
  Rationale: `pgmq-effectful`'s `Pgmq.Effectful.Effect` hand-writes every
  smart constructor and documents each one individually. Hand-writing
  keeps Haddock cross-references intact (the smart constructor can quote
  the original docstring from `Methods`) and avoids pulling in
  `effectful-th` as a build-time dependency.
  Date: 2026-04-17

- Decision: The interpreter catches `NotionError` thrown by the underlying
  `Methods` and re-throws it via `Error NotionError`. Other
  `Servant.Client.ClientError` values (network failures, decoding errors)
  are **not** caught — they remain `IO` exceptions.
  Rationale: `NotionError` is the only error shape a typical caller wants
  to branch on (e.g., distinguishing `object_not_found` from a 4xx). Network
  errors are not recoverable in the same way and the existing `notion-client`
  code already lets them escape as `IO` exceptions; preserving that contract
  keeps the migration surface minimal. Callers who need `Error ClientError`
  can layer that on top later without API breakage.
  Date: 2026-04-17

- Decision: Scope of this plan is limited to **one migrated handler** in
  `notion-cli` (Search, the smallest at ~36 lines). Migrating the
  remaining ~15 handlers is explicitly out of scope and will be its own
  plan.
  Rationale: Proves the integration end-to-end without committing to a
  repo-wide refactor before the new package has settled. Search has a
  single API call (`search methods req`) and no user-name caching or FZF
  plumbing, so it isolates the variable being tested (the effectful
  wrapper).
  Date: 2026-04-17


## Outcomes & Retrospective

### Summary (2026-04-17)

All five milestones landed in a single afternoon across three
commits in this repo (`903da54` spike, `3e786cd` migration of
`handleSearchCommand`, plus the upcoming retrospective commit) and
two commits in `libraries/haskell/notion-client` (`84365c4`
`notion-client-effectful` 0.1.0.0, `7b52159` README update). The
reader's goal from the Purpose / Big Picture section — to be able
to write `(Notion :> es, Error NotionError :> es) => Eff es Text`
against a real Notion workspace — is achievable today via
`Notion.V1.Effectful` and was exercised end-to-end by the migrated
`handleSearchCommand` (stdout byte-identical to the pre-migration
binary on `ntn search "plan 42" -w shinzui`) and by the throwaway
`ntn-spike` executable before it was deleted.

### Before/after line and word counts

`notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs`:

|            | Lines (`wc -l`) | Words (`wc -w`) |
|------------|-----------------|-----------------|
| Before (commit `16ed714`) | 36 | 167 |
| After (this plan)         | 39 | 184 |

The file grew by three lines and seventeen words. The growth is
entirely from wrapping the fetch in `runCli …` / `case result of
…` to route `NotionError` through `dieWithNotionError`; the API
call itself (`search _SearchRequest{…}`) is one token shorter than
before (`search methods _SearchRequest{…}` loses the explicit
`methods` argument). The `Methods (..)` record-field import was
also replaced with an import of `Methods` the type plus
`Notion.V1.Effectful.search`, which is the structural change the
plan optimised for.

### Migration observations

The migration felt easier than anticipated. The only friction points
were mechanical:

- `Notion.V1.Pagination.paginateAll` is `IO`-typed, so the handler
  needed an `Eff`-typed equivalent. The generalised helper
  `paginateAllEff` lives in `NotionCli.Effectful` and is a
  near-mechanical transcription (`IO` → `Eff es`), reusable by any
  subsequent handler that paginates. This is the one piece of
  infrastructure the migration produced that was not already in the
  companion package — a reasonable follow-up is to hoist
  `paginateAllEff` into `notion-client-effectful` itself.

- Name clashes between `Notion.V1` and `Notion.V1.Effectful` are
  the expected cost of matching field names to smart-constructor
  names. In `Search/Handler.hs` the resolution was to stop importing
  `Methods (..)` (record fields) and instead import the type plus
  the effectful `search`; no qualification was needed in this file.
  Other handlers that currently import `Methods (..)` will need the
  same one-line swap.

- `runCli` is monomorphic in the effect row (it always peels
  `[Notion, Error NotionError, IOE]`). That is fine for today's
  migration but will need generalising once a handler wants to
  stack additional effects (e.g. `Reader ResolvedConfig`, `Log`).

- The migration did not reverse the pre-existing decision in
  `docs/plans/completed/notion-cli.md` to keep the CLI on plain
  `IO`: fourteen handlers still take `Methods -> … -> IO ()` and
  are untouched.

### Follow-ups

- **Plan 43 (suggested):** migrate the remaining handlers group-by-group
  (pages, blocks, users, comments, views, file uploads). The
  natural order is by handler complexity — Comment and User are
  similarly simple to Search; Page is the largest and likely last.

- **Plan 44 (suggested):** promote `paginateAllEff` into
  `notion-client-effectful` (as `Notion.V1.Effectful.Pagination`
  or similar) so downstream callers do not reinvent it. Requires a
  minor version bump to `0.2.0.0`.

- **Publish `notion-client-effectful` to Hackage** once plan 43 has
  landed and the constructor set has had a chance to stabilise
  under real load. Until then the package is local-only via
  `cabal.project`.


## Context and Orientation

### The library this plan modifies

The library `notion-client` lives at
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/` (a sibling
repo, not a subdirectory of `notion-cli`). It is a Hackage package at
version `0.7.0.1`
(`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client.cabal`).
The API is declared in
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/src/Notion/V1.hs`
and exposes:

    data Methods = Methods
      { createDatabase        :: CreateDatabase -> IO DatabaseObject
      , retrieveDatabase      :: DatabaseID -> IO DatabaseObject
      , updateDatabase        :: DatabaseID -> UpdateDatabase -> IO DatabaseObject
      , queryDatabase         :: DatabaseID -> QueryDatabase -> IO (ListOf PageObject)
      , retrieveDataSource    :: DataSourceID -> IO DataSourceObject
      , createDataSource      :: DataSources.CreateDataSource -> IO DataSourceObject
      , updateDataSource      :: DataSourceID -> DataSources.UpdateDataSource -> IO DataSourceObject
      , queryDataSource       :: DataSourceID -> DataSources.QueryDataSource -> IO (ListOf PageObject)
      , listDataSourceTemplates
          :: DataSourceID -> Maybe Text -> Maybe Text -> Maybe Natural
          -> IO DataSources.ListTemplatesResponse
      , createPage            :: CreatePage -> IO PageObject
      , retrievePage          :: PageID -> IO PageObject
      , retrievePageFiltered  :: PageID -> [Text] -> IO PageObject
      , updatePage            :: PageID -> UpdatePage -> IO PageObject
      , retrievePageProperty
          :: PageID -> Text -> Maybe Text -> Maybe Natural
          -> IO PropertyItemResponse
      , retrievePageMarkdown  :: PageID -> Maybe Bool -> IO PageMarkdown
      , updatePageMarkdown    :: PageID -> UpdatePageMarkdown -> IO PageMarkdown
      , movePage              :: PageID -> MovePage -> IO PageObject
      , retrieveBlock         :: BlockID -> IO BlockObject
      , updateBlock           :: BlockID -> Blocks.BlockUpdate -> IO BlockObject
      , listBlockChildren     :: ParentID -> Maybe Natural -> Maybe Text -> IO (ListOf BlockObject)
      , appendBlockChildren   :: ParentID -> Blocks.AppendBlockChildren -> IO (ListOf BlockObject)
      , deleteBlock           :: BlockID -> IO BlockObject
      , retrieveUser          :: UserID -> IO UserObject
      , listUsers             :: Maybe Natural -> Maybe Text -> IO (ListOf UserObject)
      , retrieveMyUser        :: IO UserObject
      , search                :: SearchRequest -> IO (ListOf Value)
      , createComment         :: Comments.CreateComment -> IO CommentObject
      , listComments          :: Maybe BlockID -> Maybe Text -> Maybe Natural -> IO (ListOf CommentObject)
      , createView            :: Views.CreateView -> IO ViewObject
      , retrieveView          :: Views.ViewID -> IO ViewObject
      , updateView            :: Views.ViewID -> Views.UpdateView -> IO ViewObject
      , deleteView            :: Views.ViewID -> IO ViewObject
      , listViews             :: Maybe UUID -> Maybe UUID -> Maybe Text -> Maybe Natural -> IO (ListOf ViewObject)
      , queryView             :: Views.ViewID -> Views.QueryView -> IO (ListOf PageObject)
      , listCustomEmojis      :: Maybe Text -> Maybe Text -> Maybe Natural -> IO (ListOf CustomEmoji)
      , createFileUpload      :: FileUploads.CreateFileUpload -> IO FileUploadObject
      , retrieveFileUpload    :: FileUploadID -> IO FileUploadObject
      , sendFileUploadContent :: FileUploadID -> FileUploads.SendFileUpload -> IO FileUploadObject
      , completeFileUpload    :: FileUploadID -> IO FileUploadObject
      , listFileUploads       :: Maybe FileUploadStatus -> Maybe Text -> Maybe Natural -> IO (ListOf FileUploadObject)
      }

Error handling: the `run` helper inside `makeMethods`
(`src/Notion/V1.hs` around line 120) catches `Servant.Client.ClientError`,
tries to parse it as a `NotionError`
(`src/Notion/V1/Error.hs` exports `NotionError` and `parseNotionError`),
and rethrows whichever succeeded. `NotionError` is already a
`Control.Exception.Exception` instance.

### What "effect", "interpret", "`send`" mean in `effectful`

A reader new to `effectful` can use the following glossary; no other
material is required for this plan.

- **Effect (`:: Effect`).** A `GADT` whose constructors describe the
  operations an effect offers. Example from `pgmq-effectful`:

        data Pgmq :: Effect where
          SendMessage :: SendMessage -> Pgmq m MessageId
          ReadMessage :: ReadMessage -> Pgmq m (Vector Message)
          ...

  The `m` parameter is the monad the effect runs in; for operations that
  take callbacks (e.g. a "with-resource" pattern) it appears in the
  constructor's domain, otherwise it is phantom.

- **Dispatch.** `type instance DispatchOf Pgmq = 'Dynamic` selects the
  dispatch strategy. Dynamic dispatch stores the interpreter in the
  effect's runtime representation; static dispatch monomorphises at
  compile time. We will use `'Dynamic`.

- **Smart constructor.** A function `op :: (Eff :> es) => Arg -> Eff es Ret`
  built by `send` from `Effectful.Dispatch.Dynamic`:

        sendMessage :: (Pgmq :> es) => SendMessage -> Eff es MessageId
        sendMessage = send . SendMessage

  Callers invoke `sendMessage`, not `send (SendMessage …)`.

- **Interpreter (`runPgmq`, `runNotion`, …).** A function
  `runPgmq :: … => Pool -> Eff (Pgmq : es) a -> Eff es a` that peels the
  effect off the row by handing each constructor a real implementation:

        runPgmq pool = interpret $ \_ -> \case
          SendMessage msg -> runSession pool (Sessions.sendMessage msg)
          ...

- **`(:>)` vs `(:)`.** `Pgmq :> es` is a constraint saying the row `es`
  contains `Pgmq`. `Pgmq : es` is a row whose *head* is `Pgmq`. An
  interpreter takes `Eff (Pgmq : es) a` (head must be the effect) and
  returns `Eff es a` (head removed).

### How this repository uses `Methods` today

The entry point is `notion-cli-exe/src/NotionCli/Cli.hs:runCli` — it
calls `withNotionClient` (`notion-cli-exe/src/NotionCli/Client.hs`) which
builds `Methods` and hands it to `handleCommand`. `handleCommand` then
passes `methods` down to each `handleXxxCommand` in
`notion-cli-exe/src/NotionCli/Commands/*/Handler.hs`.

The target handler for Milestone 3, `handleSearchCommand`, currently lives
at `notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs` (36 lines).
It imports `Notion.V1 (Methods (..))`, receives `Methods` as its first
argument, and calls `search methods req` exactly once.

### Related in-house references

- `/Users/shinzui/Keikaku/bokuno/libraries/pgmq-hs-project/pgmq-hs/pgmq-effectful/` —
  the reference implementation. Study
  `src/Pgmq/Effectful/Effect.hs`,
  `src/Pgmq/Effectful/Interpreter.hs`, and
  `pgmq-effectful.cabal` before starting Milestone 2.
- `/Users/shinzui/Keikaku/hub/haskell/effectful-project/` — the upstream
  `effectful` monorepo. Relevant docs:
  `docs/effectful-error-guide.md` and `docs/effectful-lift-unlift.md`.

### Repo-level conventions to respect

- GHC 9.12, `default-language: GHC2024`, `cabal-version: 3.0` (in this
  repo) or `3.4` (in `notion-client`).
- `notion-cli/CLAUDE.md` requires running `nix fmt` before every commit.
- `docs/plans/completed/notion-cli.md` (line 72) previously decided to
  keep the CLI on plain `IO`; this plan **does not** reverse that choice.
  Plain `IO` remains the default for handlers that do not opt in. We
  only introduce `effectful` for callers that want it — in particular
  to unblock future reuse of the API from an `effectful`-first service
  (e.g. `notion-hub`).


## Plan of Work

### Milestone 1 — Spike inside `notion-cli`

Before modifying the `notion-client` repo at all, validate the shape of
the effect and interpreter inside this repository. This is a throwaway
prototype whose only purpose is to surface design mistakes before they
cost cross-repo churn.

Scope: add a single new module
`notion-cli-exe/src/NotionCli/Effectful/Spike.hs` that defines a
`Notion` effect with **three** constructors only (`RetrieveMyUser`,
`RetrievePage`, `Search`), the matching smart constructors, a dynamic
interpreter driven by `Methods`, and a tiny `IO ()` demo that uses
`runEff . runNotion methods $ do { u <- retrieveMyUser; …; pure () }`.
Wire the demo to a temporary internal executable stanza
`ntn-spike` in `notion-cli-exe/notion-cli-exe.cabal` that is not
exposed to end users. Add `effectful >=2.5 && <3` and
`effectful-core >=2.5 && <3` to that stanza's `build-depends`.

At the end of this milestone:

- `cabal build ntn-spike` succeeds in the repository root.
- Running `cabal run ntn-spike -- --workspace <ws>` against the "CLI
  Test Database" workspace prints the authenticated user and the first
  five search results, with identical output to an equivalent plain-`IO`
  program.
- The module is marked with a `-- | SPIKE. Do not depend on this module.`
  Haddock warning and is not re-exported.

Acceptance: the code compiles, the run succeeds, and an informal read of
`NotionCli/Effectful/Spike.hs` by the plan author confirms that the
chosen API shape (dynamic dispatch, monolithic effect, hand-written
smart constructors, `Error NotionError` for API errors) is the one to
promote in Milestone 2. If any decision has to be revisited, record it
in the Decision Log and update this plan before proceeding.

### Milestone 2 — Promote to `notion-client-effectful`

Scope: create a new Cabal package inside the `notion-client` repo at
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client-effectful/`
with the full set of operations (one per `Methods` field). Register it
in that repo's top-level `cabal.project` and `mori.dhall`.

Package layout (all paths below are relative to
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client-effectful/`):

    notion-client-effectful/
      notion-client-effectful.cabal
      LICENSE                     (copy of notion-client/LICENSE)
      CHANGELOG.md                (starting 0.1.0.0, 2026-04-17)
      README.md
      src/Notion/V1/Effectful.hs           -- re-export hub
      src/Notion/V1/Effectful/Effect.hs    -- Notion effect + smart constructors
      src/Notion/V1/Effectful/Interpreter.hs -- runNotion

Cabal stanza:

    cabal-version:   3.4
    name:            notion-client-effectful
    version:         0.1.0.0
    synopsis:        Effectful effects for notion-client
    description:
      Effectful effect + default interpreter for shinzui/notion-client.
      See README for usage.
    license:         MIT
    license-file:    LICENSE
    author:          Nadeem Bitar
    maintainer:      nadeem@gmail.com
    category:        Web
    build-type:      Simple
    extra-doc-files: CHANGELOG.md README.md

    common warnings
      ghc-options:
        -Wall -Wcompat -Widentities -Wincomplete-uni-patterns
        -Wincomplete-record-updates -Wredundant-constraints
        -fhide-source-paths -Wmissing-export-lists -Wpartial-fields
        -Wmissing-deriving-strategies

    library
      import: warnings
      exposed-modules:
        Notion.V1.Effectful
        Notion.V1.Effectful.Effect
        Notion.V1.Effectful.Interpreter
      default-extensions:
        DataKinds
        DuplicateRecordFields
        GADTs
        LambdaCase
        OverloadedStrings
        TypeFamilies
        TypeOperators
      build-depends:
        , base            >=4.18 && <5
        , effectful-core  >=2.5  && <3
        , notion-client   >=0.7  && <0.8
        , text            >=2.0  && <2.2
      hs-source-dirs:   src
      default-language: GHC2024

Effect module (`src/Notion/V1/Effectful/Effect.hs`) must export:

- `data Notion :: Effect` with one constructor per `Methods` field. The
  constructors use the **same argument types** as the matching field
  — refer to the type signatures block earlier in this plan. Constructor
  names are the PascalCase form of the field name (e.g. `createPage` →
  `CreatePage`). Where `Methods` has a multi-argument field
  (`retrievePageProperty :: PageID -> Text -> Maybe Text -> Maybe Natural -> …`)
  the constructor takes the same number of arguments in the same order.
- `type instance DispatchOf Notion = 'Dynamic`.
- One smart constructor per field, matching the field's name verbatim.
  For example:

        retrievePage :: (Notion :> es) => PageID -> Eff es PageObject
        retrievePage = send . RetrievePage

        retrievePageProperty
          :: (Notion :> es)
          => PageID -> Text -> Maybe Text -> Maybe Natural
          -> Eff es PropertyItemResponse
        retrievePageProperty pid prop cursor size =
          send (RetrievePageProperty pid prop cursor size)

  **Important:** do **not** hide the original `Notion.V1.Methods`
  fields. A caller importing both `Notion.V1` unqualified and
  `Notion.V1.Effectful` unqualified will observe a name clash on
  every operation (`retrievePage`, `createPage`, …); document in
  `Notion.V1.Effectful`'s Haddock that callers are expected to import
  one of the two modules qualified, mirroring the existing pattern
  in `Notion.V1` where `Pages`, `Databases`, etc. are qualified.

- Haddock: each smart constructor quotes or links to the original
  field's documentation. Keep `{-# DEPRECATED #-}` pragmas in sync
  with the upstream (`queryDatabase` is currently deprecated in favour
  of `queryDataSource`).

Interpreter module (`src/Notion/V1/Effectful/Interpreter.hs`) must export:

    runNotion ::
      (IOE :> es, Error NotionError :> es) =>
      Methods ->
      Eff (Notion : es) a ->
      Eff es a

`runNotion` pattern-matches on each constructor and calls the matching
`Methods` field, wrapped in a helper that catches thrown `NotionError`
and re-throws via `throwError`:

    runNotion methods = interpret $ \_ -> \case
      RetrievePage pid       -> runM (retrievePage methods pid)
      CreatePage cp          -> runM (createPage methods cp)
      Search req             -> runM (search methods req)
      ...
      where
        runM :: (IOE :> es, Error NotionError :> es) => IO a -> Eff es a
        runM action = do
          result <- liftIO (Control.Exception.try action)
          case result of
            Left (ne :: NotionError) -> throwError ne
            Right a                  -> pure a

The re-export hub `src/Notion/V1/Effectful.hs` exposes:

    module Notion.V1.Effectful
      ( -- * Effect
        Notion,
        -- * Interpreter
        runNotion,
        -- * Operations
        retrievePage, createPage, updatePage, …
        -- (every smart constructor, grouped by Notion API section with headings)
      ) where
    import Notion.V1.Effectful.Effect
    import Notion.V1.Effectful.Interpreter

Register the package in `notion-client`'s `cabal.project` by adding
`packages: ./notion-client ./notion-client-effectful ./notion-client-example`
(adjust depending on the existing layout — see Concrete Steps).

Register the package in `notion-client`'s `mori.dhall` by appending a
new `Schema.Package` entry with `name = "notion-client-effectful"` and
`path = Some "./notion-client-effectful"`. Run `mori show` inside
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/` to
confirm the package is recognised.

At the end of this milestone:

- `cabal build notion-client-effectful` succeeds in the
  `notion-client` repo.
- `mori show` in the `notion-client` repo lists
  `notion-client-effectful` among the packages.
- `notion-client-effectful/README.md` documents the import pattern and
  shows the `demo` example from the Purpose / Big Picture section.
- `CHANGELOG.md` contains a `0.1.0.0 - 2026-04-17` entry describing
  the initial release.

Acceptance: `cabal haddock notion-client-effectful` produces
documentation with a "Methods" section listing every API operation, and
`ghci` inside that project can `:t retrievePage` to produce the
expected `(Notion :> es) => PageID -> Eff es PageObject` signature.

### Milestone 3 — Migrate `handleSearchCommand`

Scope: inside this repository (`notion-cli`), replace the body of
`notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs` with an
`Eff`-typed implementation built on `Notion.V1.Effectful`, without
changing the function's external signature. Specifically:

1. Add `notion-client-effectful`, `effectful`, and `effectful-core` to
   `notion-cli-exe/notion-cli-exe.cabal`'s `library` stanza.
2. Introduce a new module
   `notion-cli-exe/src/NotionCli/Effectful.hs` that exports a small
   `runCli ::
     Methods -> Eff (Notion : Error NotionError : IOE : '[]) a -> IO (Either NotionError a)`
   helper so every migrating handler has one idiomatic way to start an
   `Eff` stack. Return `IO (Either NotionError a)` so handlers can map
   `Left` into the existing `exitFailure` path.
3. Rewrite `handleSearchCommand` so its body is:

        handleSearchCommand :: Methods -> SearchCommand -> IO ()
        handleSearchCommand methods (Search opts) = do
          result <- runCli methods $ do
            req <- pure (buildSearchRequest opts)
            search req
          case result of
            Right found    -> printSearchResults found
            Left notionErr -> dieWithNotionError notionErr

   (Exact control flow will track whatever the current handler does;
   the point is that the body is `Eff`-typed, not that it adopts a
   new error story. `printSearchResults` stays in `IO` and is invoked
   after the `Eff` block finishes.)

4. Remove the import `import Notion.V1 (Methods (..))` from
   `Search/Handler.hs`; replace with
   `import Notion.V1.Effectful (Notion, search)` and `import Notion.V1 (Methods)`
   (the **type**, not the record fields).

5. Run `cabal build notion-cli-exe` and `cabal test notion-cli-test`
   from the repo root.

At the end of this milestone:

- `ntn search <query> --workspace <ws>` produces identical output to
  the current master-branch build, verified by running both binaries
  against the same workspace and diffing stdout.
- `handleSearchCommand` no longer mentions `Methods (..)` record
  fields; only the type.
- The test suite passes (`cabal test notion-cli-test`).

Acceptance: diff `ntn search "plan 42" -w <ws>` before and after on
the "CLI Test Database" workspace; the diff is empty.

### Milestone 4 — Documentation

Scope: update three documents.

1. `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/README.md`
   gains a new `## Usage with effectful` section immediately after
   the existing "Creating a page with markdown" block. The section
   shows the same example as this plan's Purpose / Big Picture and
   points to `notion-client-effectful/README.md` for the full API.

2. `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client-effectful/README.md`
   is created from scratch. It covers: package purpose, import
   pattern ("import `Notion.V1.Effectful` qualified if you also
   import `Notion.V1`"), error handling (`Error NotionError`), and
   the minimum viable `main :: IO ()` shown in the Purpose / Big
   Picture section.

3. `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client-effectful/CHANGELOG.md`
   contains the initial entry:

        # 0.1.0.0 - 2026-04-17

        * Initial release: `Notion` effect and `runNotion` interpreter
          covering every `Notion.V1.Methods` field at the time of
          release (notion-client 0.7.x).

Acceptance: the three files exist at the paths above, each contains
the required content, and `cabal sdist notion-client-effectful`
succeeds without warnings about missing `extra-doc-files`.

### Milestone 5 — Retrospective

Write an entry in Outcomes & Retrospective of this plan. The entry
must include:

1. The line count and token count (to `wc -l` / `wc -w`) of
   `notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs` before
   and after migration.
2. One concrete observation about how the migration felt (easy/hard,
   what friction remained) — this is the signal for whether to do
   any further handlers.
3. A list of follow-up tasks if any (each with a suggested plan number
   at the time of writing).


## Concrete Steps

All commands in this section assume you are at the repository root
`/Users/shinzui/Keikaku/bokuno/notion-cli` unless noted otherwise. The
`notion-client` repo is referred to by its absolute path
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`.

### Setup — environment sanity check

    $ cabal --version
    cabal-install version 3.12.x
    compiled using version 3.12.x of the Cabal library

    $ ghc --version
    The Glorious Glasgow Haskell Compilation System, version 9.12.x

    $ ls notion-cli-exe/src/NotionCli/Commands/Search
    Handler.hs  Parser.hs  Print.hs  Types.hs

If `cabal` or `ghc` are not available, enter the Nix dev shell:

    $ nix develop
    (you should land in a shell where the versions above are available)

### Milestone 1 — Spike

1. Create the directory and module:

        $ mkdir -p notion-cli-exe/src/NotionCli/Effectful
        $ touch notion-cli-exe/src/NotionCli/Effectful/Spike.hs

2. Paste the minimal effect + interpreter into `Spike.hs` (use the
   code shapes from `pgmq-effectful` as reference; only three
   constructors are required at this stage).

3. Add a temporary executable stanza to
   `notion-cli-exe/notion-cli-exe.cabal`:

        executable ntn-spike
          import:           common
          main-is:          Main.hs
          hs-source-dirs:   app-spike
          build-depends:
            , base
            , effectful        >=2.5 && <3
            , effectful-core   >=2.5 && <3
            , notion-cli-exe
            , text

   And create `notion-cli-exe/app-spike/Main.hs` that wires
   `ResolvedConfig` + `Methods` into the spike.

4. Build and run:

        $ nix fmt
        $ cabal build ntn-spike
        $ cabal run ntn-spike -- --workspace "CLI Test Database"

   Expected: prints the authenticated user's email and a short list of
   search results (e.g. "plan 42" or whatever query you hard-code into
   the spike).

5. Commit:

        $ git add notion-cli-exe/src/NotionCli/Effectful/Spike.hs \
                  notion-cli-exe/app-spike notion-cli-exe/notion-cli-exe.cabal
        $ git commit -m "$(cat <<'EOF'
        spike: prototype Notion effect for effectful integration

        Adds a throwaway ntn-spike executable that exercises a minimal
        Notion effect (three operations) driven by the existing Methods
        record. Validates the interpreter shape before promoting to a
        companion package in plan 42 milestone 2.

        ExecPlan: docs/plans/42-notion-client-effectful-wrapper.md
        EOF
        )"

### Milestone 2 — Promote to `notion-client-effectful`

All commands below run inside
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`.

1. Scaffold the package directory:

        $ mkdir -p notion-client-effectful/src/Notion/V1/Effectful
        $ cp LICENSE notion-client-effectful/LICENSE

2. Write `notion-client-effectful/notion-client-effectful.cabal`
   following the stanza in Plan of Work.

3. Write the three source modules:

   - `notion-client-effectful/src/Notion/V1/Effectful/Effect.hs` with the
     full `Notion` GADT, `DispatchOf` instance, and every smart
     constructor.
   - `notion-client-effectful/src/Notion/V1/Effectful/Interpreter.hs`
     with `runNotion`.
   - `notion-client-effectful/src/Notion/V1/Effectful.hs` with grouped
     re-exports.

4. Update `cabal.project` in the `notion-client` repo to include the
   new package. If `cabal.project` does not exist, create it:

        packages: ./ ./notion-client-effectful ./notion-client-example

5. Update `mori.dhall` in the `notion-client` repo: append
   `Schema.Package` entry for `notion-client-effectful`. Run
   `mori show` to confirm. Expected fragment in output:

        • notion-client-effectful  library  haskell  notion-client-effectful/
          Effectful effects for notion-client

6. Build and test:

        $ cabal build notion-client-effectful
        $ cabal haddock notion-client-effectful

   Expected: haddock HTML lists a "Operations" section with every
   smart constructor.

7. Commit inside the `notion-client` repo (this is a **separate** git
   repository — commits here do not go in `notion-cli`'s history):

        $ git add notion-client-effectful mori.dhall cabal.project
        $ git commit -m "$(cat <<'EOF'
        Add notion-client-effectful companion package

        Introduces Notion effect, smart constructors, and runNotion
        interpreter built on the existing Methods record. Requires
        IOE and Error NotionError effects; other ClientError values
        remain IO exceptions.

        Tracked by notion-cli plan 42.
        EOF
        )"

   **Note:** the `ExecPlan:` git trailer points to
   `docs/plans/42-notion-client-effectful-wrapper.md` which lives in
   the `notion-cli` repo, not `notion-client`. Include the trailer
   anyway so cross-repo history remains discoverable — the path is
   understood relative to the plan's owning repo.

### Milestone 3 — Migrate Search

Back in `/Users/shinzui/Keikaku/bokuno/notion-cli`:

1. Add build-depends to `notion-cli-exe/notion-cli-exe.cabal`'s
   `library` stanza:

        , effectful                 >=2.5 && <3
        , effectful-core            >=2.5 && <3
        , notion-client-effectful   >=0.1 && <0.2

2. If `notion-client-effectful` is not yet on Hackage, add a
   `source-repository-package` stanza or a `packages:` entry to this
   repo's `cabal.project` pointing at the local checkout:

        packages: ./notion-cli-core ./notion-cli-exe

        source-repository-package
          type: git
          location: file:///Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client
          subdir: notion-client-effectful

   (Prefer a local `cabal.project.local` if the developer is iterating
   on the package.)

3. Create `notion-cli-exe/src/NotionCli/Effectful.hs` exporting the
   `runCli` helper described in Plan of Work.

4. Replace the body of
   `notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs`. Keep
   the existing `handleSearchCommand :: Methods -> SearchCommand -> IO ()`
   signature.

5. Delete the spike (`Spike.hs`, `app-spike/`, and the `ntn-spike`
   stanza) once the real migration compiles. Plan 42 is the only
   caller and the spike has served its purpose.

6. Build, test, run:

        $ nix fmt
        $ cabal build notion-cli-exe
        $ cabal test notion-cli-test
        $ cabal run ntn -- search "plan 42" -w "CLI Test Database" > after.txt
        $ git stash                                # temporarily revert to master
        $ cabal run ntn -- search "plan 42" -w "CLI Test Database" > before.txt
        $ git stash pop
        $ diff before.txt after.txt && echo "identical"

   Expected: `identical`.

7. Commit (in the `notion-cli` repo):

        $ git add notion-cli-exe
        $ git commit -m "$(cat <<'EOF'
        Migrate handleSearchCommand to notion-client-effectful

        Replaces the IO-based body with an Eff-typed computation using
        the Notion effect. handleSearchCommand keeps its IO ()
        signature; internal calls now go through search :: Notion :> es.

        Output byte-identical to the previous implementation, verified
        by diffing stdout against master for the same query.

        ExecPlan: docs/plans/42-notion-client-effectful-wrapper.md
        EOF
        )"

### Milestone 4 — Documentation

1. Edit `notion-client/README.md` (in the `notion-client` repo) and
   `notion-client/notion-client-effectful/README.md`.

2. Create `notion-client/notion-client-effectful/CHANGELOG.md`.

3. Verify `cabal sdist notion-client-effectful` builds a clean tarball:

        $ cabal sdist notion-client-effectful
        Wrote tarball sdist to
          dist-newstyle/sdist/notion-client-effectful-0.1.0.0.tar.gz

4. Commit in the `notion-client` repo.

### Milestone 5 — Retrospective

1. Run:

        $ wc -l notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs

   against master and against the migrated tree. Record both numbers
   in Outcomes & Retrospective.

2. Write the retrospective entry in this file's Outcomes &
   Retrospective section. Commit the edit (in `notion-cli`) with
   trailer `ExecPlan: docs/plans/42-notion-client-effectful-wrapper.md`.


## Validation and Acceptance

A reader who has never seen this plan before must be able to verify
the work by running the following, in order, from
`/Users/shinzui/Keikaku/bokuno/notion-cli`:

1. **Package build — the companion library compiles.**

        $ cabal build notion-client-effectful
        Build profile: ...
        [ 1 of 3] Compiling Notion.V1.Effectful.Effect
        [ 2 of 3] Compiling Notion.V1.Effectful.Interpreter
        [ 3 of 3] Compiling Notion.V1.Effectful
        Linking library notion-client-effectful-0.1.0.0

2. **Haddock — every smart constructor is documented.**

        $ cabal haddock notion-client-effectful
        $ open $(cabal list-bin notion-client-effectful --haddock)

   Expected: the HTML page's "Operations" section lists at least
   35 functions, one per `Methods` field.

3. **End-to-end — the migrated handler round-trips against a real
   workspace.** Requires `NOTION_TOKEN` in the shell and the "CLI
   Test Database" workspace registered (`ntn alias list -w "CLI Test Database"`
   returns at least one alias).

        $ ntn search "anything" -w "CLI Test Database"
        (prints the same results as the pre-migration binary)

4. **Behavioural equivalence — diff before/after.** Follow the
   `git stash` / `diff` sequence in Milestone 3 step 6. Expected:
   empty diff.

5. **Error path — NotionError surfaces through the Error effect.**
   Feed an obviously-bogus page ID and confirm the command exits
   with a non-zero status and prints a `NotionError`-shaped message
   (whatever `dieWithNotionError` chooses to print), not a stack
   trace:

        $ ntn page get 00000000-0000-0000-0000-000000000000 -w "CLI Test Database"
        ntn: NotionError … "Could not find page with ID …"
        $ echo $?
        1

   (Until Milestone 3 only touches `search`, the same assurance for
   `ntn page get` is a stretch goal; Search does not typically error
   in a way that surfaces `NotionError`, so for the plan-defined
   acceptance this step is optional.)


## Idempotence and Recovery

Every milestone is additive until Milestone 3 step 5 (deleting the
spike). Re-running the build commands after a successful milestone is
safe — `cabal build` is incremental. The spike deletion is the only
destructive step; it is recoverable via `git revert` because the
commit introducing the spike has been isolated.

If Milestone 2 reveals that `runNotion`'s signature needs to change
(e.g., add a `Reader ClientEnv` effect), amend the plan, note the
change in Decision Log, and re-run Milestone 2 — the package is not
on Hackage yet so version 0.1.0.0 is re-usable until the first
publish.

`mori.dhall` edits in the `notion-client` repo are safe to re-run:
adding the same `Schema.Package` entry twice produces a parse error
that `mori show` will report, prompting a manual fix; `mori` does not
write anything back to disk.

If the package accidentally ends up on Hackage before the API is
stable, freeze further uploads by commenting out the `version`
bump in `CHANGELOG.md` and iterate on a `-alpha` suffix
(`0.1.0.0-alpha`) locally. Do not force-push or yank without prior
discussion.


## Interfaces and Dependencies

New dependencies introduced by this plan:

- `effectful-core` `>=2.5 && <3` — pure effect-system core, no IO
  integration. Used by `notion-client-effectful` itself and by
  `notion-cli-exe`.
- `effectful` `>=2.5 && <3` — IOE-enabled wrapper around
  `effectful-core`. Used only by `notion-cli-exe` (and by the spike
  during Milestone 1).
- `notion-client-effectful` — new internal package; version `0.1.0.0`.

Types, interfaces, and function signatures that must exist at the end
of each milestone:

**After Milestone 1**, in `notion-cli-exe/src/NotionCli/Effectful/Spike.hs`:

    data Notion :: Effect where
      RetrieveMyUser :: Notion m UserObject
      RetrievePage   :: PageID -> Notion m PageObject
      Search         :: SearchRequest -> Notion m (ListOf Value)

    type instance DispatchOf Notion = 'Dynamic

    retrieveMyUser :: (Notion :> es) => Eff es UserObject
    retrievePage   :: (Notion :> es) => PageID -> Eff es PageObject
    search         :: (Notion :> es) => SearchRequest -> Eff es (ListOf Value)

    runNotion
      :: (IOE :> es, Error NotionError :> es)
      => Methods -> Eff (Notion : es) a -> Eff es a

**After Milestone 2**, in
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client-effectful/src/Notion/V1/Effectful/Effect.hs`:

The `Notion` GADT has exactly one constructor per `Methods` field.
Constructor names and argument types match the signatures block in
Context and Orientation. A smart constructor with the same name as
the original `Methods` field exists for each.

In `…/Interpreter.hs`:

    runNotion
      :: (IOE :> es, Error NotionError :> es)
      => Methods -> Eff (Notion : es) a -> Eff es a

**After Milestone 3**, in `notion-cli-exe/src/NotionCli/Effectful.hs`:

    runCli
      :: Methods
      -> Eff (Notion : Error NotionError : IOE : '[]) a
      -> IO (Either NotionError a)

    dieWithNotionError :: NotionError -> IO a

And `NotionCli.Commands.Search.Handler.handleSearchCommand` retains
its signature:

    handleSearchCommand :: Methods -> SearchCommand -> IO ()
