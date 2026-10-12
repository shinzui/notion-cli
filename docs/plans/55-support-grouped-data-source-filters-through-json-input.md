---
id: 55
slug: support-grouped-data-source-filters-through-json-input
title: "Support grouped data-source filters through JSON input"
kind: exec-plan
created_at: 2026-10-12T20:59:17Z
intention: "intention_01m4ryjfane3av70gtxv3pzmnq"
provenance:
  created_by:
    model: "gpt-6.1-sol"
    harness: "codex-cli"
    at: 2026-10-12T20:59:17Z
  revisions:
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T21:05:29Z
      mode: "other"
      note: "Filled initial plan after source audit; linked individual Mina intentions and acceptance criteria."
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T23:40:26Z
      mode: "implement"
      note: "Implement validated filter JSON input and depth-aware completeness integration"
---

# Support grouped data-source filters through JSON input


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


One datasource query can express a condition AND an OR group, or other supported nested filters, using `--filter-json FILE`. Existing --where, legacy filters, and --filter-logic retain their meanings.

[IR-4](../improvement-requests/group-filter-conditions-in-datasource-query.md) has intention `intention_01m4ryjfane3av70gtxv3pzmnq`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/55-support-grouped-data-source-filters-through-json-input.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-12 23:42 UTC) M1: Added strict UTF-8 file/stdin decoding, path-specific validation, explicit filter-logic tracking, and mutually exclusive filter preflight.
- [x] (2026-10-12 23:42 UTC) M2: Integrated filters before source resolution; guarded compound depth and inspected actual time-window requests. Local CLI truth-table, pagination, limit, sort, database resolution, legacy OR, and zero-network failure checks pass.
- [x] (2026-10-12 23:43 UTC) M3 acceptance: Live eight-row truth table matches direct API for file, stdin, and database-ID queries; sorted limit 2 and legacy OR pass. Scratch database trashed and verified. Help and assistant catalog updated; IR-4 completed with bundle log evidence.
- [x] (2026-10-12 23:46 UTC) M3 final checks: Packaged query/filtering/databases help verified; Nix executable and test builds, formatting, whitespace, and both report checks passed. ADR distillation complete in ADR 0008.

## Surprises & Discoveries


The upstream decoder accepts unknown filters/conditions and can discard extra keys. Validation now rejects unknown conditions recursively, then compares the decoded filter's JSON encoding with the original value; any difference reports the first changed JSON path. This retains every modeled leaf type without a second condition grammar.

The pre-implementation parser regression failed with one of 298 tests failing because `--filter-json` was unrecognized. The depth/unknown regressions then failed with two of 362 tests failing: `allRowsFilterFor` accepted a third compound level and an unknown child. After implementation all 362 tests passed. Additional actual-window and later-cursor regressions brought the suite to 364 passing tests, also verified by the Nix test build.

Hackage preferred metadata and upstream release tags still agree on notion-client 0.8.0.0 and notion-client-effectful 0.2.0.0. No dependency changes are needed.

## Decision Log


On 2026-10-12, choose the request's --filter-json escape hatch rather than a comma-delimited --any grammar, because real property values can contain commas. The file contains the filter object itself, not a query body or a top-level `filter` wrapper. Support `-` for stdin. Make raw filters mutually exclusive with --where, --filter, --filter-status, and an explicitly supplied --filter-logic. Keep sort, limit, JSON/human output, and database alias resolution available. Validate malformed and unsupported shapes locally; do not silently turn invalid input into an unfiltered query.

On 2026-10-12, use typed decode plus structural re-encoding equality to reject fields the client would discard, and recursively reject rollup unknown conditions. Validate raw input and option conflicts before data-source resolution. [ADR 0008](../adr/0008-validate-grouped-json-filters-before-query-dispatch.md) records this durable contract and the flattened time-window requirement.

## Outcomes & Retrospective


IR-4 AC-1 passes against eight live rows covering every Proposed/Other and A/B combination. The nested filter returns exactly the three Proposed rows with A or B true, matching a direct API request. File, stdin, and database-ID forms agree; sorted limit 2 returns two matches. AC-2 passes with existing filter tests unchanged and a live legacy flat OR returning six rows. All 364 unit tests and the local HTTP CLI fixture pass. ADR 0008 records the durable validation and time-window contract. All packaged help, Cabal/Nix build and test checks, formatting, whitespace, and report validation passed. No work remains. The reusable HTTP fixture complements the live comparison by forcing cursor pagination and incomplete responses without credentials. Existing unrelated compiler warnings remain unchanged.

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs` constructs DSQueryOpts, whose fields live in Types.hs. Handler.hs merges legacy filters and typed `--where` filters under one And/Or. `notion-cli-exe/src/NotionCli/Commands/DataSource/Filter.hs` validates --where against the source schema. Query.hs chooses whether the upstream complete-row helper may safely add time-window conditions. QueryTest.hs covers incomplete-result refusal, cursor errors, and deduplication.

`mori://shinzui/notion-client`, source `src/Notion/V1/Filter.hs`, provides And, Or, PropertyFilter, TimestampFilter, and UnknownFilter. Aeson decoding accepts unknown shapes, so decoding alone is insufficient local validation. Its source `src/Notion/V1/DataSourceRows.hs` combines filters with created-time windows. The [Notion filter reference](https://developers.notion.com/reference/filter-data-source-entries) permits compound And/Or conditions with at most two compound levels. ADR 0008, added during implementation, records the JSON validation and safe compound-window rules.

## Plan of Work


### Milestone 1: Define and validate filter input


Add `filterJsonPath :: Maybe FilePath` to DSQueryOpts. Track whether --filter-logic was explicitly supplied (parse it as optional, default to LogicAnd only when building the existing filter); this lets an explicit default still be rejected with --filter-json. Add `notion-cli-exe/src/NotionCli/Commands/DataSource/FilterJson.hs` exposing a pure decoder and a file/stdin loader. Read strict UTF-8 JSON; refuse unreadable files, null, scalars, empty object, a query-body wrapper, malformed leaves, empty groups, mixed compound/leaf keys, and nesting beyond the API limit. Reject UnknownFilter/UnknownCondition at supported leaves with an error naming the JSON path. Preserve all modeled leaf conditions, including formulas/rollups supported by the dependency, instead of restricting this path to --where's subset.

Extend ParserTest.hs and add FilterJsonTest.hs, registered in the test runner/Cabal file. Test a representative And containing an Or and exact round-trip request shape. Test invalid cases, stdin, and mutually exclusive options. Run common tests; acceptance is correct decoding and a useful local error before query dispatch.

### Milestone 2: Integrate with safe completeness behavior


Load and validate raw input before any query; resolve the source and use its ID as today. Use the supplied filter without combining it with legacy flags. Continue constructing QueryDataSource with the existing sort/limit settings.

Audit allRowsFilterFor: the current upstream createdTimeLowerBound flattens an outer AllRowsAnd by appending the bound to its children, so an And containing an Or can remain within two levels. Wrapped non-And filters may add a level. Use the complete-row helper only when its resulting filter respects that limit. Otherwise use paginateAllComplete and preserve its refusal of incomplete unlimited queries. Top-level Or remains on that fallback; --limit may use existing bounded pagination. Do not flatten mixed And/Or or silently drop conditions. Extend QueryTest.hs with nested And/Or and boundary-depth cases; assert the chosen request is valid, ordinary pagination continues, and request_status incomplete exits nonzero. Run common tests.

### Milestone 3: Exercise a truth-table fixture and document usage


Create disposable rows covering Proposed/Other status and two people/relation or checkbox columns. Query the equivalent of Proposed AND (A OR B), compare returned IDs with an API request carrying the same filter, and assert that neither Other-status matches nor false/false rows appear. Update `notion-cli-exe/help/filtering.md`, `notion-cli-exe/help/databases.md`, and the assistant catalog. Record IR-4 AC-1/AC-2 evidence and the filter-file format.

## Concrete Steps


Run all commands from the repository root:

```bash
cd /Users/shinzui/Keikaku/bokuno/notion-cli
nix develop -c cabal build all
nix develop -c cabal test notion-cli-test --test-show-details=direct
nix fmt
git diff --check
```

Build and test commands must exit zero, and the test runner must report all tests passing. Add regression tests before fixing the relevant behavior and record the failing-then-passing evidence. The formatting and whitespace checks must succeed. If new source files are not yet tracked, add only those intended files before the final Nix checks, since Nix excludes untracked files:

```bash
nix build .#notion-cli-exe -L
nix build .#checks.aarch64-darwin.notion-cli-test -L
```

The last check name targets this checkout's macOS architecture; use the corresponding exposed system on another host. For the live commands below, `ntn` means the newly built executable (`cabal run ntn --` inside `nix develop` also works). Choose an explicitly configured workspace with `ntn -w WORKSPACE` and disposable resources accessible to its integration. Replace uppercase fixture identifiers before running. Record outputs, exit statuses, and resource IDs without recording tokens or response headers.

Create a UTF-8 file `/tmp/ntn-grouped-filter.json` containing:

```json
{
  "and": [
    {"property": "Status", "status": {"equals": "Proposed"}},
    {"or": [
      {"property": "A", "checkbox": {"equals": true}},
      {"property": "B", "checkbox": {"equals": true}}
    ]}
  ]
}
```

Run:

```bash
ntn datasource query SCRATCH_DS --filter-json /tmp/ntn-grouped-filter.json --json
ntn datasource query SCRATCH_DS --filter-json /tmp/ntn-grouped-filter.json --limit 2 --json
ntn datasource query SCRATCH_DS --filter-json /tmp/ntn-grouped-filter.json --where 'Status:eq:Proposed'
ntn datasource query SCRATCH_DS --filter-status Proposed --where 'A:eq:true' --filter-logic or --json
```

The first returns only Proposed rows where A or B is true. The second returns at most two such rows. The third refuses the option combination before querying. The last retains its previous flat-OR meaning.

## Validation and Acceptance


AC-1 passes when a single nested-filter call returns exactly the expected truth-table row IDs and matches the equivalent direct API filter. Test file and stdin forms, names/values with commas/colons/spaces, unsupported leaves, malformed JSON, and maximum compound depth. Existing filter/operator/schema tests pass unchanged, proving AC-2. Verify unlimited nested queries either collect all pages or clearly fail on server incompleteness; they must never quietly claim a partial result is complete. Sort and --limit remain independent of filter input.

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in the planning index. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


Queries are read-only and repeatable. Fixture row creation is not; record IDs and remove only scratch rows. A bad file or illegal flag combination must issue no query. If the API rejects a condition, keep the input file for correction; do not retry with an empty filter. Do not remove request_status checks to make a test pass.

## Interfaces and Dependencies


Add `decodeFilterJson :: ByteString -> Either Text Filter` and a loader supporting a FilePath or `-` in DataSource/FilterJson.hs. Add filterJsonPath and explicit filter-logic tracking in DSQueryOpts. Use the current released Notion.V1.Filter constructors and QueryDataSource; no new dependency is needed. Verify `allRowsFilterFor` eligibility against the actual flattened And construction, retaining valid And-of-Or groups and rejecting only unsupported/deeper constructions.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Implemented M1/M2 with failing-then-passing regression evidence and a credential-free command fixture. Live acceptance, help updates, final Nix checks, and IR-4 closure remain.

Live acceptance evidence (2026-10-12): workspace `shinzui`, database `a25def59-ce49-4374-9869-44f3da66c21d`, data source `8c0f2233-290b-4311-834e-39e336663cf5`, beneath `test-page`. Eight rows covered every combination. CLI file/stdin/database-ID calls and an equivalent direct API filter returned the same IDs:

```text
3f799d8a-8dd8-81c4-affe-deedab3c241a
3f799d8a-8dd8-81b2-89c2-ff1c105b94bc
3f799d8a-8dd8-81dc-a350-d80b3b724fb4
```

All calls exited zero. Sorted `--limit 2` returned two matching rows. The legacy flat OR returned six matching rows. The database was trashed through the block update endpoint and its database `in_trash` state verified. No scratch resources remain active. The repeatable credential-free command regression runs as:

```bash
python3 scripts/test-grouped-filter-cli.py dist-newstyle/build/aarch64-osx/ghc-9.12.4/notion-cli-exe-0.1.0.0/x/ntn/build/ntn/ntn
```

Its eight-row truth table verifies request filters, every cursor, file/stdin, database resolution, sort/limit, legacy OR, local input rejection with no HTTP requests, and visible refusal of incomplete unlimited results.

Revision note (2026-10-12): Live acceptance and scratch cleanup passed, help/catalog were updated, and IR-4 was closed with evidence. Final packaged checks remain tracked explicitly.

Final validation (2026-10-12): `nix develop -c cabal build all` exited zero. `nix develop -c cabal test notion-cli-test --test-show-details=direct` passed all 364 tests. `nix build .#notion-cli-exe -L` and `nix build .#checks.aarch64-darwin.notion-cli-test -L` exited zero, with the latter running the same 364 tests. `nix fmt` reported no changed files and `git diff --check` passed. Both report checks from `docs/plans/report-triage-2026-10-12.md` passed, reporting 3 bug concepts and 9 improvement-request concepts. Packaged `nix run .#notion-cli-exe -- datasource query --help`, `help filtering`, and `help databases` all exited zero and contained the new option, file/stdin contract, and compound example.

```text
Before: 1 out of 298 tests failed (--filter-json was unrecognized).
Depth regressions before guard: 2 out of 362 tests failed.
Cabal final: All 364 tests passed (0.13s).
Nix final: All 364 tests passed (0.30s).
Grouped-filter CLI: truth table, stdin/file, database resolution, pagination,
sort/limit, legacy OR, zero-network rejection, and incompleteness passed.
Live: exact three-ID match against the direct API; scratch database trashed.
Report checks: OK: 3 concepts; OK: 9 concepts.
```

Revision note (2026-10-12): Completed final validation and IR-4 acceptance, corrected milestone timestamps to observed completion times, and finished the ADR distillation pass. ADR 0008 holds the enduring validation/completeness contract; fixture IDs, regression transcripts, and execution details remain in this plan.
