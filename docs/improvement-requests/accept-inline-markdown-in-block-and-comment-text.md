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
status: proposed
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
timestamp: "2026-10-12T21:05:28Z"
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

Linked to [Complete Markdown mentions inline block text and soft-break handling](../plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) on 2026-10-12. Intention: `intention_01m4ryjtzre74bgqnf7m98thdj`. This report remains open until its acceptance is verified.

The comment portion already ships as `comment add --markdown` using Notion's server-side parser. The remaining implementation is block add/update Markdown input; the plan also verifies comment formatting rather than replacing the existing path.
