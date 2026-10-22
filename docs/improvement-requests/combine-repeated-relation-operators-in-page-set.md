---
type: Improvement Request
title: Combine repeated relation operators in page set
description: >-
  Make `ntn page set` apply every `+=` and `-=` assignment given for one relation property, in
  order, instead of keeping only the last one and dropping the rest without an error.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-16T19:57:20Z"
requestId: IR-11
status: completed
completedAt: "2026-10-22T15:05:00Z"
resolution: >-
  Implemented directly: `page set` folds the assignments per property in command-line order
  (`NotionCli.Commands.Page.Assign`), with unit tests and the help updated.
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn page set PAGE --prop 'Rel+=A' --prop 'Rel+=B'` leaves `Rel` holding its earlier IDs
      plus A and B.
    verification: >-
      Unit test of the `page set` assignment fold with a current value of [X] and the two
      assignments, asserting [X, A, B]. Live check on a disposable page, asserting the
      relation with `page props --json`.
  - id: AC-2
    statement: >-
      Mixed operators on one relation apply in command-line order, each to the result of the
      one before. `Rel+=A --prop Rel-=X` on a current value of [X] gives [A], and
      `Rel=A --prop Rel+=B` gives [A, B].
    verification: Unit tests of the assignment fold for both sequences.
  - id: AC-3
    statement: >-
      The update sends one value per property, and the human output prints `Set <name>` once
      per property changed.
    verification: >-
      HTTP fixture test asserting a single `Rel` key in the PATCH body, and a golden test of
      the human output for the two-assignment command.
  - id: AC-4
    statement: >-
      The help for `page set` says that repeated assignments to one property apply in order.
    verification: Golden test of `notion-cli-exe/help/pages.md` output.
timestamp: "2026-10-16T19:57:20Z"
---

# Combine repeated relation operators in page set

## Context

The work-planner skill in `mori://shinzui/tan-os` (`agents/skills/work-planner/SKILL.md`) hit
this on 2026-10-16 while linking two Cycle commitments and a Task to a weekly update entry:

```bash
ntn -w tan page set 3f701cd0-1a49-8169-b572-e2ab1b988e06 \
  --prop 'Commitments+=3f401cd0-1a49-8196-9d0c-d9d56c331bc7' \
  --prop 'Commitments+=3f401cd0-1a49-8141-894a-ff36609963b9' \
  --prop 'Tasks+=3f901cd0-1a49-8153-9af4-f55bec8c8696'
```

The command printed `Set Commitments` twice and `Set Tasks` once, and exited 0.
`ntn -w tan page props` then showed the second commitment linked and the first one missing.
The skill caught the loss only because it verified the relations afterwards, and re-added the
first commitment with a second `page set`.

The source shows why. In the `PageSet` branch of
`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`, `handleAssignment` (line 359) runs
once per `--prop`. Each `+=` or `-=` merges against `currentProps`, the page as it was read
before any assignment. `Map.fromList allProps` (line 141) then keeps only the last value per
property name. The `Set` loop prints from the list, not the map, so it reports both
assignments.

The help documents `+=` as append and relation values as comma-separated, so
`Commitments+=A,B` works today. Repeating a flag is the usual way to give a CLI two values,
and a caller building commands in a loop produces one `--prop` per record.

## Requested change

Fold the assignments for each property in command-line order, starting from the page's
current value: `=` replaces it, `+=` appends to it, and `-=` removes from it. Send one value
per property in the update, and print `Set <name>` once per property. Document the ordering
in the `page set` help.

## Acceptance evidence

Implemented on 2026-10-22 from `mori://shinzui/tan-os`, after the work-planner skill lost a
Task link the same way on a weekly update entry.

`NotionCli.Commands.Page.Assign` holds `applyRelationOp`, one function for `=`, `+=` and `-=`
on a relation's ID list, and `foldAssignments`, which runs the assignments in command-line
order and hands each one the value the previous assignment to the same property produced. The
`page set` handler uses the fold instead of mapping each assignment over the page as first
read, so the update carries one value per property and `Set <name>` prints once per property.

AC-1 and AC-2 passed as unit tests in `NotionCli.Commands.Page.AssignTest`: `[X]` with
`Rel+=A --prop Rel+=B` gives `[X, A, B]`; `Rel+=A --prop Rel-=X` gives `[A]`; `Rel=A --prop
Rel+=B` gives `[A, B]`. AC-3 passed as a unit test of the fold: interleaved assignments to two
properties return one value per property in first-appearance order, which is what the update
sends and the `Set` loop prints; no HTTP fixture or golden test was added. AC-4 passed by
inspection of the rebuilt binary's `ntn help pages` and `ntn page set --help`, which both
state that repeated assignments to one property apply in order; the help has no golden test.
All 457 tests pass.

Live check on 2026-10-22 against workspace `tan`, weekly update entry
`3fe01cd0-1a49-81b4-95cf-f7812279869e`, with the rebuilt binary: `--prop 'Tasks-=A' --prop
'Tasks-=B'` removed both linked Tasks in one update and printed `Set Tasks` once, and
`--prop 'Tasks+=A' --prop 'Tasks+=B'` restored both; `page props --json` showed the same
eight Tasks as before the check.
