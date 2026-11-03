---
type: Improvement Request
title: Print data sources as JSON from database datasources
description: >-
  Add `--json` to `ntn database datasources` so a script gets each data source's ID and name
  without parsing the formatted list or going through `database get`.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-11-03T15:53:03Z"
requestId: IR-18
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn database datasources <database> --json` prints one JSON array on stdout and nothing
      else, with one object per data source, each holding `id` and `name`.
    verification: >-
      HTTP fixture test with a two-data-source database, asserting the exact stdout. Then a live
      check on a scratch database with `jq -e 'all(.[]; has("id") and has("name"))'`.
  - id: AC-2
    statement: >-
      The array equals the `data_sources` value that `ntn database get <database> --json` prints
      for the same database.
    verification: >-
      Live check on a scratch database, comparing the two with
      `diff <(ntn database datasources <database> --json | jq -S .) <(ntn database get <database> --json | jq -S .data_sources)`.
  - id: AC-3
    statement: A database with no data sources prints `[]` and exits 0.
    verification: HTTP fixture test with an empty `data_sources` response.
  - id: AC-4
    statement: Without `--json`, the output is unchanged, including `(no data sources)`.
    verification: >-
      Exact-output tests of the formatted list, with and without data sources, written against
      the current command before the flag is added.
timestamp: "2026-11-03T15:53:03Z"
---

# Print data sources as JSON from database datasources

## Context

`ntn database datasources` prints a formatted list and takes no options besides the database.
Adding a view to a database needs the data source ID, because `ntn view create` takes it, so
this is the command a script reaches for. The friction came up on 2026-11-03 in a session using
the `work-planner` skill in `mori://shinzui/tan-os` (project-relative path
`agents/skills/work-planner/SKILL.md`; the artifact-level URI is pending). The entry is in
`work-planning/tool-friction.md` in the same project.

Passing `--json` fails because the parser rejects it. Checked on 51722d6, the command exits 1
with stdout empty and prints ``Invalid option `--json'`` and the usage text on stderr. The script
in that session failed with a `JSONDecodeError`.

The workaround is `ntn database get <database> --json | jq '.data_sources'`.

Scope check: `ntn database create --json` doesn't need changing. Its handler prints through the
same `printDatabaseJson` as `database get --json`, so its output already has `data_sources` with
each `id` and `name`. That comes from reading the source, not from a live create.

## Requested change

Add `--json` to `ntn database datasources`, printing the same `{id, name}` array that
`database get --json` holds under `data_sources`.
