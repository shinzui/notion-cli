---
type: Improvement Request
title: Add a page edit command for targeted markdown updates
description: >-
  Expose Notion's page markdown update endpoint through ntn so an agent can change one exact
  passage of an existing page, or insert after one, without rewriting blocks and without
  overwriting edits a person made in Notion.
generated:
  by: anthropic-claude-code/claude-opus-5
  at: "2026-09-15T21:10:00Z"
requestId: IR-1
status: completed
completedAt: "2026-09-15T21:05:00Z"
resolution: >-
  Delivered as `ntn page edit` in notion-cli
  (docs/plans/50-add-a-page-edit-command-for-targeted-markdown-updates.md). AC-1 to AC-6 were
  verified by unit tests and live runs against a scratch page. Notion silently skips an unmatched
  `old_str` when another update in the same request applies, so ntn checks every search string
  against the current page before sending a multi-replacement edit. A mismatch exits with status 3
  and names the failing strings; invalid flags exit with status 2. Edited blocks also keep their
  IDs and comments. `allow_deleting_content` guards only child pages and databases. See
  docs/adr/0002-page-content-edits-use-exact-match-markdown-updates.md.
targetPlan: docs/plans/50-add-a-page-edit-command-for-targeted-markdown-updates.md
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn page edit PAGE --replace OLD NEW` sends one `update_content` request whose
      `content_updates` hold every `--replace` pair in order, and prints the page markdown
      Notion returns.
    verification: >-
      Unit test of the request encoding, then a live run against a scratch page comparing
      `ntn page get --markdown` before and after.
  - id: AC-2
    statement: >-
      When an OLD string is not found in the page, or matches more than once without
      `--replace-all`, nothing on the page changes and ntn exits non-zero with a message that
      names the failing OLD string.
    verification: >-
      Live run against a scratch page with an OLD string edited away in the Notion UI first,
      confirming the page markdown is byte-identical afterwards and the exit status is non-zero.
  - id: AC-3
    statement: >-
      `ntn page edit PAGE --insert-after SELECTION CONTENT`, `--insert-start CONTENT` and
      `--insert-end CONTENT` send `insert_content` with `after` or `position` and leave all
      existing content unchanged.
    verification: >-
      Live run against a scratch page, diffing the markdown before and after to show only the
      inserted lines were added.
  - id: AC-4
    statement: >-
      ntn never sends `allow_deleting_content: true` unless the user passes an explicit
      `--allow-deleting-content` flag.
    verification: Unit test of the request encoding with and without the flag.
  - id: AC-5
    statement: >-
      Content text can be read from a file or stdin, so multi-line markdown and mention tags
      such as `<mention-user url="user://UUID"/>` pass through unchanged.
    verification: >-
      Live run that replaces `@name` plain text with a mention tag read from a file, then
      `ntn block get BLOCK --json` shows a rich text item of type `mention`.
  - id: AC-6
    statement: >-
      Block IDs and comment threads attached to blocks outside the edited passage are the
      same after an edit as before it.
    verification: >-
      Live run on a scratch page with a comment on an untouched block, comparing
      `ntn block children PAGE --json` IDs and `ntn comment` output before and after.
---

# Add a page edit command for targeted markdown updates

## Context

The `weekly-status-update` skill in `mori://shinzui/tan-os` (project-relative path
`agents/skills/weekly-status-update/SKILL.md`; the artifact-level URI is pending) edits a
person's weekly status page in Notion several times a week. That person also edits the same
page directly in Notion. The skill must never lose those edits.

Today the only ntn commands that change existing page content work block by block, and both
destroy information:

- `ntn block update BLOCK TEXT` replaces the block's whole `rich_text` with one plain `text`
  run built by `mkRichText`
  (`notion-cli-exe/src/NotionCli/Commands/Block/Handler.hs`, update case). Bold, code, links
  and @mentions a person added in Notion are erased, and no markup in TEXT is parsed.
- ntn has no conflict check. If the block changed between the agent's read and its write,
  the write silently overwrites it.

The client library already has the right primitive. `notion-client` defines
`PATCH /v1/pages/{id}/markdown` as `updatePageMarkdown` with `UpdateContent`,
`InsertContent`, `ReplaceContentRange` and `ReplaceContent` variants
(`mori://shinzui/notion-client`, `src/Notion/V1/Pages.hs`), and
`notion-client-example/MarkdownDemo.hs` exercises search-and-replace. ntn never calls it.

`update_content` is conflict-safe by construction. Notion's reference types
(`@notionhq/client` `src/api-endpoints/pages.ts`, `UpdatePageMarkdownBodyParameters`) state
that `old_str` "must exactly match the page content" and that the operation fails on multiple
matches unless `replace_all_matches` is set. If a person has changed the passage in Notion, the
agent's `old_str` no longer matches and the edit fails instead of overwriting. Everything
outside the matched passage is left to Notion, so its formatting and mentions survive.

## Requested change

Add `ntn page edit PAGE` with these operations, which map one to one onto the endpoint:

| Flag | Request |
| --- | --- |
| `--replace OLD NEW` (repeatable) | `update_content` with one `content_updates` entry per pair |
| `--replace-all` | sets `replace_all_matches` on every pair |
| `--replace-range SELECTION CONTENT` | `replace_content_range` |
| `--insert-after SELECTION CONTENT` | `insert_content` with `after` |
| `--insert-start CONTENT`, `--insert-end CONTENT` | `insert_content` with `position` |
| `--allow-deleting-content` | sets `allow_deleting_content`; off by default |

Whole-page `replace_content` is deliberately left out of this request: it is the operation
that can overwrite a person's edits, and the skill does not need it.

Long or multi-line values need a file or stdin form (for example `--replace-file PATH`
holding a JSON array of `{old_str, new_str}` pairs), because shell arguments are awkward for
markdown and mention tags.

On failure, print Notion's error `code` and `message`. A validation error caused by an
unmatched `old_str` should be distinguishable from a network or auth failure, by message and
ideally by exit status, so an agent can re-read the page and redraft instead of retrying.

## Unknowns to settle during implementation

- Whether Notion rejects an unmatched `old_str` with `validation_error` or reports it some
  other way. AC-2 requires the page to be unchanged either way.
- Whether a `<mention-user>` tag in `new_str` becomes a real mention (AC-5).
- Whether edited blocks keep their IDs and comments. AC-6 only covers blocks outside the
  edited passage; the result for edited blocks should be recorded in the plan.

## Related library work

This request can be implemented against `notion-client` as it is today. Parts of
`mori://shinzui/notion-client/masterplans/1-reach-parity-with-the-official-notion-js-sdk-on-the-published-rest-api`
improve it but are not required:

- EP-2 (typed error codes) lets ntn match on `ValidationError` instead of a string.
- EP-6 adds `InsertContentRequest.position`. Until then `--insert-start` and `--insert-end`
  can be omitted, or `--insert-end` can use `insert_content` with no `after`, which the
  reference types document as appending.
- EP-3 adds `allow_async`, which ntn does not need for page-sized edits.
