---
type: Improvement Request
title: Add comment update and delete commands
description: >-
  Add `ntn comment update` and `ntn comment delete` so a comment posted with the wrong wording
  can be corrected or removed from the CLI, within Notion's rule that a connection can only
  change comments it created.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-11-03T15:53:03Z"
requestId: IR-19
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn comment update <comment-id>` replaces the comment's text from a `TEXT` argument or
      `--stdin`, as plain text or with `--markdown`, and keeps its comment ID and discussion ID.
    verification: >-
      Live check on a disposable page. Create a comment with `comment add --json`, update it once
      in plain text and once with `--markdown`, and assert with `comment list --json` that the
      `id` and `discussion_id` are unchanged and the text is new.
  - id: AC-2
    statement: >-
      `ntn comment delete <comment-id>` deletes the comment. It asks for confirmation unless
      `--yes` is passed, and refuses when stdin is not a terminal and `--yes` is missing, as
      `page delete` does.
    verification: >-
      Live check on a disposable page, running it with and without `--yes`, from a terminal and
      with stdin redirected. Assert that a refused or declined delete leaves the comment in
      `comment list --json` and that an approved delete removes it.
  - id: AC-3
    statement: >-
      When Notion answers 404, both commands exit non-zero with stdout empty and an error saying
      the comment doesn't exist or wasn't created by this token's connection.
    verification: >-
      HTTP fixture tests of a 404 for the PATCH and the DELETE. Then a live check against a
      comment that a different connection created, confirming the comment is unchanged.
  - id: AC-4
    statement: >-
      The result of trying both commands under a personal access token, on a comment posted by
      that token with `comment add --display-as user`, is recorded in this request's acceptance
      evidence, and the commands behave as AC-1 and AC-2 say or as AC-3 says.
    verification: >-
      Live check on a disposable page under a personal access token, once for update and once for
      delete, with the HTTP status and the resulting comment state recorded.
  - id: AC-5
    statement: >-
      With `--json`, both commands print the returned comment in the shape `comment add --json`
      uses, including the partial form when Notion returns only an ID.
    verification: HTTP fixture tests of a full and a partial comment response for each command.
timestamp: "2026-11-03T15:53:03Z"
---

# Add comment update and delete commands

## Context

`ntn comment` has only `list` and `add`, so a posted comment can't be changed from the CLI. The
friction came up twice in sessions using the `work-planner` skill in `mori://shinzui/tan-os`
(project-relative path `agents/skills/work-planner/SKILL.md`; the artifact-level URI is pending).
Both entries are in `work-planning/tool-friction.md` in the same project:

- On 2026-11-03, a reply posted to a colleague with
  `comment add --discussion <id> --stdin --markdown --display-as user` needed softer wording
  minutes later, and it stayed as posted.
- On 2026-10-19, a comment that repeated part of an existing thread had to be removed in the
  Notion UI.

There is no CLI workaround. The only option is to post a follow-up comment or use the Notion UI.

## API support

Notion's REST API supports both operations. This comes from its reference pages as read on
2026-11-03, [Update a comment](https://developers.notion.com/reference/update-a-comment) and
[Delete a comment](https://developers.notion.com/reference/delete-a-comment). Neither has been
exercised from `ntn` yet.

- `PATCH /v1/comments/{comment_id}` takes exactly one of `rich_text` or `markdown`, with an
  optional `markdown_version` that is rejected alongside `rich_text`. The documented body has no
  display name or attachments, so an update changes only the text.
- `DELETE /v1/comments/{comment_id}` takes no body and returns the deleted comment.
- Both need the insert comment capability and return 403 without it.
- The only `Notion-Version` either page lists is `2026-03-11`, which is the default in
  `mori://shinzui/notion-client`.

The limit is stated the same way for both: "A connection can only update comments that it
created", and likewise for delete, with a 404 for a comment created by "another user or
connection". Three things follow:

- A comment created by another user or through a different connection can't be changed with these
  commands, and Notion's answer can't be told apart from a comment that doesn't exist. AC-3 makes
  the error say so.
- The docs speak of the connection, not the person. They don't say how a personal access token
  counts, in particular for a comment posted with `--display-as user`, which is the case that
  prompted this request. AC-4 settles it with a live check.
- Comment Markdown is inline only. Per the update page, block-level syntax doesn't render as
  structured blocks, so `comment update --markdown` should describe its input as inline Markdown,
  as the `comment add --markdown` help does.

## Requested change

Add `ntn comment update <comment-id> [TEXT] [--stdin] [--markdown] [--json]` and
`ntn comment delete <comment-id> [--yes] [--json]`.

`notion-client` 0.10.0.0, within the existing `>=0.10 && <0.11` bound, already exposes
`updateComment` and `deleteComment`, so this shouldn't need a client change. A caller gets the
comment ID from `comment add` or `comment list --json`.
