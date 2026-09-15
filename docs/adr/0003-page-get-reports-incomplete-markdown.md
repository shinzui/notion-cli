# 0003. Page get reports incomplete markdown

Date: 2026-09-15

Status: Accepted

## Context

`ntn page get --markdown` prints the `markdown` field of Notion's
`GET /v1/pages/{page_id}/markdown` response. That response can be incomplete: `truncated` is
true when the page exceeds Notion's record limit (roughly 20,000 blocks), and
`unknown_block_ids` lists blocks Notion did not render. Each one appears in the markdown as an
`<unknown url="...#BLOCKID"/>` tag. `ntn` used to drop both fields. Agents that treat this output
as their copy of a page could not tell that content was missing. Improvement request IR-2
(`mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-2`) asked for this to be reported.

A live probe on 2026-09-15 with a page of 21,000 paragraphs found behaviour that the API reference
does not state:

- The response had `truncated: true` and exactly 1001 `unknown_block_ids`. The markdown held
  19,999 paragraphs plus 1001 `<unknown>` tags.
- Which blocks were left out changed from one request to the next. Two back-to-back reads of the
  same unchanged page gave different markdown (first difference at line 6001), always with 1001
  unknown blocks.
- `unknown_block_ids` does not say whether a block was cut by the limit or cannot be accessed by
  the integration.

## Decision

`ntn page get --markdown` always writes the markdown, unchanged, to stdout. When the response is
incomplete it also writes `warning:` lines to stderr: one for truncation, and one line per unknown
block ID. Stdout is flushed before the warnings.

`--strict` (valid only with `--markdown`) makes an incomplete response exit with status 3, after all
output is written. Status 1 remains every other failure. `--strict` without `--markdown` is a usage
error with status 1, sent before any request.

`--markdown --json` prints `{id, markdown, truncated, unknown_block_ids}` with those exact keys,
built in `ntn` rather than taken from the library's generic encoding. `--json` alone still prints
the page object and its blocks.

The rules live in the pure module `NotionCli.Commands.Page.MarkdownReport`, which the handler only
performs, so they are unit-tested without the network.

`ntn` does not fetch unknown blocks' subtrees automatically.

## Consequences

- Existing pipelines reading stdout see no change. Callers that must not act on a partial page use
  `--strict` or check `truncated` and `unknown_block_ids` in the JSON form.
- Because a truncated read is not stable, two reads of the same large page can differ even when
  nobody edited it. A caller that detects changes by comparing reads must not compare incomplete
  ones.
- A heavily truncated page produces one stderr line per unknown block (1001 lines in the probe).
- Exit status 3 now means "content problem, request succeeded" for both `ntn page edit`
  (see [0002](0002-page-content-edits-use-exact-match-markdown-updates.md)) and
  `ntn page get --markdown --strict`.

## References

- `docs/plans/51-report-incomplete-page-markdown-from-page-get.md`
- `mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-2`
- `mori://shinzui/notion-client/packages/notion-client` (`Notion.V1.Pages.PageMarkdown`)
