---
type: Improvement Request
title: Print the created page as JSON from page create
description: >-
  Add `--json` to `ntn page create` so scripts get the new page's ID and URL without parsing
  the human-readable output.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-5
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn page create … --json` prints one JSON object with at least `id` and `url` on stdout,
      and nothing else.
    verification: Create a page in a scratch data source and parse the output with `jq -r .id`.
  - id: AC-2
    statement: Without `--json`, the output is unchanged.
    verification: Existing page create tests pass unchanged.
---

# Print the created page as JSON from page create

## Context

`ntn page create` prints the URL and ID as text. Most other commands, including `page props`,
`page get`, `block add` and `comment add`, accept `--json`. The `tan-work-system` skill's
`records.py` in `mori://shinzui/tan-os` (project-relative path
`agents/skills/tan-work-system/scripts/records.py`; the artifact-level URI is pending) creates
records in batches and finds each new ID with a regular expression over the output.

## Requested change

Add `--json`. Printing the created page object is enough, since it carries `id` and `url`.
