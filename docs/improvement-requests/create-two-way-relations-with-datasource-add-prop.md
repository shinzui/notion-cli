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
status: proposed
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
timestamp: "2026-10-12T21:05:28Z"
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

Linked to [Create two-way relations with named reverse properties](../plans/54-create-two-way-relations-with-named-reverse-properties.md) on 2026-10-12. Intention: `intention_01m4ryjdfkeemtj7jqnacbm5hz`. This report remains open until its acceptance is verified.
