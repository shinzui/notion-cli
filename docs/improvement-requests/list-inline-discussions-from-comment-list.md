---
type: Improvement Request
title: List inline discussions from comment list
description: >-
  Make `ntn comment list <page>` also return the comments in discussions attached to the
  page's blocks, so a caller that reads a page's threads before replying sees the inline ones
  without knowing which block holds them.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-23T02:45:00Z"
requestId: IR-12
status: completed
completedAt: "2026-11-02T19:21:40Z"
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn comment list <page>` prints the page-level comments and the comments of every
      discussion attached to a block in the page, including blocks nested inside other blocks.
    verification: >-
      Live check on a disposable page. Add one page-level comment, one comment on a top-level
      paragraph and one on a paragraph nested in a toggle, then assert that `comment list <page>`
      prints all three.
  - id: AC-2
    statement: >-
      The text output groups comments by discussion and names the block each inline discussion
      is attached to, so a reader can tell a page-level comment from an inline one.
    verification: The same live check, reading the text output.
  - id: AC-3
    statement: >-
      `ntn comment list <page> --json` returns the same comments, each with its `parent` and
      `discussion_id`, so a caller can reply with `comment add --discussion`.
    verification: The same live check, reading the JSON output.
  - id: AC-4
    statement: >-
      `ntn comment list <page> --block <block>` keeps its current behavior and lists only that
      block's comments.
    verification: HTTP fixture test that `--block` makes one comments request for the block ID.
timestamp: "2026-11-02T19:21:40Z"
---

# List inline discussions from comment list

## Context

`handleCommentCommand` in `notion-cli-exe/src/NotionCli/Commands/Comment/Handler.hs`
(lines 23–32) calls `listComments` once, with the page ID as the target when `--block` is
absent. Notion's comments endpoint returns only the comments whose parent is the ID it is
given, so a page's inline discussions, which hang off its blocks, don't appear.

The work-planner skill in `mori://shinzui/tan-os` (`agents/skills/work-planner/SKILL.md`) hit
this on 2026-10-22. The skill requires reading a page's threads before commenting on it, so
it ran:

```bash
ntn -w tan comment list 3fe01cd01a49813fb48bcb23a83fbf59
```

The output was "No comments found". The page held an inline discussion on one paragraph with
three comments, the latest posted that afternoon, and the reply the user wanted to send
belonged in that thread. The skill found the thread only because `page get --markdown` marks
the commented text with a span:

```html
<span discussion-urls="discussion://3fe01cd0-…/950120bb-…/40101cd0-…">Resolve it in the next few weeks, before the mid-cycle meeting.</span>
```

It took the block ID from the second segment and ran
`ntn -w tan comment list <page> --block 950120bb-e95c-4949-897f-b0d105ae81e5`, which printed the
thread. A caller that trusts the first result would start a new page-level comment and miss
the open question it was meant to answer.

## Requested change

When `--block` is absent, have `comment list` walk the page's blocks, fetch comments for each
block as well as for the page, and print them grouped by discussion with the block each one is
attached to. Keep `--block` for listing a single block. If walking every block is too slow on
large pages, an opt-in flag such as `--inline` would also meet the need, as long as the help
for `comment list` says that the default leaves inline discussions out.


## Implementation

Completed on 2026-11-02 through [ExecPlan 59](../plans/59-list-inline-discussions-from-comment-list.md).
The default listing fetches page comments and recursively fetches comments on content
blocks, paginating both endpoints. Text groups by parent and discussion, with page/block
IDs in headings. JSON preserves the flat `comments` array and reply metadata. `--block`
retains its single-target lookup. Child pages/databases remain separate resources.
Traversal failures exit before printing comment output.

All 457 tests, 8 inline-comment HTTP scenarios, and 33 PAT HTTP scenarios pass. The new
fixture proves pagination, grouping, JSON metadata, empty results, failure handling and
AC-4's single-request block lookup. All four criteria also passed live in workspace `tan`
on disposable page `40c01cd0-1a49-8186-94b3-eafebc52e32e`, with one page comment, one
paragraph comment, and one paragraph comment nested in a toggle. Text headings and JSON
IDs matched all three; `--block` isolated the nested comment. The fixture was trashed
after validation. See the ExecPlan for evidence and [ADR 0012](../adr/0012-page-comment-list-includes-inline-discussions.md)
for the durable behavior contract.
