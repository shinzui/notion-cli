---
type: Improvement Request
title: Create two-way relations with datasource add-prop
description: >-
  Let `ntn datasource add-prop --type relation` create a two-way (dual) relation with a named
  reverse property, so a synced relation no longer needs a hand-written API PATCH.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-3
status: completed
completedAt: "2026-10-12T23:00:56Z"
resolution: >-
  Delivered in docs/plans/54-create-two-way-relations-with-named-reverse-properties.md.
  --dual REVERSE_NAME requests a named two-way relation in a single schema update;
  omission retains the one-way request and help explains the default. AC-1 passed
  against two disposable data sources with named reverse schemas and row synchronization
  in both directions. AC-2 passed with exact request-body tests and built CLI help.
  All 279 unit tests and seven credential-free HTTP command scenarios passed.
  Invalid arguments make no API calls; inaccessible targets report an API error
  without success output. See docs/adr/0006-create-reverse-relations-through-a-single-schema-update.md.
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn datasource add-prop <ds> --name N --type relation --related-ds <other> --dual REVERSE`
      creates a `dual_property` relation whose synced property on the other data source is named
      REVERSE.
    verification: >-
      Run it against two scratch data sources, then check `ntn datasource get <other> --json`
      shows REVERSE and `ntn datasource get <ds>` reports "two-way, synced: REVERSE".
  - id: AC-2
    statement: >-
      Without `--dual`, the command keeps creating a one-way relation, and its help says so.
    verification: Unit test of the request body for both cases, plus `ntn datasource add-prop --help`.
targetPlan: docs/plans/54-create-two-way-relations-with-named-reverse-properties.md
timestamp: "2026-10-12T23:00:56Z"
---

# Create two-way relations with datasource add-prop

## Context

`ntn datasource add-prop --type relation --related-ds <id>` always sends a
`single_property` relation. `docs/plans/18-improve-bidirectional-relations.md` added display
of dual relations in `datasource get` and `page props`, and `+=`/`-=` editing, but not
creating them.

When the TAN work system in `mori://shinzui/tan-os` added its Areas database on 2026-10-12, the
two-way Commitments ↔ Area relation had to be created with a direct
`PATCH /v1/data_sources/<id>` using the workspace token from `~/.config/ntn/config.kdl`. Every
relation in that system is two-way except one, so this comes up whenever a database is added.

## Requested change

Add a `--dual REVERSE_NAME` option to `datasource add-prop` for relation properties. It sends
`{"relation": {"data_source_id": …, "type": "dual_property", "dual_property": {"synced_property_name": REVERSE_NAME}}}`.
Converting an existing one-way relation to two-way would be useful too, but it's optional.

## Implementation planning

Linked to [Create two-way relations with named reverse properties](../plans/54-create-two-way-relations-with-named-reverse-properties.md) on 2026-10-12. Intention: `intention_01m4ryjdfkeemtj7jqnacbm5hz`. Implementation and acceptance are complete; evidence follows.

## Acceptance evidence

On 2026-10-12, the built executable in workspace `shinzui` created `Area` on
data source `5ea42ae0-9e12-48d6-9de5-567bc1920daa` targeting
`c27889fe-2e2d-4231-b165-a4ab5a95fab3` with `--dual Commitments`. The add
response and source display reported `two-way, synced: Commitments`; both retrieved
schemas reported `dual_property` with matching synced IDs and names. The target
property was named `Commitments`. All schema commands exited zero.

Setting the left row's Area synchronized the right row's Commitments. Removing and
adding the relation from the right synchronized the left row; all updates and
reads exited zero. Creating `One-way probe` without --dual returned
`single_property` and left the target schema unchanged. The built
`datasource add-prop --help` and `help databases` both explain --dual and the
one-way default. The plan records resource IDs and detailed results; both
disposable rows and databases were subsequently trashed successfully.

Request construction tests compare the complete single and dual PATCH bodies,
including absence of a fabricated reverse ID. The HTTP fixture in
`scripts/test-dual-relation-cli.py` proves invalid flags cause zero calls and API
rejection produces exit 1 without success output.
