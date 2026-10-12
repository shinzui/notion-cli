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
status: proposed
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
timestamp: "2026-10-12T21:05:28Z"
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

Linked to [Add page deletion with terminal confirmation](../plans/56-add-page-deletion-with-terminal-confirmation.md) on 2026-10-12. Intention: `intention_01m4ryjk38e3tbt0hkgcqnrgp0`. This report remains open until its acceptance is verified.
