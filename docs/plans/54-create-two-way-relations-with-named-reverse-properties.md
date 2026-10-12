---
id: 54
slug: create-two-way-relations-with-named-reverse-properties
title: "Create two-way relations with named reverse properties"
kind: exec-plan
created_at: 2026-10-12T20:59:17Z
intention: "intention_01m4ryjdfkeemtj7jqnacbm5hz"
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
      at: 2026-10-12T22:54:35Z
      mode: "implement"
      note: "Implement named dual relation creation, regression tests, and live acceptance."
---

# Create two-way relations with named reverse properties


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


`ntn datasource add-prop --type relation --dual REVERSE` creates a two-way relation and name the reverse property. Omitting --dual keeps today's one-way behavior.

[IR-3](../improvement-requests/create-two-way-relations-with-datasource-add-prop.md) has intention `intention_01m4ryjdfkeemtj7jqnacbm5hz`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/54-create-two-way-relations-with-named-reverse-properties.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-12 22:56 UTC) M1: Added --dual parsing and pure schema validation; all 279 tests pass, including exact dual and unchanged single request bodies.
- [x] (2026-10-12 22:58 UTC) M2: Wired validated schemas into the existing update path; all seven HTTP fixture scenarios and live creation/synchronization/default/error checks passed.
- [x] (2026-10-12 23:00 UTC) M3: Documented defaults and --dual syntax, verified both packaged help commands, completed IR-3 with acceptance evidence and its bundle log, and trashed all scratch resources. Both Nix targets, formatting, whitespace, and report checks passed.

## Surprises & Discoveries


The pre-fix parser regression failed with an unrecognized `--dual` option: 1 of 269 tests failed. After adding the option and pure modifier, `nix develop -c cabal test notion-cli-test --test-show-details=direct` exits zero with all 279 tests passing. The command-level fixture initially exposed an incomplete response fixture (missing `created_time`); adding the required data source fields made all seven scenarios pass. Live Notion rejects an inaccessible relation target with `validation_error` rather than the fixture's `object_not_found`; both exit 1 with no success output. An attempted `Commitments=` clear hit the existing empty-alias error, so synchronization removal was verified with the supported `Commitments-=ROW_ID` command. This unrelated assignment limitation remains outside scope.

After editing embedded documentation, incremental Cabal builds reported `Up to date` and retained the old `help databases` text, including after a force-recompile option and source timestamp touches. The clean Nix package builds embedded the new content; both packaged help commands were verified through `nix run .#notion-cli-exe -- ...`, exit 0. The build-system tracking limitation is outside this relation change.

Existing Cabal warnings about unlisted `NotionCli.Pretty` and `NotionCli.RichText` test modules predate this change.

## Decision Log


On 2026-10-12, validate the complete property schema before source resolution so invalid `--dual` arguments make zero API calls. Keep target alias resolution outside scope and use the existing ID contract. Record the durable single-update, server-owned reverse creation rule in [ADR 0006](../adr/0006-create-reverse-relations-through-a-single-schema-update.md).

On 2026-10-12, scope IR-3 to creation of new relations. Converting existing relations is optional in the request and is excluded. Keep `buildPropertySchema`'s current interface, used by database creation too; apply a separate pure relation modifier to the generated schema. Reject --dual for nonrelation properties, missing related data source, or blank reverse names before any mutation.

## Outcomes & Retrospective


IR-3 is completed. AC-1 passed with the API add response, both retrieved dual schemas and named synced properties, and live row links synchronized in both directions. AC-2 passed with exact single/dual request-body tests, an unchanged target schema after a live one-way probe, and packaged `datasource add-prop --help` explaining the default. The full unit suite passed all 279 tests; all seven credential-free command scenarios passed; Cabal and both required Nix targets built successfully.

The schema builder remains compatible with database creation. Invalid --dual input fails before any HTTP call, and inaccessible targets fail without success output. Help and the assistant prompt document the ID-only target contract and one-way default. The durable rule is distilled in ADR 0006. Both disposable databases and rows were trashed with `block delete`, all four cleanup commands exiting zero. No implementation or acceptance work remains for this plan; existing-property conversion remains outside its scope.

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`DSAddPropOpts` in `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs` holds the schema command options; Parser.hs constructs it in `dsAddPropParser`. `buildPropertySchema` in DataSource/SchemaParse.hs hardcodes `relationType = SingleProperty`. DataSource/Handler.hs's DSAddProp branch sends `SetPropertySchema` through `updateDataSource`. `notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs` already prints two-way/synced metadata.

`mori://shinzui/notion-client`, source `src/Notion/V1/Properties.hs`, defines `DualProperty {syncedPropertyId :: Maybe Text, syncedPropertyName :: Maybe Text}` and its encoder writes `type: dual_property` with those optional fields. A newly created reverse property has a requested name but no known ID. `docs/plans/18-improve-bidirectional-relations.md` delivered display and incremental row relation edits, not dual-schema creation; do not reopen its completed scope. ADR 0005 now defines the executable API-error boundary used by this handler. [ADR 0006](../adr/0006-create-reverse-relations-through-a-single-schema-update.md) records the validated, single-update relation-creation rule. Neither record changes dependency selection.

## Plan of Work


### Milestone 1: Build and test a dual relation schema


Add `dualName :: Maybe Text` to DSAddPropOpts, and `--dual REVERSE_NAME` to dsAddPropParser. In SchemaParse.hs, add `applyRelationDual`, a pure validation/modification helper. Given Nothing it returns the schema unchanged; given a nonblank name and RelationSchema, it sets `DualProperty Nothing (Just name)`. Given another property type or an empty/whitespace name, return a descriptive Left. Require --related-ds through the existing relation builder and retain the exact requested reverse name after rejecting whitespace-only input.

Extend `notion-cli-exe/test/NotionCli/Commands/DataSource/ParserTest.hs` and SchemaParseTest.hs. Assert the serialized request contains `data_source_id`, `type: dual_property`, and `dual_property.synced_property_name`, with no fabricated synced_property_id. Without --dual, assert the existing single_property body is unchanged. Run common tests; this milestone passes with both request shapes and local invalid-input errors.

### Milestone 2: Send the schema update and verify the reverse property


Call applyRelationDual after buildPropertySchema and before source resolution and updateDataSource in Handler.hs. Use the existing schema update path and error conventions. Do not issue a second PATCH to invent the reverse side; Notion creates it from the dual_property request. Use two disposable data sources, inspect both schemas, create a row on each side, and set a relation using the existing page-set command. Verify that the reverse row reflects the same relation.

Run common build/tests and the live commands below. Acceptance is a named synced property on the other data source and working row synchronization. The integration must have access to both sources; an inaccessible target must yield a clear API error without reporting success.

### Milestone 3: Document one-way defaults and close the request


Update `notion-cli-exe/help/databases.md` and the embedded assistant prompt with --dual syntax and the one-way default. Preserve the existing ID-oriented --related-ds contract unless alias support is independently required; do not expand scope incidentally. Record IR-3 AC-1 and AC-2 evidence, and add an ADR only if implementation establishes a new durable schema-mutation rule.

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
ntn datasource add-prop SCRATCH_LEFT --name 'Area' --type relation --related-ds SCRATCH_RIGHT --dual 'Commitments'
ntn datasource get SCRATCH_LEFT
ntn datasource get SCRATCH_RIGHT --json
ntn datasource add-prop SCRATCH_LEFT --name 'One-way probe' --type relation --related-ds SCRATCH_RIGHT
ntn datasource add-prop --help
```

Human output on the left reports `two-way, synced: Commitments`. The right schema contains a relation named Commitments. The one-way probe creates no additional reverse property. Help names the one-way default and --dual option.

## Validation and Acceptance


IR-3 AC-1 passes only when the API response and both retrieved schemas show dual_property with the requested reverse name, and a row relation syncs in both directions. AC-2 passes when omission produces exactly the old single_property request and help explains it. Add parser cases for --dual with spaces in a quoted name and pure rejection tests for blank name, missing target, and nonrelation type. Rejection tests prove no update call is made. Existing database-create/schema tests stay passing.

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in `docs/plans/report-triage-2026-10-12.md`. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


Adding a property can create another schema entry on repeat, so inspect both scratch schemas before retrying an interrupted command. Do not treat add-prop as idempotent when it could replace an existing property. Use unique fixture names and capture original schemas; only delete newly created scratch properties after verifying their identities. Delete the disposable databases/pages through existing cleanup paths, or trash their scratch parent in Notion. Never rename or remove a production reverse property as cleanup.

## Interfaces and Dependencies


Add `applyRelationDual :: Maybe Text -> PropertySchema -> Either Text PropertySchema` in DataSource/SchemaParse.hs. DSAddPropOpts gains optional dualName. Continue using `SetPropertySchema` and `updateDataSource`; published notion-client 0.8 already provides DualProperty, so no upstream change is required.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Implemented and validated M1. Handler integration, command-level rejection evidence, live fixtures, documentation, and report closure remain pending.

Live M2 evidence (2026-10-12): the built executable used workspace `shinzui`, with disposable databases under `test-page`. Left database `eed5d6e7-2652-424e-8f4b-941e9cee57de` owns data source `5ea42ae0-9e12-48d6-9de5-567bc1920daa`; right database `40d7a37e-df4d-488b-99cf-8b484e8bb596` owns data source `c27889fe-2e2d-4231-b165-a4ab5a95fab3`. The add response printed `Area ... (two-way, synced: Commitments)`, exit 0. Both retrieved schemas reported `dual_property`: left Area ID `i%7COF` synced to right Commitments ID `puGv`, and vice versa.

Left row `3f799d8a-8dd8-812c-be79-f11a62767ba5` was linked to right row `3f799d8a-8dd8-81e2-b935-ce6ac1a9a2ba` using `page set LEFT --prop Area=RIGHT`; retrieving the right row showed the left ID. Removing the left ID through `page set RIGHT --prop Commitments-=LEFT` emptied the left relation. Adding it back through `Commitments+=LEFT` restored the right ID on the left row. All six commands exited zero. Creating `One-way probe` without --dual returned `single_property`, exit 0, and the right schema remained exactly unchanged. The inaccessible-target probe exited 1 with `validation_error: Cannot create relation ... for property Inaccessible probe`, no stdout, and an unchanged source schema.

```text
All 279 tests passed (0.11s)
All 7 relation CLI scenarios passed (no credentials).
```

The repeatable command-level test is `python3 scripts/test-dual-relation-cli.py BUILT_EXECUTABLE_PATH`; find the path using `nix develop -c cabal list-bin ntn`. It checks four local invalid-input cases with zero HTTP calls, both exact request shapes with one GET/one PATCH, and the API rejection path without success output. No additional Haskell test module was needed, since both pure test modules were already registered.

Revision note (2026-10-12): Completed M2 with a single schema update, pre-resolution validation, HTTP regression evidence, and live two-way/default/error acceptance. Documented the durable rule in ADR 0006. M3 and final packaging/cleanup remain pending.

Final validation (2026-10-12): `nix develop -c cabal build all`, `nix build .#notion-cli-exe -L`, and `nix build .#checks.aarch64-darwin.notion-cli-test -L` exited zero. `nix fmt` and `git diff --check` passed. Both profile/log-enforced report checks from `docs/plans/report-triage-2026-10-12.md` passed: 3 bug concepts and 9 improvement-request concepts. `nix run .#notion-cli-exe -- datasource add-prop --help` and `nix run .#notion-cli-exe -- help databases` both exited zero and included --dual and the one-way default.

Revision note (2026-10-12): Completed M3, IR-3 closure, packaged help verification, final checks, and scratch cleanup. Corrected milestone timestamps to their observed UTC completion times. Reviewed the living sections for durable context and retained the single-update rule in ADR 0006; task-local fixture/build observations remain here.
