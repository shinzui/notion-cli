---
type: Improvement Request
title: Accept inline markdown in block and comment text
description: >-
  Let `ntn block add`, `ntn block update` and `ntn comment add` parse inline markdown (links,
  inline code, bold, italic and mention tags) instead of writing the text as one plain run.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-8
status: completed
completedAt: "2026-10-12T23:30:05Z"
resolution: >-
  Delivered in docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md.
  AC-1 passed live for block add, block update, comment add and discussion replies: bold, italic, code, links and both mention tags became rich text. AC-2 passed exact plain payload tests and live literal block/comment checks. The existing server-side comment encoder was preserved.
origin: mori://shinzui/tan-os
dependencies:
  - ref: mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-7
    kind: soft
    reason: >-
      Mention tags in block and comment text would reuse IR-7's parser support; the rest of
      inline markdown can ship without it.
acceptanceCriteria:
  - id: AC-1
    statement: >-
      With a `--markdown` flag, `block add`, `block update` and `comment add` turn
      `[text](url)`, backticks, `**bold**` and `*italic*` into the matching rich text.
    verification: >-
      Add a block and a comment containing each construct to a scratch page and inspect the rich
      text with `--json`.
  - id: AC-2
    statement: Without `--markdown`, the text is written as one plain run, as today.
    verification: Existing block and comment tests pass unchanged.
targetPlan: docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md
timestamp: "2026-10-12T23:30:05Z"
---

# Accept inline markdown in block and comment text

## Context

`block add`, `block update` and `comment add` write their TEXT argument as a single plain run.
Backticks appear literally, links are lost, and updating a block that held a link or mention
removes it. The skills in `mori://shinzui/tan-os` tell agents to avoid these commands for text
and use `page edit` instead. That doesn't help with comments, which only `comment add` can
write.

## Requested change

Add an opt-in `--markdown` flag that runs the inline part of the existing client-side parser
(`inlineNode` in `notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs`) over the text.

## Implementation planning

Linked to [Complete Markdown mentions inline block text and soft-break handling](../plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) on 2026-10-12. Intention: `intention_01m4ryjtzre74bgqnf7m98thdj`. Implementation and acceptance are complete; evidence follows.

The comment portion already ships as `comment add --markdown` using Notion's server-side parser. Block add/update Markdown input is now delivered; the plan verified comment formatting independently and retained the existing path.

## Acceptance evidence

On 2026-10-12, the newly built executable used workspace `shinzui` and
disposable page `3f799d8a-8dd8-81ef-98f0-dc4efd436c47`, under `test-page`.
AC-1 passed live for block add, block update, comment add and discussion replies: bold, italic, code, links and both mention tags became rich text. AC-2 passed exact plain payload tests and live literal block/comment checks. The existing server-side comment encoder was preserved.
All live commands and assertions exited zero; the disposable page was then
trashed with `block delete` (exit 0), including its probe blocks and comments.
The Haskell suite passed all 297 tests.

The user mention was `e62befc8-9da3-492f-8d4b-7c2ee2684cfb`; the page mention
was `33d99d8a-8dd8-80c7-bc39-ef38d1739054`. Comment rich text was verified
through the API's GET /v1/comments because existing CLI comment JSON exposes
flattened text. The formatted comment was
`3f799d8a-8dd8-81d6-b00d-001d598e9ecc`, plain comment
`3f799d8a-8dd8-81e3-988f-001dbc08a153`, and formatted reply
`3f799d8a-8dd8-81f3-a486-001d3b08c150`.
