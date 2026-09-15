---
id: 49
slug: upgrade-notion-cli-to-notion-client-0-8-and-adopt-its-new-apis
title: "Upgrade notion-cli to notion-client 0.8 and adopt its new APIs"
kind: exec-plan
created_at: 2026-09-15T16:48:42Z
intention: "intention_01m2jz7thaebt88t7cwx0xy70e"
provenance:
  created_by:
    model: "gpt-5.6-sol"
    harness: "codex-cli"
    at: 2026-09-15T16:48:42Z
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T17:01:37Z
      mode: "implement"
      note: "Began implementation and verified the 0.8 release baseline"
---

# Upgrade notion-cli to notion-client 0.8 and adopt its new APIs

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.


## Purpose / Big Picture

`ntn` is pinned to a pre-release-era `notion-client` commit and constrains both
`notion-client` packages to their old major versions. The newly tagged
`notion-client-0.8.0.0` release changes several types that `ntn` constructs or pattern
matches, so changing only the source pin does not compile. It also adds capabilities that
remove local decoding workarounds and make the CLI safer: typed search/query results,
automatic retry of rate limits and transient service failures, a bounded request timeout,
request-completeness metadata, safer comment and block-update request types, and complete
code-language handling.

After this plan is implemented, `ntn` builds and tests against the exact Hackage releases
`notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`.
Workspace search can sort by relevance and cannot crash on partial or future result shapes;
data-source queries display pages and nested data sources and do not silently claim that a
server-truncated result set is complete; comment creation supports Notion's inline Markdown
body; and the HTTP client retries documented transient failures while reporting typed error
codes and request IDs. A user can observe the upgrade with `ntn search QUERY --sort relevance`,
`ntn datasource query DATA_SOURCE`, and `ntn comment add PAGE --markdown '...formatted...'`.
The repository's Nix flake also gains a check that really runs the Tasty test suite, so
`nix flake check -L` is the repeatable acceptance command for this and future dependency
upgrades.


## Progress

Use a checklist to summarize granular steps. Every stopping point must be documented here,
even if it requires splitting a partially completed task into two ("done" vs. "remaining").
This section must always reflect the actual current state of the work.

- [x] **M1 — Resolve and compile against 0.8.** Resolve the Hackage release and update Cabal bounds, migrate
      every construction or match broken by the new public types, and make the Tasty suite a
      real flake check. Acceptance: `nix build .#notion-cli-exe -L` and `nix flake check -L`
      finish successfully against the hashed Hackage releases.
  - [x] (2026-09-15 17:01Z) Reverified Hackage releases and upstream tags, then reproduced the
        expected first 0.8 compile failure at `MeetingNotesBlock.children` with the read-only
        override build.
  - [x] (2026-09-15 17:20Z) Removed the Notion Git/local source inputs, resolved
        `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0` with hashed
        `callHackageDirect` derivations, migrated the compile-breaking public types, and added
        the flake test check. `nix build .#notion-cli-exe -L` and `nix flake check -L` pass; the
        latter runs all 169 existing Tasty tests.
- [x] **M2 — Consume typed search results and relevance sort.** Remove the raw-JSON parsing
      workaround from all three search call sites, handle full, partial, and unknown results,
      and add `--sort relevance`. Acceptance: unit fixtures cover every result constructor and
      `ntn search --help` documents the three sort choices.
  - [x] (2026-09-15 17:40Z) All search entry points consume `PageOrDataSource` directly;
        relevance/ascending/descending are typed CLI choices. Fixtures cover all five result
        constructors and prove that partial results remain alias-selectable while unknown
        results preserve JSON and are excluded explicitly.
- [x] **M3 — Use typed data-source updates and completeness-aware queries.** Migrate schema
      mutations to `PropertyUpdate`, render the page-or-data-source query union, and use or
      explicitly react to `request_status`. Acceptance: simulated pagination proves that an
      incomplete response is either continued safely or reported, never silently truncated.
  - [x] (2026-09-15 17:40Z) Schema mutations use `PropertyUpdate`; query output covers the full
        union. Compatible unlimited queries use `collectAllDataSourceRows`; explicit-sort,
        top-level-OR, and future-filter fallbacks reject `request_status: incomplete`. Fake
        pages cover normal pagination, window advancement/deduplication, fallback refusal, and
        `CannotMakeProgress`; encoder fixtures cover add/rename/remove/options.
- [x] **M4 — Adopt the configured runtime, Markdown comments, and new code languages.** Give
      every CLI request the 0.8 runtime's 60-second timeout and retry policy, improve error
      messages with typed codes/request IDs, add Markdown comment bodies, and centralize all
      code-language parsing/rendering. Acceptance: pure tests cover configuration, error text,
      comment mode, and all new languages.
  - [x] (2026-09-15 17:40Z) `withNotionClient` uses `makeMethodsWithEnv defaultClientConfig`;
        typed error text includes request IDs; comment add supports `--markdown`; one shared
        language module covers all named constructors and preserves unknown labels. Pure tests
        cover each behavior and all named languages.
- [x] **M5 — Document and exercise the upgraded CLI.** Update help and agent-facing command
      guidance, run all automated checks, and perform credentialed smoke tests when a Notion
      test workspace is available. Acceptance: existing commands remain compatible and the new
      behaviors are visible from help and live command output.
  - [x] (2026-09-15 17:45Z) Updated README, database guidance, and the embedded assistant prompt;
        verified search, comment, and data-source help output without credentials.
  - [x] (2026-09-15 17:50Z) Final `nix fmt`, `nix build .#notion-cli-exe -L`,
        `nix flake check -L`, and `git diff --check` pass. The flake check runs all 202 tests.
        Added ADR 0001 for the durable Hackage dependency-source rule.
  - [x] (2026-09-15 18:04Z) After test credentials and disposable resource IDs became
        available, credentialed smokes passed: relevance search returned 78 results, an explicit
        data source from the test database returned exactly three rows under `--limit 3`, and a
        Markdown comment was created on the test page with a full response.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence.

- Surprise: `callHackageDirect.sha256` expects the unpacked package hash, not the raw tarball
  hash shown by a plain download. `nix-prefetch-url --unpack` produced the accepted hashes
  `09nn353ribgcgvxw8r5h9hwb26va8hgcj0zf0djj4jvywdw2bb9n` and
  `0cv9irx8v1lzpn2ssmnnmkzvlbq49ihswm08fqkns7jb5nw8as43`.
  Evidence: Nix rejected the raw hashes with a fixed-output mismatch, then fetched and compiled
  both packages after the unpacked hashes were installed.

- Surprise: enabling a real test derivation exposed one intentionally stale assertion: an
  unknown Markdown fence now becomes `OtherLanguage "dogescript"`, as required by 0.8, rather
  than `PlainText`.
  Evidence: the first `nix flake check -L` ran 169 tests and failed only that assertion; after
  updating it to the new lossless behavior, all 169 passed.

- Surprise: the registered local Baikai checkout had independently removed its deprecated
  record base aliases and constructor-style interactive request API, so rebuilding the complete
  executable also required the mechanical replacements `emptyModel`/`emptyContext`/`emptyOptions`
  and `interactiveLaunchRequest`.
  Evidence: the first full compile failed at `_Model` and then at a term-level
  `InteractiveLaunchRequest`; Mori source for `mori://shinzui/baikai/packages/baikai` documented
  the replacements. Baikai remains a local Cabal package and its Hackage migration is outside
  this plan.

- Surprise: the supplied test database contains 16 data sources, so the database-to-data-source
  convenience path correctly refused to guess and printed the candidates. The live query smoke
  selected the first returned data-source ID explicitly and then returned the requested three
  rows.
  Evidence: querying the database ID exited with the documented multi-source disambiguation;
  querying the concrete data-source ID succeeded.


## Decision Log

Record every decision made while working on the plan.

- Decision: Treat this as a downstream `notion-cli` migration, not another change to the
  `notion-client` repository.
  Rationale: Mori reports `mori://shinzui/notion-cli` as the only registered dependent of
  `mori://shinzui/notion-client/packages/notion-client` and
  `mori://shinzui/notion-client/packages/notion-client-effectful`. Its `flake.nix` is pinned to
  `7b52159`, while the library repository itself is already versioned and tagged at 0.8.
  Date: 2026-09-15

- Decision: Resolve the released packages from Hackage, pinning their archive hashes in Nix, and
  set Cabal bounds to the matching major ranges. Do not use the registered local dependency
  checkout through `cabal.project`.
  Rationale: `git ls-remote --tags` verifies that annotated tag `v0.8.0.0` dereferences to that
  commit. Hackage publishes `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`; the
  implementation uses `callHackageDirect` with prefetched hashes for reproducible Nix builds.
  The user explicitly required Hackage resolution and removal of the optional local packages
  from `cabal.project`. The bounds become `notion-client >=0.8 && <0.9` and
  `notion-client-effectful >=0.2 && <0.3`.
  Date: 2026-09-15

- Decision: Adopt 0.8 features that strengthen or naturally extend existing CLI commands, and
  defer wholly new command families.
  Rationale: Typed search/query results, completeness-aware pagination, property updates,
  Markdown comments, code languages, retries, timeout, and error metadata have direct owners in
  current modules. OAuth, meeting-note creation/query, asynchronous page tasks, and the complete
  typed view-configuration surface would require new workflows and deserve separate ExecPlans.
  Date: 2026-09-15

- Decision: Preserve partial and unknown search/query results in output instead of filtering
  them away.
  Rationale: The 0.8 result union exists so a new or permission-reduced Notion object does not
  fail an entire response. Dropping its non-full constructors would recreate the old data-loss
  bug at the CLI layer. Human output will label these entries and JSON output will preserve all
  available identifiers or raw values.
  Date: 2026-09-15

- Decision: Keep the default package build fast, but add a separate flake check that applies
  `doCheck` to `notion-cli-exe`.
  Rationale: `nix/haskell-overlay.nix` intentionally wraps the normal package in `dontCheck`, so
  the current `nix build` compiles without running Tasty. A `checks.notion-cli-test` derivation
  makes `nix flake check` meaningful without slowing the package used by `nix run` and system
  configurations.
  Date: 2026-09-15

- Decision: Use `collectAllDataSourceRows` only for unlimited queries without caller sorts and
  with an absent, property, timestamp, or top-level `And` filter. Preserve ordinary pagination
  for explicit limits and incompatible filters/sorts, but fail an unlimited fallback response
  when its request status is incomplete.
  Rationale: The library helper must own its created-time sort and cannot safely inject its
  window bound into a top-level `Or`. Explicit limits promise a prefix, while an unlimited
  command promises completeness and must not silently weaken that promise.
  Date: 2026-09-15


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original purpose. Before marking the plan complete,
distill durable project context from the Decision Log, Surprises & Discoveries, and
this section into docs/adr/. Keep task-local execution details here.

- Milestone 1 outcome: the normal executable and the newly meaningful flake test check are green
  against Hackage `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. The compile-driven
  migration also removed duplicate language tables in favor of the first shared implementation,
  and made response printers total for the new open-ended variants. Feature-specific tests and
  the remaining runtime/query behavior are still pending.

- Milestones 2–4 outcome: 33 focused tests were added, increasing the suite from 169 to 202.
  Search and query unions are lossless, unsafe unlimited truncation is visible, mutation payloads
  use narrow request types, runtime defaults are active, Markdown comments are opt-in, and code
  language conversion has one exhaustive owner. Final documentation validation and live-smoke
  disposition remain.

- Completion outcome: all five milestones are complete. The normal executable build and all
  flake checks pass, the three changed help surfaces advertise the new behavior, active source
  contains neither `parseSearchResults` nor legacy `Blocks.BlockUpdate`, and `cabal.project`
  contains no local Notion client package path. Credentialed relevance-search, bounded-query, and
  Markdown-comment smokes also pass. The Hackage source rule
  is distilled in `docs/adr/0001-resolve-released-notion-client-packages-from-hackage.md`; the
  remaining decisions are dependency-version-specific and stay in this plan.


## Context and Orientation

The repository root is the directory containing `flake.nix`, `cabal.project`,
`notion-cli-core/`, and `notion-cli-exe/`. `notion-cli-core` contains reusable configuration,
alias, and Markdown logic. `notion-cli-exe` contains the `ntn` command parser, handlers,
printers, and the Tasty unit-test suite. All paths in this plan are relative to that root.

The dependency is registered as `mori://shinzui/notion-client`. Its two public packages are
`mori://shinzui/notion-client/packages/notion-client` and
`mori://shinzui/notion-client/packages/notion-client-effectful`. Before this migration the source
was fetched by `notion-client-src` in `flake.nix`, converted to Nix packages in
`nix/haskell-overlay.nix`, and passed into that overlay from `flake.module.nix`. The implemented
configuration removes that input and resolves the two released archives with hashed
`callHackageDirect` definitions. `cabal.project` contains no local Notion package paths.
`notion-cli-core/notion-cli-core.cabal` and both the library and test components of
`notion-cli-exe/notion-cli-exe.cabal` constrain the core package. The executable library also
constrains `notion-client-effectful`.

The pre-migration pin, commit `7b52159`, described itself as `v0.7.0.1-2-g7b52159`. The remote
`v0.8.0.0` tag dereferences to commit
`73432e2935efb6e0853b250502cddfde91a88761`. Before the Hackage-source decision, a read-only
override build using

```bash
nix build .#notion-cli-exe \
  --override-input notion-client-src github:shinzui/notion-client/v0.8.0.0 \
  --no-link -L
```

successfully built both released library packages, then failed in
`notion-cli-core/src/NotionCli/Markdown/Chunk.hs`:

```text
Constructor ‘MeetingNotesBlock’ does not have field ‘children’
118 | MeetingNotesBlock {children = cs} -> cs
```

That error is the first compile barrier, not the complete migration inventory. The following
current modules also construct changed records or exhaustively match changed sums:

* `notion-cli-core/src/NotionCli/Markdown/Chunk.hs` treats meeting-note child IDs as nested
  `BlockContent`. In 0.8, `MeetingNotesBlock.meetingChildren` is metadata containing three
  optional IDs, not recursively embedded blocks, so its recursive contribution is zero.
* `notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs` and
  `notion-cli-exe/src/NotionCli/Commands/Block/Handler.hs` each maintain a code-language parser;
  `notion-cli-exe/src/NotionCli/Commands/Page/Print.hs` maintains a renderer. Version 0.8 adds 18
  named languages and `OtherLanguage Text`.
* `notion-cli-exe/src/NotionCli/Commands/DataSource/SchemaParse.hs` and unit fixtures construct
  `PropertySchema` and `SelectOption` values. Every schema now has `schemaDescription`, and each
  option now has `description`. Existing option updates must preserve descriptions.
* `notion-cli-exe/src/NotionCli/Commands/Block/Handler.hs` sends the removed `BlockUpdate`
  wrapper. Version 0.8 requires `BlockUpdatePayload` with a constrained `BlockUpdateContent`;
  `blockUpdateFromContent` performs the safe conversion.
* `notion-cli-exe/src/NotionCli/Commands/Comment/Handler.hs` constructs three independent comment
  fields and assumes `createComment` returns a full `CommentObject`. Version 0.8 uses mutually
  exclusive `CommentTarget`/`CommentContent` sums and returns `CommentResponse`, which may be
  full or only an ID.
* `notion-cli-exe/src/NotionCli/Commands/Search/Handler.hs`,
  `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`, and
  `notion-cli-exe/src/NotionCli/Commands/Alias/Handler.hs` assume `search` returns raw `Value`s,
  then rebuild an artificial `ListOf` and call the removed `parseSearchResults`. Version 0.8
  returns `ListOf PageOrDataSource` directly. `SearchSort` is now a sum with
  `SearchByLastEditedTime` and `SearchByRelevance`.
* `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` sends nested `Maybe` property
  updates and assumes queries return only full pages. Version 0.8 uses `PropertyUpdate` and
  returns the same `PageOrDataSource` union as search.
* `notion-cli-exe/src/NotionCli/Effectful.hs` concatenates `NotionError.code` as `Text`; the field
  is now `APIErrorCode`. `apiErrorCodeText` renders it, and `requestId` provides useful support
  context.

A **partial result** is a response that carries only the object's kind, ID, and sometimes a
small property map because the integration lacks permission for the full object. An **unknown
result** carries raw JSON for an object shape introduced after this client. An **incomplete
request status** means Notion stopped a query at its per-query result limit (currently 10,000)
even though more objects matched. These are successful responses, so the CLI must not turn them
into crashes or silent omissions.

No `docs/adr/` directory exists in `notion-cli`; scanning `docs/` found no local ADR corpus.
The relevant decisions are in the dependency repository. Mori currently registers no ADR bundle
for `mori://shinzui/notion-client`, so artifact-level ADR URIs are pending; under the repository's
cross-reference policy they are identified by the canonical project URI together with these
project-relative paths:

* `mori://shinzui/notion-client`, `docs/adr/1-tolerant-response-decoders.md`: callers must preserve
  unknown response variants instead of reintroducing decoder failures or silent loss.
* `mori://shinzui/notion-client`, `docs/adr/2-client-runtime-retry-policy-and-typed-errors.md`: the
  shared runtime retries only documented transient error codes and distinguishes Notion JSON
  errors, non-JSON HTTP failures, timeouts, and invalid paths.
* `mori://shinzui/notion-client`,
  `docs/adr/4-full-or-partial-responses-and-request-only-types.md`: result unions retain partial
  objects, while comment and block mutations use request-only types that cannot express invalid
  combinations.
* `mori://shinzui/notion-client`,
  `docs/adr/7-effectful-package-mirrors-methods-in-lockstep.md`: the effectful package must move to
  its 0.2 major range with the core package's 0.8 range.


## Plan of Work

### Milestone 1 — Pin the release and restore a green build

First make the releases explicit, reproducible dependencies. Remove the `notion-client-src`
flake input and any optional local Notion packages from `cabal.project`. Define
`notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0` with `callHackageDirect` and hashes
from `nix-prefetch-url --unpack`. Update all three `notion-client` Cabal bounds to
`>=0.8 && <0.9` and the executable library's `notion-client-effectful` bound to
`>=0.2 && <0.3`.

Perform the mechanical type migration before adding user-visible behavior. In
`notion-cli-core/src/NotionCli/Markdown/Chunk.hs`, count a `MeetingNotesBlock` as a leaf. In
`notion-cli-exe/src/NotionCli/Commands/Block/Handler.hs`, replace `Blocks.BlockUpdate` with
`blockUpdateFromContent` and a `BlockUpdatePayload`, retaining the current friendly rejection for
non-updatable block types. In the comment handler, construct `CommentRichText` plus either
`mkCreateComment` or `mkReplyComment`; update the printers to accept `CommentResponse` and render
the partial case by ID. In schema builders and fixtures, initialize new descriptions to `Nothing`
and preserve descriptions when changing an existing option. Add cases for `UnknownSchema`, new
schema types, `UnknownViewType`, new property/rollup fallbacks, and `OtherLanguage` anywhere an
existing total-looking match would otherwise become partial.

Expose a real test derivation in `flake.module.nix` as
`checks.notion-cli-test = pkgs.haskell.lib.doCheck haskellPackages.notion-cli-exe`; leave the normal
package's `dontCheck` wrapper intact. Build and run the check. At the end of this milestone the CLI
has no new behavior yet, but the release pin, executable, and complete test suite agree.

### Milestone 2 — Replace raw search parsing with the typed result union

Delete imports and calls to `parseSearchResults` from the Search, DataSource, and Alias handlers.
Their pagination functions now return `Vector SearchResult` directly. Replace the free-form
`sortDirection :: Maybe Text` in `notion-cli-exe/src/NotionCli/Commands/Search/Types.hs` with a
small CLI enum whose values are relevance, ascending last-edited time, and descending last-edited
time. Parse it with `eitherReader` in `Search/Parser.hs`; translate it to
`SearchByRelevance` or `SearchByLastEditedTime` in `Search/Handler.hs`.

Update `Search/Print.hs`, `DataSource/Print.hs`, and `Alias/Handler.hs` for every
`PageOrDataSource` constructor. Full pages and data sources retain their current rich display.
Partial results display their known type and ID with `(partial)` instead of crashing. Unknown
results display a conservative `[unknown]` line and preserve the raw JSON under `--json`. Alias
selection may accept full or partial page/data-source results because both have a stable type and
ID; it must exclude only an unknown result whose type or ID cannot be determined, and it must
report how many candidates were excluded. Extract pure result-to-display/result-to-JSON helpers
and cover all five constructors with fixtures in new Search tests registered by
`notion-cli-exe/test/Spec.hs` and `notion-cli-exe/notion-cli-exe.cabal`.

At the end, `ntn search QUERY --sort relevance` sends the new relevance sort, all three search
entry points use the library's decoder exactly once, and future response shapes degrade to labeled
output rather than exceptions.

### Milestone 3 — Make data-source queries and mutations use the new types

Change `printQueryResults` and `printQueryResultsJson` in
`notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs` to accept
`Vector PageOrDataSource`. Full page rows keep the current title/status presentation. A full nested
data source is printed with a data-source label; partial and unknown cases follow Milestone 2's
lossless conventions. This exposes wiki query results that the previous `Vector PageObject` API
could not represent.

Refactor the `DSQuery` collection path in `DataSource/Handler.hs`. When no explicit `--limit` or
user sort is present and the top-level filter is absent, a property/timestamp filter, or an `And`,
translate it to `AllRowsFilter` and call `collectAllDataSourceRows (queryDataSource methods
resolvedUuid)`. That helper handles the 10,000-result window by sorting on creation time and
deduplicating IDs. Preserve the existing paginator for explicit limits, explicit sorts, and a
top-level `Or`. For an unlimited query on that fallback path, inspect every page's
`requestStatus`; if it is incomplete, stop with a clear error saying the output is incomplete and
recommend `--limit`, a narrower filter, or a query without the incompatible sort/OR condition.
An explicitly limited query may return the requested prefix without an error.

Replace every `UpdateDataSource.properties` value with the corresponding typed constructor:
`SetPropertySchema` for adding/replacing a schema, `RemoveProperty` for deletion,
`RenameProperty` for rename-only changes, and `UpdateSelectOptions`/
`UpdateMultiSelectOptions`/`UpdateStatusOptions` for option mutations. Convert each existing
`SelectOption` to an `OptionUpdate` that preserves ID, name, color, and description. This uses the
new narrow wire shapes instead of resending unrelated schema fields and protects the option IDs
that keep existing page values intact.

Add fake query-page tests that cover normal pagination, an incomplete response followed by a
second all-row window, inability to use the all-row helper for a top-level OR, and an incomplete
fallback response. Add encoder tests for add, rename, remove, and option updates. The milestone is
accepted when no test path silently discards a nested, partial, unknown, or truncated result.

### Milestone 4 — Use the configured runtime and selected new request features

In `notion-cli-exe/src/NotionCli/Client.hs`, keep `getClientEnv` for custom base-URL parsing but
construct methods with `makeMethodsWithEnv defaultClientConfig`. Unlike legacy `makeMethods`, this
applies the library's 60-second request timeout in addition to its two default retries and
versioned User-Agent. Do not enable the stderr logger by default because normal command output is
scripted; leave structured logging for a later global verbosity option.

Refactor `dieWithNotionError` in `notion-cli-exe/src/NotionCli/Effectful.hs` around a pure
`formatNotionError`. Render the typed code through `apiErrorCodeText`, preserve the message, and
append `request id: ...` when present. Let `UnknownHTTPResponseError` and `RequestTimeoutError`
retain their library `displayException` text; if the top-level CLI currently prefixes uncaught
exceptions inconsistently, add one exception boundary in `NotionCli.Cli` rather than catches in
individual handlers.

Add `--markdown` to `comment add` as an input-mode switch, mutually exclusive with a future raw
mode but compatible with positional input or `--stdin`. The handler uses `CommentMarkdown body`
when selected and `CommentRichText` otherwise. Keep plain rich text as the default so existing
scripts do not change meaning. Unit-test the pure request selection and both full/partial response
printers.

Finally remove the three drifting code-language tables. Add
`notion-cli-core/src/NotionCli/CodeLanguage.hs` with one parser and one renderer for every 0.8
constructor, including `Abc`, `Agda`, `AsciiArt`, `Assembly`, `Bnf`, `Coq`, `Dhall`, `Ebnf`, `Hcl`,
`Idris`, `LlvmIr`, `Mathematica`, `NotionFormula`, `PureScript`, `Racket`, `Smalltalk`, `Solidity`,
`Toml`, and `OtherLanguage Text`. Use it from Markdown conversion, block update parsing, and page
printing. Preserve an unknown fence label as `OtherLanguage label` rather than collapsing it to
plain text. Register the module and exhaustive round-trip tests in the core and executable Cabal
components.

### Milestone 5 — Documentation and end-to-end verification

Update `README.md`, `notion-cli-exe/help/databases.md`, the search/comment help generated by their
parsers, and `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md`. Document relevance
sort, nested/partial results, incomplete-query behavior, automatic retries/timeout, and Markdown
comments. Do not advertise the deferred OAuth, meeting-note, async-task, or view-configuration
features as CLI capabilities.

Run formatting, the normal build, and all flake checks. If a Notion token and disposable test
objects are available, perform the smoke commands in Validation and Acceptance. Lack of
credentials does not waive the fake-server/unit acceptance; record live checks as deferred in
Progress rather than guessing at success. Finish by reviewing this plan's Decision Log,
Surprises & Discoveries, and Outcomes & Retrospective. Create a local ADR only if implementation
establishes a durable `notion-cli` rule beyond the dependency's existing decisions.


## Concrete Steps

Run every command from the repository root, the directory containing `flake.nix`.

Before selecting versions or bounds, locate the dependency through Mori and verify the released
packages and tag against Hackage and upstream:

```bash
mori registry show shinzui/notion-client --full
curl -fsSL https://hackage.haskell.org/package/notion-client/preferred.json
curl -fsSL https://hackage.haskell.org/package/notion-client-effectful/preferred.json
git ls-remote --tags https://github.com/shinzui/notion-client.git v0.8.0.0 'v0.8.0.0^{}'
```

Prefetch the unpacked release archives for `callHackageDirect`, remove the obsolete flake input,
and regenerate the lock file:

```bash
nix-prefetch-url --unpack https://hackage.haskell.org/package/notion-client-0.8.0.0/notion-client-0.8.0.0.tar.gz
nix-prefetch-url --unpack https://hackage.haskell.org/package/notion-client-effectful-0.2.0.0/notion-client-effectful-0.2.0.0.tar.gz
nix flake lock
```

Expected unpacked hashes:

```text
notion-client:           09nn353ribgcgvxw8r5h9hwb26va8hgcj0zf0djj4jvywdw2bb9n
notion-client-effectful: 0cv9irx8v1lzpn2ssmnnmkzvlbq49ihswm08fqkns7jb5nw8as43
```

At each milestone, format, compile, and run the test check:

```bash
nix fmt
nix build .#notion-cli-exe -L
nix flake check -L
git diff --check
```

The build must succeed. The check log must contain Tasty's completion line, with the exact count
allowed to grow as tests are added:

```text
All <N> tests passed
```

Inspect the local CLI surface without credentials:

```bash
nix run .# -- search --help
nix run .# -- comment add --help
nix run .# -- datasource query --help
```

The first help includes `--sort relevance|ascending|descending`; comment help includes
`--markdown`; existing options remain present.

Implementation commits must follow Conventional Commits and include both active trailers. For
example:

```text
feat(search): adopt notion-client 0.8 result unions

ExecPlan: docs/plans/49-upgrade-notion-cli-to-notion-client-0-8-and-adopt-its-new-apis.md
Intention: intention_01m2jz7thaebt88t7cwx0xy70e
```


## Validation and Acceptance

Automated acceptance is `nix flake check -L`, not only `nix build`. It must build against the
locked 0.8/0.2 packages and run tests covering each changed request/result type. Search fixtures
must prove that full page, partial page, full data source, partial data source, and unknown JSON
each produce stable human and JSON output. An alias-selection fixture must prove that partial
typed results remain selectable and unusable unknown results are reported, not crashed on.

Data-source tests must use a fake query function returning controlled `ListOf` pages. One fixture
ends normally; one sets `request_status.type` to `incomplete` and lets the all-row helper advance;
one makes advancement impossible and expects `CannotMakeProgress`; one exercises the explicit
sort/top-level-OR fallback and expects a clear incomplete-output error. JSON encoder assertions
must show `RemoveProperty` as `null`, rename as only `{"name":...}`, and option mutations with IDs
and descriptions preserved.

Runtime tests must establish that `withNotionClient` chooses `defaultClientConfig` semantics: a
60-second timeout, default retry options, `Notion-Version: 2026-03-11`, and the package User-Agent.
Prefer testing a pure config-building helper over waiting for real timeouts. Error-format tests
must expect a typed code and include a request ID only when one exists. Comment tests must assert
the mutually exclusive wire keys: rich-text mode sends `rich_text`, Markdown mode sends
`markdown`, and a discussion reply sends `discussion_id` without `parent`.

When credentials and disposable resources exist, run these manual checks with a query, data
source, and page known to the operator:

```bash
nix run .# -- search "<known words>" --sort relevance
nix run .# -- datasource query "<data-source-id-or-alias>" --limit 3
nix run .# -- comment add "<page-id-or-alias>" --markdown "**0.8 smoke test**"
```

The search prints matching pages/data sources without a pattern-match failure. The query prints
exactly three rows and accepts a wiki's nested data-source result if one exists. The comment is
created with `0.8 smoke test` visibly bold in Notion. A rate-limit smoke test is optional and must
not intentionally overload the production API; automatic retry is proven with a local/fake HTTP
response sequence instead.

The plan is complete when all automated checks pass, the three help outputs document the new
surface, no old `parseSearchResults` or `Blocks.BlockUpdate` reference remains in active source,
and any unavailable live checks are explicitly recorded as deferred.


## Idempotence and Recovery

`nix-prefetch-url --unpack`, `nix flake lock`, `nix fmt`, `nix build`, and `nix flake check` are
safe to repeat. Because `callHackageDirect` contains exact versions and fixed-output hashes,
repeating the lock or build steps should produce no dependency-source drift.

Make compatibility edits before feature edits so each milestone can be bisected. If Hackage or
the upstream tag does not report the expected versions/commit, stop and verify both authorities
again before changing bounds or hashes. Never reset the whole worktree: unrelated changes belong
to their author.

The fake pagination tests must cap their call count so a broken cursor/window implementation
fails quickly rather than looping. The all-row helper deduplicates stable IDs; unknown results
without IDs may be emitted once per response and tests should document that library behavior.
Manual comment creation writes external Notion state, so use a disposable page and delete the
smoke comment in the Notion UI afterward if the CLI still lacks deletion. Search and data-source
query checks are read-only.


## Interfaces and Dependencies

The release source is `mori://shinzui/notion-client/repos/notion-client` at commit
`73432e2935efb6e0853b250502cddfde91a88761`. The implementation must use its public APIs rather
than copying decoders or retry logic into `ntn`.

The central 0.8 interfaces are:

```haskell
makeMethodsWithEnv :: ClientConfig -> ClientEnv -> Text -> Methods
defaultClientConfig :: ClientConfig

data APIErrorCode = ... | UnknownErrorCode Text
apiErrorCodeText :: APIErrorCode -> Text

data PageOrDataSource
  = PageResult PageObject
  | PartialPageResult PartialPageObject
  | DataSourceResult DataSourceObject
  | PartialDataSourceResult PartialDataSourceObject
  | UnknownResult Value

data SearchSort
  = SearchByLastEditedTime SearchSortDirection
  | SearchByRelevance

collectAllDataSourceRows
  :: (QueryDataSource -> IO (ListOf PageOrDataSource))
  -> QueryDataSource
  -> Maybe AllRowsFilter
  -> IO (Vector PageOrDataSource)

data PropertyUpdate
  = RemoveProperty
  | RenameProperty Text
  | SetPropertySchema PropertySchema
  | UpdateSelectOptions { newName :: Maybe Text, optionUpdates :: Vector OptionUpdate }
  | UpdateMultiSelectOptions { newName :: Maybe Text, optionUpdates :: Vector OptionUpdate }
  | UpdateStatusOptions { newName :: Maybe Text, optionUpdates :: Vector OptionUpdate }

data CommentContent
  = CommentRichText (Vector RichText)
  | CommentMarkdown Text

mkCreateComment :: Parent -> CommentContent -> CreateComment
mkReplyComment :: UUID -> CommentContent -> CreateComment

data CommentResponse
  = FullComment CommentObject
  | PartialComment CommentID

blockUpdateFromContent :: BlockContent -> Maybe BlockUpdateContent
mkBlockUpdate :: BlockUpdateContent -> BlockUpdatePayload
```

At the end of Milestone 2, `notion-cli-exe/src/NotionCli/Commands/Search/Types.hs` should expose a
closed parser-facing type instead of raw text:

```haskell
data SearchOrder
  = Relevance
  | LastEditedAscending
  | LastEditedDescending
```

At the end of Milestone 4, `notion-cli-core/src/NotionCli/CodeLanguage.hs` should expose:

```haskell
parseCodeLanguage :: Text -> CodeLanguage
renderCodeLanguage :: CodeLanguage -> Text
```

`parseCodeLanguage` must preserve an unknown non-empty token as `OtherLanguage token`; an absent
fence token may use `PlainText`. `renderCodeLanguage (OtherLanguage token)` returns that token, and
every named constructor round-trips through its canonical lowercase spelling.

The only runtime external service is the Notion REST API selected by the configured base URL.
Automated tests must not require a live token. Hackage is the package source even though these
versions are absent from the selected nixpkgs package set: `callHackageDirect` supplies exact
versions and unpacked archive hashes, while the Cabal major bounds agree with the authoritative
Hackage metadata and verified upstream tag.


Revision note (2026-09-15): Replaced the original Git-input implementation instructions with
Hackage `callHackageDirect` resolution after the user required that Notion packages come from
Hackage and never from local `cabal.project` paths. Updated progress and acceptance evidence for
the completed compile, typed result/update, runtime, and documentation work.

Revision note (2026-09-15): Reopened the completed plan when test credentials and resource IDs
became available. Replaced the deferred live-smoke disposition with successful relevance-search,
bounded-query, and Markdown-comment evidence; recorded the expected multi-source database
disambiguation behavior.
