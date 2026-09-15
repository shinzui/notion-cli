---
type: Improvement Request
title: Report incomplete page markdown from page get
description: >-
  Make `ntn page get --markdown` say when Notion's markdown is truncated or leaves out blocks,
  so an agent never treats a partial page as the complete version it compares against.
generated:
  by: anthropic-claude-code/claude-opus-5
  at: "2026-09-15T12:56:04Z"
requestId: IR-2
status: completed
completedAt: "2026-09-15T22:10:00Z"
resolution: >-
  Delivered in notion-cli (docs/plans/51-report-incomplete-page-markdown-from-page-get.md).
  `ntn page get --markdown` keeps stdout unchanged and writes `warning:` lines to stderr naming a
  truncation and every unknown block ID; `--strict` exits with status 3 on incomplete markdown;
  `--markdown --json` prints id, markdown, truncated and unknown_block_ids. AC-1 to AC-3 were
  verified by unit tests of a pure report module and live runs, including a 21,000-block probe page
  that Notion returned with `truncated: true` and 1001 unknown blocks. Which blocks are left out
  changes between requests, so two reads of a truncated page can differ. See
  docs/adr/0003-page-get-reports-incomplete-markdown.md.
targetPlan: docs/plans/51-report-incomplete-page-markdown-from-page-get.md
origin: mori://shinzui/tan-os
dependencies:
  - ref: mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-1
    kind: soft
    reason: >-
      Targeted edits are drafted from `page get --markdown`; a silently partial read makes
      those drafts unreliable, but page edit can ship without this.
acceptanceCriteria:
  - id: AC-1
    statement: >-
      When Notion returns `truncated: true` or a non-empty `unknown_block_ids`,
      `ntn page get --markdown` writes a warning to stderr naming the condition and each unknown
      block ID, and stdout still contains only the markdown.
    verification: >-
      Unit test of the handler with a stubbed `PageMarkdown` response, plus a live run against
      a page large enough to truncate, checking stdout and stderr separately.
  - id: AC-2
    statement: >-
      An opt-in flag (for example `--strict`) makes `ntn page get --markdown` exit non-zero when
      the markdown is truncated or has unknown blocks.
    verification: Unit test covering exit status for complete, truncated and unknown-block responses.
  - id: AC-3
    statement: >-
      A machine-readable form returns `markdown`, `truncated` and `unknown_block_ids` together as
      JSON.
    verification: Run the command against a scratch page and parse its output with `jq`.
---

# Report incomplete page markdown from page get

## Context

`ntn page get --markdown` calls `retrievePageMarkdown` and prints only the `markdown` field
(`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`, `PageGet`, `Markdown` case). The
response type in `mori://shinzui/notion-client` (`src/Notion/V1/Pages.hs`, `PageMarkdown`)
already decodes `truncated` and `unknownBlockIds`, and ntn discards both.

The `weekly-status-update` skill in `mori://shinzui/tan-os` (project-relative path
`agents/skills/weekly-status-update/SKILL.md`; the artifact-level URI is pending) reads a page
with this command before every edit. It uses that read as the version it compares against when
checking whether a person changed the page in Notion. If the read were partial, the skill
could treat missing content as absent and draft an edit that conflicts with it, with no
signal that anything was left out.

Notion's reference types (`@notionhq/client` `src/api-endpoints/pages.ts`,
`GetPageMarkdownPathParameters`) note that block IDs from truncated responses can be passed
back to the same endpoint to fetch their subtrees. Fetching those subtrees automatically is
out of scope for this request; reporting that they exist is the requirement.

## Requested change

Keep today's stdout unchanged so existing pipelines keep working. Add a stderr warning when
the response is incomplete, an opt-in strict exit status, and a JSON form that carries all
three fields.
