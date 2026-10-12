---
type: Improvement Request
title: Join soft line breaks with a space
description: >-
  Make the client-side markdown parser treat a soft line break (a plain newline inside a
  paragraph) as a space, as CommonMark does, so wrapped source files don't publish with line
  breaks in the middle of paragraphs.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:40:00Z"
requestId: IR-9
status: completed
completedAt: "2026-10-12T23:30:05Z"
resolution: >-
  Delivered in docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md.
  AC-1 passed parser and live page-create checks: wrapped paragraph lines join with single spaces. AC-2 passed both trailing-backslash and two-space hard breaks in parser and live fixtures. AC-3 is inapplicable because no preserve-line-breaks option was added.
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      A paragraph wrapped over several source lines becomes one paragraph block whose text joins
      the lines with single spaces.
    verification: Parser fixture test, plus a live `page create --markdown` of a wrapped paragraph.
  - id: AC-2
    statement: >-
      A hard line break (trailing backslash or two trailing spaces) still becomes a newline in the
      rich text.
    verification: Parser fixture tests for both hard-break forms.
  - id: AC-3
    statement: >-
      If the current behavior is kept as an option, a flag such as `--preserve-line-breaks`
      restores it.
    verification: Fixture test with the flag.
targetPlan: docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md
timestamp: "2026-10-12T23:30:05Z"
---

# Join soft line breaks with a space

## Context

`notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs` maps both `SOFTBREAK` and `LINEBREAK` to
`"\n"` (lines 572–573). Plan 40 records this as a decision. CommonMark renders a soft break as a
space, so a file wrapped at 100 columns, the usual style for drafts in `mori://shinzui/tan-os`,
publishes with a line break at every wrap.

Every publishing skill in tan-os carries the rule "keep each paragraph on one line in the
draft". That makes the local drafts hard to review in a diff. The same module's
`plainTextNode` already maps `SOFTBREAK` to a space.

## Requested change

Map `SOFTBREAK` to a space in `inlineNode` and keep `LINEBREAK` as a newline. This changes
documented behavior, so record the reversal next to plan 40's decision.

## Implementation planning

Linked to [Complete Markdown mentions inline block text and soft-break handling](../plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) on 2026-10-12. Intention: `intention_01m4ryjx55erh9kh9ynhs6p07f`. Implementation and acceptance are complete; evidence follows.

## Acceptance evidence

On 2026-10-12, the newly built executable used workspace `shinzui` and
disposable page `3f799d8a-8dd8-81ef-98f0-dc4efd436c47`, under `test-page`.
AC-1 passed parser and live page-create checks: wrapped paragraph lines join with single spaces. AC-2 passed both trailing-backslash and two-space hard breaks in parser and live fixtures. AC-3 is inapplicable because no preserve-line-breaks option was added.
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
