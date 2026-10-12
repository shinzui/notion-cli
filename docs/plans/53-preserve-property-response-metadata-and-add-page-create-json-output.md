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
---

# Preserve property response metadata and add page-create JSON output


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


Scripts will receive property IDs, property type discriminators, and the actual relation completeness flag in page and query JSON. `page create --json` will print one page object with `id` and `url`, with all human progress text kept off stdout.

[BUG-3](../bug-reports/3-json-output-drops-property-type-id-and-has-more.md) has intention `intention_01m4ryjbj8ezca4p6dr1kp782p`. [IR-5](../improvement-requests/print-the-created-page-as-json-from-page-create.md) has intention `intention_01m4ryjh71e6avtyq2fdwm524t`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [ ] M1: Implement and validate response-specific property/page encoders upstream; release the required API.
- [ ] M2: Consume the published release and switch all affected CLI property output to response encoders.
- [ ] M3: Add page-create --json with clean output through chunking and alias creation.
- [ ] M4: Run metadata, pagination, and create-output acceptance; close BUG-3 and IR-5 independently.

The upstream portion of M1 is requested by `mori://shinzui/notion-client/okf/improvement-requests/concepts/IR-1`. Its acceptance includes retention of relation completeness, public response encoders, unchanged mutation encoding, compatibility checks, and a published release. Creating that request does not complete M1.

## Surprises & Discoveries


(None recorded during implementation yet.)

## Decision Log


On 2026-10-12, combine BUG-3 and IR-5 because page create should use the same corrected response encoder as retrieved/query pages. Choose response-specific serialization, preserving existing request-body encoding. Retain existing CLI outer JSON shapes: query returns an array, page props returns a property map, and page get retains its page/blocks wrapper. Replace inaccurate 'raw JSON' wording with 'JSON response data' unless the implementation actually preserves all unknown top-level fields. Do not synthesize `has_more: false` from relation length or the schema. The flag must come from decoding the response. A published upstream release is a completion gate; its version will be selected from verified tags and Hackage at implementation time.

## Outcomes & Retrospective


(To be filled during implementation. Before completion, summarize acceptance evidence for each report and promote durable decisions into `docs/adr/`.)

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs` uses Aeson.toJSON on full page results; `notion-cli-exe/src/NotionCli/Commands/Page/Print.hs` uses it for page get and page props. `mori://shinzui/notion-client`, source `src/Notion/V1/PropertyValue.hs`, retains property IDs but its ToJSON drops them and type to build mutation request bodies. `RelationValue` has only ID and references, so FromJSON loses has_more. The library's `src/Notion/V1/Pages.hs` also uses request-oriented property encoding for PageObject output. No CLI-only reconstruction can restore a flag that was discarded.

`notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` and Parser.hs lack a create JSON option. Page/Handler.hs prints creation lines immediately, appends extra Markdown block batches, then prints property and alias messages. Those paths must all honor the new mode. `notion-cli-exe/src/NotionCli/Commands/DataSource/Query.hs` and QueryTest.hs protect completeness-aware query behavior; it is independent of the relation flag and must keep working. [ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) prohibits committing an unpublished neighboring source override. No existing local ADR defines JSON response serialization.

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


Proposed upstream functions are `propertyValueResponseJSON :: PropertyValue -> Aeson.Value` and `pageResponseJSON :: PageObject -> Aeson.Value`. Add retained relation response metadata using an optional Bool and update constructors/smart constructors consistently. Their final released names must be recorded here if changed. New create JSON reuses pageResponseJSON. Use canonical `mori://shinzui/notion-client/packages/notion-client` and `mori://shinzui/notion-client/packages/notion-client-effectful`; select compatible published versions only after registry/tag verification.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Linked M1 to the upstream improvement request `mori://shinzui/notion-client/okf/improvement-requests/concepts/IR-1` so upstream delivery and publication can be tracked independently of the CLI implementation.
