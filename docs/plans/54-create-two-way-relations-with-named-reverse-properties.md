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


`ntn datasource add-prop --type relation --dual REVERSE` will create a two-way relation and name the reverse property. Omitting --dual keeps today's one-way behavior.

[IR-3](../improvement-requests/create-two-way-relations-with-datasource-add-prop.md) has intention `intention_01m4ryjdfkeemtj7jqnacbm5hz`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/54-create-two-way-relations-with-named-reverse-properties.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-12 23:00 UTC) M1: Added --dual parsing and pure schema validation; all 279 tests pass, including exact dual and unchanged single request bodies.
- [ ] M2: Wire the dual relation into schema updates and exercise both sides live.
- [ ] M3: Document defaults, record acceptance, and close IR-3.

## Surprises & Discoveries


The pre-fix parser regression failed with an unrecognized `--dual` option: 1 of 269 tests failed. After adding the option and pure modifier, `nix develop -c cabal test notion-cli-test --test-show-details=direct` exits zero with all 279 tests passing. Existing Cabal warnings about unlisted `NotionCli.Pretty` and `NotionCli.RichText` test modules predate this change.

## Decision Log


On 2026-10-12, scope IR-3 to creation of new relations. Converting existing relations is optional in the request and is excluded. Keep `buildPropertySchema`'s current interface, used by database creation too; apply a separate pure relation modifier to the generated schema. Reject --dual for nonrelation properties, missing related data source, or blank reverse names before any mutation.

## Outcomes & Retrospective


(To be filled during implementation. Before completion, summarize acceptance evidence for each report and promote durable decisions into `docs/adr/`.)

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`DSAddPropOpts` in `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs` holds the schema command options; Parser.hs constructs it in `dsAddPropParser`. `buildPropertySchema` in DataSource/SchemaParse.hs hardcodes `relationType = SingleProperty`. DataSource/Handler.hs's DSAddProp branch sends `SetPropertySchema` through `updateDataSource`. `notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs` already prints two-way/synced metadata.

`mori://shinzui/notion-client`, source `src/Notion/V1/Properties.hs`, defines `DualProperty {syncedPropertyId :: Maybe Text, syncedPropertyName :: Maybe Text}` and its encoder writes `type: dual_property` with those optional fields. A newly created reverse property has a requested name but no known ID. `docs/plans/18-improve-bidirectional-relations.md` delivered display and incremental row relation edits, not dual-schema creation; do not reopen its completed scope. No additional relevant local ADR was found beyond ADR 0001's dependency policy.

## Plan of Work


### Milestone 1: Build and test a dual relation schema


Add `dualName :: Maybe Text` to DSAddPropOpts, and `--dual REVERSE_NAME` to dsAddPropParser. In SchemaParse.hs, add `applyRelationDual`, a pure validation/modification helper. Given Nothing it returns the schema unchanged; given a nonblank name and RelationSchema, it sets `DualProperty Nothing (Just name)`. Given another property type or an empty/whitespace name, return a descriptive Left. Require --related-ds through the existing relation builder and retain the exact requested reverse name after rejecting whitespace-only input.

Extend `notion-cli-exe/test/NotionCli/Commands/DataSource/ParserTest.hs` and SchemaParseTest.hs. Assert the serialized request contains `data_source_id`, `type: dual_property`, and `dual_property.synced_property_name`, with no fabricated synced_property_id. Without --dual, assert the existing single_property body is unchanged. Run common tests; this milestone passes with both request shapes and local invalid-input errors.

### Milestone 2: Send the schema update and verify the reverse property


Call applyRelationDual after buildPropertySchema and before updateDataSource in Handler.hs. Use the existing schema update path and error conventions. Do not issue a second PATCH to invent the reverse side; Notion creates it from the dual_property request. Use two disposable data sources, inspect both schemas, create a row on each side, and set a relation using the existing page-set command. Verify that the reverse row reflects the same relation.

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

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in the planning index. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


Adding a property can create another schema entry on repeat, so inspect both scratch schemas before retrying an interrupted command. Do not treat add-prop as idempotent when it could replace an existing property. Use unique fixture names and capture original schemas; only delete newly created scratch properties after verifying their identities. Delete the disposable databases/pages through existing cleanup paths, or trash their scratch parent in Notion. Never rename or remove a production reverse property as cleanup.

## Interfaces and Dependencies


Add `applyRelationDual :: Maybe Text -> PropertySchema -> Either Text PropertySchema` in DataSource/SchemaParse.hs. DSAddPropOpts gains optional dualName. Continue using `SetPropertySchema` and `updateDataSource`; published notion-client 0.8 already provides DualProperty, so no upstream change is required.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Implemented and validated M1. Handler integration, command-level rejection evidence, live fixtures, documentation, and report closure remain pending.
