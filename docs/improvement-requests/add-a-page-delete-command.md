---
type: Improvement Request
title: Add a page delete command
description: >-
  Add `ntn page delete` to move a page to the trash, so removing a mistaken database row doesn't
  require knowing that a page is also a block.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-6
status: completed
completedAt: "2026-10-13T00:17:00Z"
resolution: >-
  Delivered in docs/plans/56-add-page-deletion-with-terminal-confirmation.md.
  page delete uses an in_trash-only page update, terminal confirmation and --yes,
  preserves aliases, and reports the retrieved title and canonical ID.
  AC-1 passed live for UUID and alias targets, datasource query omission, and
  Notion UI restoration with the same UUID, properties and blocks. Current
  app.notion.com URLs also passed a separate live trash/no-op probe.
  AC-2 passed terminal approval, no/blank/EOF cancellation, redirected-stdin
  refusal (exit 1), and --yes with /dev/null; 381 unit tests passed.
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn page delete <page-id-or-alias>` moves the page to the trash and prints its title and ID.
    verification: >-
      Delete a scratch database row, confirm it no longer appears in `ntn datasource query`, and
      restore it from the Notion trash.
  - id: AC-2
    statement: >-
      The command asks for confirmation unless `--yes` is passed, and refuses when stdin is not a
      terminal and `--yes` is missing.
    verification: Run it with and without `--yes`, from a terminal and with stdin redirected.
targetPlan: docs/plans/56-add-page-deletion-with-terminal-confirmation.md
timestamp: "2026-10-13T00:17:00Z"
---

# Add a page delete command

## Context

`ntn page` has `create`, `get`, `set` and `edit` but no `delete`. `ntn block delete
<page-id>` works because a page is a block, but agent skills in `mori://shinzui/tan-os` each
carry a note explaining that. Cleaning up after a failed batch create is the common case.

## Requested change

Add `ntn page delete`, sending `in_trash: true` through the page update endpoint (or the block
delete endpoint), with a confirmation prompt and `--yes`.

## Implementation planning

Linked to [Add page deletion with terminal confirmation](../plans/56-add-page-deletion-with-terminal-confirmation.md) on 2026-10-12. Intention: `intention_01m4ryjk38e3tbt0hkgcqnrgp0`. Implementation and acceptance are complete.

## Acceptance evidence

On 2026-10-13 UTC, workspace `shinzui` used disposable database
`084d7aad-2992-4404-b6f8-4e2b4fd122a5`, datasource
`742862fb-f141-4cfb-88b9-ed4c0d7da4c1`, and row
`3f899d8a-8dd8-81a5-8b81-d3775fc78d1d` (title `ExecPlan 56 scratch row`,
alias `execplan-56-scratch`) under `test-page`.

AC-1 passed: terminal YES with the UUID printed its title and canonical ID and
removed the row from ordinary datasource query output. Chrome's Notion trash view
showed the trash banner and Restore page button. Clicking Restore page recovered
the same UUID, exact properties and block objects (including IDs and formatting),
verified through the retained alias, and restored query membership. Deleting that
alias with --yes and stdin from /dev/null trashed it again. An already-trashed
alias invocation exited 0 without another update. A second disposable page,
`3f899d8a-8dd8-81b3-8ac2-f87eee0b4290`, verified deletion and repeatable no-op
through its API-returned app.notion.com URL.

AC-2 passed using real pseudo-terminal stdin: no, blank and EOF each exited 0
with cancellation and the row still active; YES exited 0 with successful trash
output. Nonterminal stdin without --yes exited 1 with the --yes instruction.
Unit tests also prove --yes leaves stdin unread, declined/refused paths have
zero writes, and API failures produce no success output. All 381 tests passed.

Both disposable pages were trashed. The disposable database was deleted through
the existing block endpoint, and block retrieval verified `in_trash: true`.
The scratch row alias remains, as required by the restoration contract.
