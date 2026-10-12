---
type: Improvement Request
title: Group filter conditions in datasource query
description: >-
  Let `ntn datasource query` combine AND and OR in one query, such as "Status is Proposed and
  (Stakeholders contains me or Proposed by contains me)", which `--filter-logic` can't express
  because it applies to every condition.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-4
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      One `ntn datasource query` call can express a condition AND an OR group of two or more
      conditions, and returns the same rows as the equivalent Notion compound filter.
    verification: >-
      Query a scratch data source with rows covering every combination and compare the result
      with a direct API call using a nested `and`/`or` filter.
  - id: AC-2
    statement: Existing `--where`, `--filter-status` and `--filter-logic` usage keeps its current meaning.
    verification: Existing filter tests pass unchanged.
targetPlan: docs/plans/55-support-grouped-data-source-filters-through-json-input.md
timestamp: "2026-10-12T21:05:28Z"
---

# Group filter conditions in datasource query

## Context

`ntn help filtering` says `--filter-logic or` "applies to all filters, including legacy
--filter and --filter-status flags". So `--filter-status Proposed --where 'A' --where 'B'
--filter-logic or` returns every row matching any of the three, not Proposed rows matching A or
B. Notion's filter API supports one level of nesting (an `and` of `or` groups, or the reverse).

The `tan-work-system` skill in `mori://shinzui/tan-os` (project-relative path
`agents/skills/tan-work-system/SKILL.md`; the artifact-level URI is pending) lists decisions
waiting on a person by running one query per people property and merging the output with
`sort -u`.

## Requested change

Add a way to group conditions. Two options:

- A repeatable `--any 'P:op:v,P:op:v'` group that is ORed internally and ANDed with the other
  conditions.
- A `--filter-json FILE` escape hatch that sends a Notion filter object as written.

Either one covers the case above. The second also covers anything the flags can't.

## Implementation planning

Linked to [Support grouped data-source filters through JSON input](../plans/55-support-grouped-data-source-filters-through-json-input.md) on 2026-10-12. Intention: `intention_01m4ryjfane3av70gtxv3pzmnq`. This report remains open until its acceptance is verified.
