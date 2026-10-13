---
id: 53
slug: preserve-property-response-metadata-and-add-page-create-json-output
title: "Preserve property response metadata and add page-create JSON output"
kind: exec-plan
created_at: 2026-10-12T20:59:17Z
intention: "intention_01m4ryjbj8ezca4p6dr1kp782p"
provenance:
  created_by:
    model: "gpt-6.1-sol"
    harness: "codex-cli"
    at: 2026-10-12T20:59:17Z
  revisions:
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T21:05:28Z
      mode: "other"
      note: "Filled initial plan after source audit; linked individual Mina intentions and acceptance criteria."
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T22:57:07Z
      mode: "update"
      note: "Linked upstream response-metadata work to notion-client improvement request IR-1."
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-13T00:35:18Z
      mode: "implement"
      note: "Adopt released response encoders and implement clean page-create JSON with regression and live acceptance."
---

# Preserve property response metadata and add page-create JSON output


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


Scripts will receive property IDs, property type discriminators, and the actual relation completeness flag in page and query JSON. `page create --json` will print one page object with `id` and `url`, with all human progress text kept off stdout.

[BUG-3](../bug-reports/3-json-output-drops-property-type-id-and-has-more.md) has intention `intention_01m4ryjbj8ezca4p6dr1kp782p`. [IR-5](../improvement-requests/print-the-created-page-as-json-from-page-create.md) has intention `intention_01m4ryjh71e6avtyq2fdwm524t`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-13 00:35Z) M1: Verified published notion-client 0.9.0.0 and notion-client-effectful 0.3.0.0 against Hackage preferred versions and upstream tags (both tag commits `3dc913ae838364933af74d52672856f4dbdb1ab2`). Audited released response encoders, retained relation metadata, and upstream regression fixtures.
- [x] (2026-10-13 00:42Z) M2: Adopted published 0.9.0.0/0.3.0.0 in Cabal, Mori, and Nix; migrated relation patterns and page/query encoders. Metadata fixtures and existing query/search tests pass.
- [x] (2026-10-13 00:42Z) M3: Added --json and delayed output until appends/aliases succeed; upload progress also honors JSON mode. HTTP acceptance covers plain/property/file creates, aliases, 0/100/101/201 blocks, and create/append/alias failures.
- [x] (2026-10-13 00:42Z) M4 acceptance: All 394 Cabal tests, response/create HTTP fixtures, 25 existing people scenarios, grouped-filter pagination/sort/limit/incompleteness checks, and live metadata/create probes pass. Help and assistant catalog updated; ADR 0010 records the durable contracts.
- [x] (2026-10-13 00:47Z) M4 completion: Nix executable and test checks exit zero with 394 passing tests; report profile/log checks pass. BUG-3 is fixed (unreleased), IR-5 is completed (unreleased), and both bundle logs are updated.

The upstream portion of M1 is requested by `mori://shinzui/notion-client/okf/improvement-requests/concepts/IR-1`. Its acceptance includes retention of relation completeness, public response encoders, unchanged mutation encoding, compatibility checks, and a published release. Creating that request does not complete M1.

## Surprises & Discoveries


The pre-change HTTP fixture failed on lost property IDs/types/has_more, and `page create --json` failed with “Invalid option”. These are the required failing regression observations. Upstream `mori://shinzui/notion-client/docs/changelog` confirms the released APIs exactly match this plan. The canonical IR-1 URI currently fails Mori resolution because its registry bundle is stale; retain the intended URI.

The first common test run exposed RuntimeTest’s hardcoded 0.8.0.0 User-Agent assertion; updating it to the verified released 0.9.0.0 restored the complete suite (394 tests). File upload also printed “Uploading” on stdout through a shared helper; the new callback keeps JSON creates clean, verified through all three HTTP upload operations. Multipart uploads use chunked transfer encoding, so the fixture now reads chunked request bodies rather than assuming Content-Length. Live testing demonstrated a real truncated 26-entry relation, independently of the controlled true/false/missing fixtures.

The repository report checks (profile/log enforcement without --strict) pass for all three bugs and nine improvement requests. An additional optional --strict probe reports missing recommended reviews throughout both existing bundles. This matches the documented baseline in Plan 56; review provenance was not fabricated to satisfy an optional check.

## Decision Log


On 2026-10-13, consume notion-client 0.9.0.0 and notion-client-effectful 0.3.0.0 after Hackage/tag verification. Keep search JSON as its existing ID/title/URL summary because it does not serialize property values. Add a progress callback to the shared file-upload helper so create JSON suppresses upload messages while other human callers retain their output. Re-throw asynchronous cancellation in append/alias failure handlers. Use an HTTP fixture of the actual executable for create stream acceptance rather than duplicating handler logic in unit tests. These decisions are distilled in [ADR 0010](../adr/0010-response-json-uses-explicit-encoders-and-create-waits-for-completion.md).

On 2026-10-12, combine BUG-3 and IR-5 because page create should use the same corrected response encoder as retrieved/query pages. Choose response-specific serialization, preserving existing request-body encoding. Retain existing CLI outer JSON shapes: query returns an array, page props returns a property map, and page get retains its page/blocks wrapper. Replace inaccurate 'raw JSON' wording with 'JSON response data' unless the implementation actually preserves all unknown top-level fields. Do not synthesize `has_more: false` from relation length or the schema. The flag must come from decoding the response. The published-release gate is satisfied by verified notion-client 0.9.0.0 and notion-client-effectful 0.3.0.0.

## Outcomes & Retrospective


BUG-3 behavior passes decoder/print tests and the executable HTTP fixture for supplied true/false/missing relation flags, nullable values, read-only formula/people data, unknown properties, and nested rollups without IDs. Query retains array/full/partial/data-source/unknown shapes; page get retains its page/blocks wrapper; props remains a map. Request regression assertions retain mutation shapes.

IR-5 behavior passes parser and executable stream fixtures for plain creates, assignments, file uploads, explicit/automatic alias precedence, page/database/data-source parents, 0/100/101/201 blocks in source order, raw Markdown warnings, and failed creation/first or later append/alias persistence. Success stdout is exactly one parseable page object; late failures have empty stdout, nonzero exit, and created-page recovery details. Exact human text, including ANSI property/alias formatting, is unchanged.

Live acceptance in workspace `shinzui` used database `569901fb-cef0-47a6-939e-802e18d75573`, data source `a7bc36da-3b14-4e2e-978f-3172486df323`, and created probe `3f899d8a-8dd8-812a-8c54-c5977779fc1c`. Twenty-six disposable reference rows yielded 25 references and `has_more: true`, exactly matching direct GET page metadata. All five property IDs/types matched across query/get/props. The probe created 101 blocks across create/append and a working automatic alias with one stdout JSON object and empty stderr. Both required jq commands returned true. The database and its rows were trashed and the automatic alias removed. Local evidence files are `/tmp/ntn-plan53-live-evidence.json` and `/tmp/ntn-{create,props,query}-probe.json`; resource IDs and outcomes are recorded here so restart does not depend on temporary files.

Cabal build succeeds with downloaded released dependencies and all 394 unit tests pass. Existing grouped-query and 25 people HTTP scenarios pass. Both final Nix executable/test builds exited zero; the Nix suite also reports all 394 tests passing. Report profile/log enforcement passed with three bugs and nine improvement requests. BUG-3 is fixed with fixedVersion unreleased; IR-5 is completed with separate AC-1/AC-2 evidence. Both indexes and bundle logs reflect closure. No implementation work remains.

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs` uses Aeson.toJSON on full page results; `notion-cli-exe/src/NotionCli/Commands/Page/Print.hs` uses it for page get and page props. `mori://shinzui/notion-client`, source `src/Notion/V1/PropertyValue.hs`, retains property IDs but its ToJSON drops them and type to build mutation request bodies. `RelationValue` has only ID and references, so FromJSON loses has_more. The library's `src/Notion/V1/Pages.hs` also uses request-oriented property encoding for PageObject output. No CLI-only reconstruction can restore a flag that was discarded.

`notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` and Parser.hs lack a create JSON option. Page/Handler.hs prints creation lines immediately, appends extra Markdown block batches, then prints property and alias messages. Those paths must all honor the new mode. `notion-cli-exe/src/NotionCli/Commands/DataSource/Query.hs` and QueryTest.hs protect completeness-aware query behavior; it is independent of the relation flag and must keep working. [ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) prohibits committing an unpublished neighboring source override. [ADR 0010](../adr/0010-response-json-uses-explicit-encoders-and-create-waits-for-completion.md) now defines the response-serialization and create-completion contracts. The source description above records the original behavior; implemented Page/Print.hs and DataSource/Print.hs now use the released response encoders, and PageCreateOpts/Parser.hs include --json.

## Plan of Work


### Milestone 1: Preserve response metadata in the dependency


Locate `mori://shinzui/notion-client` through Mori. In its source `src/Notion/V1/PropertyValue.hs`, retain a relation's optional response `has_more` separately from its reference array. Use `Maybe Bool`: missing input is distinct from false. Add named response encoders `propertyValueResponseJSON` and `pageResponseJSON` (the latter in `src/Notion/V1/Pages.hs`); response properties include ID and type, typed value payloads, and relation has_more when supplied. Handle every PropertyValue constructor, including unknown types and nested rollup values without IDs. Keep ToJSON/smart constructors for mutations request-shaped and omit all response metadata there. A constructor extension may require a breaking release; update upstream pattern matches, tests, effectful compatibility bounds, and changelog according to that repository's instructions.

Add decoder/response-encoder fixtures with relation has_more true, false, and absent, null select/number, formulas, people, and unknown types. Compare field-level JSON values, not key order. Add request-body regression assertions proving the new response fields never appear in property writes. Run the upstream repository's documented tests discovered from its package manifests. Publish through its release workflow only when authorized; otherwise finish the upstream change and record the pending published-release gate. This milestone passes when fixtures preserve supplied metadata and request encoding is unchanged.

### Milestone 2: Adopt the published encoder without changing query behavior


Reverify Hackage preferred versions and matching upstream tags. Choose the release containing those exact APIs; update compatible bounds in both local Cabal files and the test suite, `mori.dhall`, and version/hash entries in `nix/haskell-overlay.nix`. Keep `cabal.project` free of committed source overrides. Migrate all local RelationValue patterns affected by an upstream constructor change.

Use the new response encoders in Page/Print.hs and DataSource/Print.hs, preserving partial page/data-source markers and data-source result support. Audit `notion-cli-exe/src/NotionCli/Commands/Search/Print.hs` and all other places that print PageObject/PropertyValue and fix affected JSON branches. Keep request builders on their existing ToJSON. Add `notion-cli-exe/test/NotionCli/Commands/Page/PrintTest.hs` and extend query/search print tests as needed. Run common tests, including QueryTest.hs: unlimited collection, cursor paging, sorting, limits, deduplication, and refusal of incomplete queries must survive.

### Milestone 3: Make page-create JSON one successful result


Add `jsonOutput :: Bool` to PageCreateOpts and parse `--json`. Retain the full create response in Handler.hs; use pageResponseJSON. In JSON mode, wait until all append batches and requested alias work succeed before writing the single JSON object. Send informational progress to stderr or suppress it; this includes 'Created page', 'Page ID', 'Appended', property assignments, and alias creation. Human mode keeps its current output order and wording. If an append/alias fails after creation, exit nonzero, print the created page ID/URL on stderr for recovery, and emit no successful JSON object. The returned object is the create response, not a claim to include appended child blocks.

Add parser and stream-output tests for plain create, property create, explicit/automatic alias, zero/100/101/201 blocks, and a failed later append. Run common commands; acceptance is one parseable object on success, empty success stdout on failure, and unchanged human output.

### Milestone 4: Verify and document both contracts


Update embedded pages/databases help and the assistant command catalog. Compare scratch property metadata with the API's page response; test a relation larger than 25 entries when fixtures are available, and clearly separate fixture proof from live evidence. Document that has_more true marks a truncated relation and does not fetch remaining references automatically. Record independent acceptance for BUG-3 and IR-5.

## Concrete Steps


Run all commands from the repository root. The executable HTTP regression fixture is `scripts/test-response-json-cli.py`; it accepts the compiled ntn path, uses an isolated local HTTP server/config/alias store, and requires no credentials. The Haskell decoder/print tests are `notion-cli-exe/test/NotionCli/Commands/Page/PrintTest.hs`, registered in the Cabal test suite and Spec.hs. Existing search summaries are covered by Search/PrintTest.hs.

Run the standard checks:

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

The credential-free executable fixtures and report checks run from the same root:

```bash
python3 scripts/test-response-json-cli.py dist-newstyle/build/aarch64-osx/ghc-9.12.4/notion-cli-exe-0.1.0.0/x/ntn/build/ntn/ntn
python3 scripts/test-grouped-filter-cli.py dist-newstyle/build/aarch64-osx/ghc-9.12.4/notion-cli-exe-0.1.0.0/x/ntn/build/ntn/ntn
python3 scripts/test-people-cli.py dist-newstyle/build/aarch64-osx/ghc-9.12.4/notion-cli-exe-0.1.0.0/x/ntn/build/ntn/ntn
okf validate docs/bug-reports --profile mori/bug-reports-profile.dhall --profile-enforce --log-enforce
okf validate docs/improvement-requests --profile mori/improvement-requests-profile.dhall --profile-enforce --log-enforce
```

Each command exits zero. The response fixture prints separate metadata and create-stream pass messages, the grouped fixture reports pagination/sort/limit/incompleteness success, and people reports all 25 scenarios passing. On another compiler/host, substitute the path printed by `nix develop -c cabal list-bin ntn` for the executable argument. Report checks print `OK: 3 concepts` and `OK: 9 concepts`. An optional --strict check currently fails only on existing missing recommended review fields; it is not the repository report gate.

The last Nix check name targets this checkout's macOS architecture; use the corresponding exposed system on another host. For the live commands below, `ntn` means the newly built executable (`cabal run ntn --` inside `nix develop` also works). Choose an explicitly configured workspace with `ntn -w WORKSPACE` and disposable resources accessible to its integration. Replace uppercase fixture identifiers before running. Record outputs, exit statuses, and resource IDs without recording tokens or response headers.

```bash
curl -fsSL https://hackage.haskell.org/package/notion-client/preferred.json
curl -fsSL https://hackage.haskell.org/package/notion-client-effectful/preferred.json
git ls-remote --tags https://github.com/shinzui/notion-client.git
ntn datasource query SCRATCH_DS --json --limit 1 > /tmp/ntn-query-probe.json
ntn page props SCRATCH_ROW --json > /tmp/ntn-props-probe.json
ntn page create --data-source SCRATCH_DS --title 'JSON create probe' --auto-alias --json > /tmp/ntn-create-probe.json
jq -e 'has("id") and has("url")' /tmp/ntn-create-probe.json
jq -e 'to_entries | all(.value | has("id") and has("type"))' /tmp/ntn-props-probe.json
```

Both jq checks print `true` and exit zero. Check known relation `has_more` against the same API response or a controlled decoder fixture, rather than assuming its value.

## Validation and Acceptance


BUG-3 passes when IDs/type appear for every returned property and known relation fixtures preserve true, false, and missing has_more correctly through query, page props, and page get. The JSON array/map/wrapper shapes stay compatible. Include full/partial page and data-source query variants and read-only/unknown values. Request JSON never includes read-only IDs/type/has_more introduced by the response encoder. IR-5 passes when jq can parse stdout as exactly one object containing the created page's ID/URL for every successful create path; progress and alias messages never contaminate it. A late append failure must exit nonzero with actionable page recovery details. Common Cabal and Nix checks pass using published dependencies.

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in the planning index. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


Unit fixtures do not call Notion. Live creates always create another page on retry, so record created IDs before retrying a failed append and trash disposable pages with existing block delete. Do not automatically repeat create or append writes. Missing upstream publication is an explicit dependency gate, not a reason to forge metadata or commit local source overrides. If upstream API design changes, revise this entire plan and record the decision before updating CLI consumers.

## Interfaces and Dependencies


Released upstream functions in notion-client 0.9.0.0 are `propertyValueResponseJSON :: PropertyValue -> Aeson.Value` and `pageResponseJSON :: PageObject -> Aeson.Value`. The released relation constructor is `RelationValue Text (Vector RelationRef) (Maybe Bool)`. Its mutation smart constructor remains `relationValue :: [UUID] -> PropertyValue` and supplies Nothing. The response encoder names match the proposal. New create JSON reuses pageResponseJSON. Use canonical `mori://shinzui/notion-client/packages/notion-client` and `mori://shinzui/notion-client/packages/notion-client-effectful`; select compatible published versions only after registry/tag verification.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Linked M1 to the upstream improvement request `mori://shinzui/notion-client/okf/improvement-requests/concepts/IR-1` so upstream delivery and publication can be tracked independently of the CLI implementation.

Revision note (2026-10-13): Began implementation using the newly published 0.9.0.0/0.3.0.0 releases; recorded pre-change regression failures and verified dependency publication.

Revision note (2026-10-13): Completed M2/M3, recorded 394 passing tests and independent live/HTTP acceptance, added upload-output coverage and ADR 0010. Final Nix/report checks remain before report closure.

Revision note (2026-10-13): All final Cabal/Nix, formatting, whitespace, HTTP fixture, live, and report profile/log checks passed. Closed BUG-3 and IR-5 independently, retained their individual intention trailers, and completed ADR distillation in ADR 0010. Implementation is committed as 323c910; this final documentation revision records completion and expands exact human-output fixture coverage for uploads and appends.

Final acceptance output:

```text
Cabal: All 394 tests passed.
Nix notion-cli-exe build: exit 0.
Nix notion-cli-test: All 394 tests passed; exit 0.
Response metadata and page-create stream HTTP fixtures: passed.
Existing grouped-query HTTP fixture: passed.
Existing people HTTP fixture: All 25 CLI fixture scenarios passed.
Live 26-reference relation: returned 25, has_more true, direct API match.
Live 101-block auto-alias create: one JSON object; both jq checks true.
Scratch database trashed; alias removed.
Bug report validation: OK: 3 concepts (okf_version 0.2).
Improvement-request validation: OK: 9 concepts (okf_version 0.2).
```
