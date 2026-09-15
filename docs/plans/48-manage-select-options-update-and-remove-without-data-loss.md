---
id: 48
slug: manage-select-options-update-and-remove-without-data-loss
title: "Manage select options: update and remove without data loss"
kind: exec-plan
created_at: 2026-07-06T15:47:00Z
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T19:06:05Z
      mode: "update"
      note: "Completed live API verification and added read-after-write failure detection for unsupported option updates."
---

# Manage select options: update and remove without data loss

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

[`47-fill-schema-mutation-gaps-create-database-manage-select-options-and-friendlier-query-ux.md`](47-fill-schema-mutation-gaps-create-database-manage-select-options-and-friendlier-query-ux.md)
added `ntn datasource add-option`, but the CLI still needed safe, explicit behavior for
changing and removing individual `select`, `multi_select`, and `status` options.

The original premise was that resending an existing option ID with a different name or
color would update the option in place. Live verification showed that premise is false for
the current Notion API: a name-only request is accepted but ignored, and a color request is
rejected. The wire representation implemented by the CLI is correct. The completed command
therefore verifies the returned schema and exits nonzero when Notion does not apply the
requested change, instead of reporting false success. Users must currently rename or recolor
existing options in the Notion UI.

`ntn datasource remove-option` is supported. It refuses to make the destructive change
without `--force`, and live verification confirms that forced removal clears the value from
pages which used the removed option.


## Progress

- [x] **M0 — Verify current API semantics.** (2026-09-15) Against a disposable live select
  property and tagged page, an exact existing-ID/name request returned HTTP 200 but retained
  the old name in both the response and later reads. Supplying a changed color returned HTTP
  400. Omitting the option removed it, and the tagged page's select value became null.
- [x] **M1 — `datasource update-option`.** (2026-09-15) The existing command, parser, and
  request construction remain. After PATCH, the handler now verifies that the returned option
  with the same ID has the requested name and color. An ignored rename exits nonzero with an
  explanation of the API limitation; a rejected color change surfaces Notion's API error.
- [x] **M2 — `datasource remove-option`.** (2026-09-15) The command checks every requested
  name, refuses without `--force`, and removes the selected options when forced. A live smoke
  confirmed that refusal leaves the schema and page value intact, while forced removal drops
  the option and clears the page value.
- [x] **M3 — Pure helpers and unit tests.** (2026-09-15) The existing vector mutation tests
  remain, and `optionUpdateApplied` adds three response-verification tests: applied name/color,
  unchanged name on the target ID, and desired name on the wrong ID. The complete suite has
  205 passing tests.
- [x] **M4 — Docs, help, and agent catalog.** (2026-09-15) CLI help and embedded user and
  agent documentation explain the current upstream limitation and the read-after-write guard.
- [x] **Manual end-to-end smoke.** (2026-09-15) Exercised update, guarded removal, forced
  removal, and page-value effects with the configured integration workspace. All disposable
  properties and pages were removed or trashed after verification.


## Surprises & Discoveries

- **The request shape was correct, but the presumed update behavior was not.** The CLI sends
  an existing option as `{"id": "…", "name": "…"}` inside the documented property option
  list. A raw PATCH keyed first by property ID and then by property name returned the same
  result: HTTP 200 with the old name. A fresh GET after 15 seconds still had the old name and
  color, ruling out response formatting, key choice, and ordinary propagation delay.
- **Notion distinguishes name and color failure modes.** Renaming an existing option is
  silently ignored. Changing its color returns HTTP 400 with `Cannot update color of select
  with id: …`. Current Notion documentation explicitly says that an existing select,
  multi-select, or status option's name and color cannot be updated.
- **Removing an option has immediate data effects.** Without `--force`, the CLI exited 1 and
  preserved both the option and the page value. With `--force`, the option list became empty
  and the tagged page property became `select: null`.
- **The response can prevent false success.** `updateDataSource` returns the updated schema.
  Comparing the target ID, expected name, and requested color in that response detects the
  ignored name update without another network request.
- **Build and test through Nix in this repository.** The shared raw Cabal project has
  incompatible `generic-lens` bounds across sibling packages. `nix flake check -L` exercises
  this package's test suite and repository formatting checks under the pinned environment.


## Decision Log

- Decision: Keep `update-option` and verify whether Notion applied the requested state.
  Rationale: The user-facing command structure and serialized request match the documented
  schema. Response verification preserves that work, prevents false success today, and allows
  the command to work automatically if the API later gains support.
  Date: 2026-09-15

- Decision: Do not emulate rename through add, page migration, and removal in this plan.
  Rationale: That is a multi-request data migration with pagination, partial-failure recovery,
  relation to status groups, and concurrency concerns. It needs a separate design and cannot
  honestly be described as an in-place option update.
  Date: 2026-09-15

- Decision: Match the requested option by current name, retain its fetched ID in the request,
  and verify the same ID in the returned schema.
  Rationale: Names provide ergonomic CLI input; IDs disambiguate the server object and ensure
  that a newly created option with the requested name cannot be mistaken for an applied update.
  Date: 2026-09-15

- Decision: Require `--force` for removal and check requested names before the force guard.
  Rationale: Removal clears values on affected pages. Early name validation catches typos
  without suggesting that a destructive action is ready to run.
  Date: 2026-07-06

- Decision: Require at least one of `--to` or `--color` and validate color tokens locally.
  Rationale: This catches incomplete and malformed commands before issuing a network request.
  Date: 2026-07-06


## Outcomes & Retrospective

EP-48 now provides truthful and tested option-management behavior. `remove-option` is a
working, force-gated destructive operation whose page-value effect was verified live.
`update-option` retains the originally documented request construction, but it no longer says
an ignored update succeeded: the returned schema is checked and the command exits 1 with a
clear explanation when the name or color was not applied.

The live spike changed the expected outcome of the rename/recolor part of the plan. The main
lesson is that a response type containing an option ID and writable-looking fields does not
establish mutation semantics. The server response and fresh reads are the acceptance signal.
A future bulk migration command may provide a visible rename workflow, but that is new work
rather than a remaining task in this plan.


## Context and Orientation

The repository contains the `ntn` CLI. Data-source command code lives in
`notion-cli-exe/src/NotionCli/Commands/DataSource/`:

- `Types.hs` defines `DSUpdateOptionOpts` and `DSRemoveOptionOpts`.
- `Parser.hs` exposes `datasource update-option` and `datasource remove-option`.
- `Handler.hs` reads the current schema, builds the property update, calls the client, and
  reports success or failure.
- `SchemaParse.hs` contains pure option-vector mutation and response-verification helpers.
- `SchemaParseTest.hs` tests those helpers.

An option is a named value in a `select`, `multi_select`, or `status` property. A fetched
option includes a stable Notion ID. The CLI correctly resends that ID, but the current API
does not expose a supported way to rename or recolor an existing option. Removing an option
is supported and causes pages using it to lose that property value.

The external client dependency is
`mori://shinzui/notion-client/packages/notion-client`, verified at release `v0.8.0.0`.
Its `OptionWithId` update representation serializes the option ID plus optional name, color,
and description. The CLI uses that exact representation. No client-library change is needed
for the response-verification guard.


## Plan of Work

First, reproduce the existing command behavior against a disposable live property rather
than inferring mutation support from the types. Send both name-only and color updates, inspect
the PATCH responses, read the schema again after a delay, and observe a tagged page. Repeat
with omission/removal, first without and then with the CLI's force flag. Clean up every test
property and page.

Next, retain the existing `update-option` request path and add a pure predicate which locates
the returned option by ID (or by expected name if no ID was present) and checks the expected
name and any requested color. Call this predicate before printing success. If the returned
schema does not contain the requested state, print the upstream limitation and exit failure.

Then update command descriptions and embedded documentation. Describe `update-option` as an
attempt which verifies server behavior, state that current Notion versions cannot mutate
existing names or colors, and direct users to the Notion UI. Keep the removal documentation
and its data-loss warning.

Finally, add focused unit tests for response verification, run the full Nix checks, and repeat
one live name-update attempt through the corrected CLI to prove that it now reports failure
while leaving the schema unchanged.


## Concrete Steps

Run repository checks from `/Users/shinzui/Keikaku/bokuno/notion-cli`:

```bash
nix fmt
nix flake check -L
```

The completed live verification followed this shape, using disposable names and configured
integration IDs:

```bash
ntn datasource add-prop <DS> --name <TEMP_PROP> --type select --options "EP48 Original"

ntn datasource update-option <DS> \
  --prop <TEMP_PROP> --option "EP48 Original" --to "EP48 Desired"
# Expected with the current API: exit 1; the CLI says Notion accepted but did not apply it.

ntn datasource get <DS> --json
# Expected: the option still has the same ID and the name "EP48 Original".

ntn datasource remove-option <DS> --prop <TEMP_PROP> --option "EP48 Original"
# Expected: exit 1 with the data-loss warning; schema and page value remain unchanged.

ntn datasource remove-option <DS> --prop <TEMP_PROP> --option "EP48 Original" --force
# Expected: the option is absent and a previously tagged page reads select: null.
```


## Validation and Acceptance

- An ignored name update exits nonzero and does not print the schema-update success message.
- A color update surfaces Notion's HTTP 400 response.
- The response predicate accepts the requested name/color only on the target option ID and
  rejects an unchanged target or a desired name attached to a different ID.
- Removal without `--force` exits nonzero and leaves both schema and page data unchanged.
- Forced removal drops the option and clears the property on a page which used it.
- CLI help and embedded documentation state the current Notion limitation.
- `nix flake check -L` passes all 205 tests plus formatting and repository checks.
- No disposable live-test properties or pages remain active after the smoke test.


## Idempotence and Recovery

An unsupported `update-option` request leaves the remote schema unchanged and exits nonzero,
so retrying it is safe but will produce the same result until the upstream API changes. The
read-after-write check prevents an ignored request from becoming an apparent success.

`remove-option` is intentionally not reversible. Re-adding an option creates a new option and
does not restore values cleared from pages. The command therefore refuses without `--force`.
If a validation or PATCH request fails before Notion accepts it, other properties remain
untouched because the CLI submits only the target property.


## Interfaces and Dependencies

- `optionUpdateApplied :: Maybe Text -> Text -> Maybe SelectColor -> Vector SelectOption -> Bool`
  in `SchemaParse.hs` checks the PATCH response.
- `updateOptionByName` still constructs the existing option update while retaining its ID.
- `removeOptionByName` validates requested names and builds the remaining option vector.
- `parseSelectColorE` validates CLI color names before the request.
- `updateDataSource` from `mori://shinzui/notion-client/packages/notion-client` returns the
  `DataSourceObject` whose schema is used for verification.
- `notion-cli-exe/help/databases.md` and
  `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` describe both commands.


## Revision Notes

- 2026-07-06 — Implemented `update-option`, force-gated `remove-option`, pure mutation helpers,
  parser and handler wiring, unit tests, and embedded documentation. Live API verification was
  deferred because credentials were unavailable.
- 2026-09-15 — Re-audited the plan with configured integration credentials. Confirmed that
  the original wire representation matches the client and API schema, but disproved the
  in-place rename/recolor premise: name changes return success without applying, and color
  changes are rejected. Added response verification, three regression tests, current help
  text, and successful guarded/forced-removal smoke evidence. Marked the plan complete because
  the CLI now represents all currently available server behavior without false success.
