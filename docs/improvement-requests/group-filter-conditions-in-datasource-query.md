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
status: completed
completedAt: "2026-10-12T23:43:36Z"
resolution: >-
  Delivered in docs/plans/55-support-grouped-data-source-filters-through-json-input.md.
  --filter-json FILE (or - for stdin) preserves nested AND/OR filters, validates
  malformed/unsupported shapes locally, and retains safe completeness behavior.
  AC-1 passed against eight live disposable rows: Proposed AND (A OR B) returned
  exactly three expected IDs and matched the equivalent direct API request,
  for file, stdin, and database-ID inputs. Sorting and limit 2 passed too.
  AC-2 passed with all existing filter tests unchanged and a live legacy flat OR
  query returning six expected rows. All 364 unit tests and the credential-free
  CLI fixture pass. Scratch resources were trashed and verified.
  See docs/adr/0008-validate-grouped-json-filters-before-query-dispatch.md.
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
timestamp: "2026-10-12T23:43:36Z"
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

Linked to [Support grouped data-source filters through JSON input](../plans/55-support-grouped-data-source-filters-through-json-input.md) on 2026-10-12. Intention: `intention_01m4ryjfane3av70gtxv3pzmnq`. Both acceptance criteria passed during implementation; the report is completed.

## Acceptance evidence

On 2026-10-12, workspace `shinzui` used disposable database
`a25def59-ce49-4374-9869-44f3da66c21d` and data source
`8c0f2233-290b-4311-834e-39e336663cf5`. Eight rows covered every combination
of Proposed/Other and the A/B checkboxes. The CLI and direct API returned only
`3f799d8a-8dd8-81c4-affe-deedab3c241a`,
`3f799d8a-8dd8-81b2-89c2-ff1c105b94bc`, and
`3f799d8a-8dd8-81dc-a350-d80b3b724fb4` for the nested condition. File and stdin
inputs and the database-ID resolution path returned identical sets, exit 0.
The legacy `--filter-status Proposed --where A:eq:true --filter-logic or`
returned six rows, preserving its flat OR meaning. The scratch database was
trashed and its `in_trash` state verified.
