---
type: Improvement Request
title: Support mentions in markdown sent to page create
description: >-
  Turn Notion's `<mention-user url="user://…"/>` and `<mention-page url="…"/>` tags into real
  mention rich text in the client-side markdown parser, as `ntn page edit` already does through
  Notion's server.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-7
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      A `<mention-user url="user://<uuid>"/>` tag in a `ntn page create --markdown` file becomes a
      user mention, and `<mention-page url="<page url or id>"/>` becomes a page mention.
    verification: >-
      Create a scratch page from a fixture with both tags, then check the block's rich text with
      `ntn block children <id> --json` for runs of type `mention`.
  - id: AC-2
    statement: Text that is not a well-formed mention tag is written as it is today.
    verification: Fixture tests in the markdown parser test suite.
targetPlan: docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md
timestamp: "2026-10-12T21:05:28Z"
---

# Support mentions in markdown sent to page create

## Context

`docs/plans/40-page-create-markdown-limitations.md` lists mentions as out of scope (row 43) and
points to "the Notion UI or `ntn block add`". `ntn block add` takes plain text and has no
mention option, so the Notion UI is the only path.

On 2026-10-12, `ntn page edit <id> --insert-end --content 'Mention test <mention-user
url="user://<uuid>"/>'` produced a paragraph whose rich text was `[text, mention]`. Notion's
server-side markdown parser accepts the tag. The skills in `mori://shinzui/tan-os` that post
status updates now create the page first and add mentions with `page edit`, a second write per
page.

## Requested change

In `notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs`, recognize the `<mention-user>` and
`<mention-page>` tags (the `HTML_INLINE` nodes cmark produces) and emit mention rich text.
Using Notion's own tag syntax keeps the same file valid for `page create` and `page edit`.

## Implementation planning

Linked to [Complete Markdown mentions inline block text and soft-break handling](../plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) on 2026-10-12. Intention: `intention_01m4ryjs06ez9r9rk050edhvh9`. This report remains open until its acceptance is verified.
