---
type: Improvement Request
title: Return comment rich text in JSON output
description: >-
  Add the comment's rich text runs to the JSON that `ntn comment list --json` and
  `ntn comment add --json` print, so a caller can check that a mention tag became a real
  mention without calling the Notion API directly.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-15T23:45:00Z"
requestId: IR-10
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn comment list --json` includes a `rich_text` array for each comment, holding the runs
      exactly as Notion returned them, with each run's `type`, `plain_text`, annotations and, for
      a mention, the `mention` object with its user or page ID.
    verification: >-
      Live check on a disposable page. Add a comment with `--markdown` that holds a
      `<mention-user>` tag, then assert that `comment list --json` shows a run with
      `type = "mention"` and the expected user ID.
  - id: AC-2
    statement: >-
      `ntn comment add --json` includes the same `rich_text` array for the comment it created.
    verification: The same live check, reading the output of `comment add --json`.
  - id: AC-3
    statement: >-
      The existing `text` field stays as it is, so callers that read it keep working.
    verification: Unit test of `commentToJson` that checks both fields.
timestamp: "2026-10-15T23:45:00Z"
---

# Return comment rich text in JSON output

## Context

IR-8 made `ntn comment add --markdown` accept inline markdown, mention tags included. Nothing
in the CLI can show whether a tag became a real mention. `commentToJson` in
`notion-cli-exe/src/NotionCli/Commands/Comment/Print.hs` (lines 51–61) prints `id`, `parent`,
`discussion_id`, `created_time`, `created_by` and `text`. `text` joins the `plain_text` of every
run (`extractCommentText`, lines 63–64), so the type of each run and its mention target are lost.
`comment add --json` goes through the same function.

IR-9's acceptance evidence already hit this gap. It verified comment rich text through the
API's `GET /v1/comments` "because existing CLI comment JSON exposes flattened text."

The work-planner skill in `mori://shinzui/tan-os`
(`agents/skills/work-planner/SKILL.md`) hit it on 2026-10-15. It asked Holly to verify a Task
with this command:

```bash
ntn -w tan comment add 3f701cd0-1a49-8188-9a96-cbf63b7d1581 --markdown --json \
  '<mention-user url="user://8a5f1218-c23d-4814-8163-c3ed14a37150"/> Multiple MLSs per region is live for Marin, …'
```

Both that output and `ntn -w tan comment list <page> --json` returned only
`"text": "@Holly Brown Multiple MLSs per region is live for Marin, …"`. The display name suggests
a real mention, but plain text can't tell a mention from typed text. ntn has no raw API command,
and the skill had no other way into the workspace. The mention was reported as unconfirmed, and
the user had to check it in the Notion UI.

The same gap affects any caller that posts a mention-bearing comment and wants to confirm that
the person was notified.

## Requested change

Add a `rich_text` field to `commentToJson` with the comment's `richText` vector encoded as
Notion returns it. Keep `text` alongside it. `block children --json` already exposes block rich
text, so this brings comments in line with blocks.
