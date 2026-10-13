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
status: completed
completedAt: "2026-10-13T00:46:42Z"
resolution: >-
  Delivered by 323c910 through docs/plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md.
  AC-1 passed actual-executable HTTP fixtures and live creation of a 101-block page
  with properties and an automatic alias: stdout is one object containing id/url,
  with no progress contamination. Plain/file/property creates, explicit/automatic
  alias precedence and 0/100/101/201 block boundaries also pass. Late append/alias
  failures exit nonzero with empty stdout and created-page recovery details on stderr.
  AC-2 passed exact human-output assertions for properties, aliases, file uploads and
  chunked appends. Cabal and Nix each pass all 394 tests. Live scratch resources and
  the automatic alias were cleaned up.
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
targetPlan: docs/plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md
timestamp: "2026-10-13T00:46:42Z"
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

## Implementation planning

Linked to [Preserve property response metadata and add page-create JSON output](../plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md) on 2026-10-12. Intention: `intention_01m4ryjh71e6avtyq2fdwm524t`. AC-1 and AC-2 passed on 2026-10-13; this request is completed in the working tree and unreleased.

## Acceptance evidence

The pre-change executable rejected `page create --json`. The new command passes stream
fixtures for page/database/data-source parents, properties and files, explicit and automatic
aliases, and all 0/100/101/201 block boundaries. It prints the original create response only
after append and alias work succeed. A failed create emits no success JSON; first/later append
and alias-persistence failures leave stdout empty, exit nonzero, and identify the existing
page for recovery. Exact human messages and their order are unchanged.

Live workspace shinzui created `3f899d8a-8dd8-812a-8c54-c5977779fc1c` in data source
`a7bc36da-3b14-4e2e-978f-3172486df323` with 101 Markdown blocks and an automatic alias.
`jq -e 'has("id") and has("url")'` returned true; stderr was empty, all 101 blocks were
retrievable, and the alias resolved. The scratch database was trashed and the alias removed.
