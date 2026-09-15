# 0002. Page content edits use exact-match markdown updates

Date: 2026-09-15

Status: Accepted

## Context

Agents use `ntn` to edit Notion pages that people also edit by hand. `ntn block update` replaces
a block's whole text with one unformatted run, which erases formatting and mentions and silently
overwrites text changed since the caller read it. Notion's page markdown update endpoint
(`PATCH /v1/pages/{page_id}/markdown`) instead edits by naming the exact text to change, and it
refuses when that text is gone. Improvement request IR-1
(`mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-1`) asked for it to be exposed.

Live probes on 2026-09-15 (Notion-Version `2026-03-11`) found behaviour that the API reference
does not state:

- A request with a single unmatched `old_str`, or one matching several times without
  `replace_all_matches`, is refused with `validation_error`, and the page is unchanged.
- In a request with several `content_updates`, an unmatched `old_str` is silently skipped (HTTP
  200) whenever another update in the request applies. Duplicate matches are still refused for
  the whole request.
- `allow_deleting_content` guards only child pages and databases. Ordinary blocks can be removed
  without it. The refusal is also a `validation_error`.
- Edited blocks keep their IDs and comment threads, and so do untouched blocks. Mention tags such
  as `<mention-user url="user://UUID"/>` become real mentions.
- An unmatched `after` or `content_range` selector is a `validation_error` whose message embeds
  the whole current page markdown.

## Decision

Page content is edited with `ntn page edit`, which uses only the endpoint's exact-match
operations: `update_content`, `replace_content_range`, and `insert_content` with `after` or a
`start`/`end` position. Whole-page `replace_content` is deliberately not exposed, because it is
the one operation that can overwrite a person's edits.

When one edit carries two or more replacements, `ntn` first reads the page markdown and checks
that every `old_str` occurs exactly once (at least once with `replace_all_matches`). If any does
not, it sends nothing. This makes a batch as strict as a single replacement. Single replacements
rely on Notion's own check.

`ntn page edit` has a fixed exit-status contract that callers may rely on:

- 0: the edit was applied.
- 1: any other failure (authentication, not found, network, unexpected errors).
- 2: invalid flag combination or unreadable input, detected before any request is sent.
- 3: the page content did not match, or Notion refused the edit with `validation_error`. The page
  is unchanged. stderr names each failing search string when it can. The caller should re-read
  the page and redraft rather than retry.

`allow_deleting_content` is sent only when the user passes `--allow-deleting-content`.

## Consequences

- People's formatting, mentions, block IDs and comments outside the edited text survive agent
  edits, and a stale edit fails instead of overwriting.
- A multi-replacement edit costs one extra page read.
- There is a small leftover gap. If a person changes one of the passages between the pre-flight
  read and the write, Notion may skip that replacement and still apply the others. The person's
  text is never overwritten. Only the agent's replacement is lost, and it can be seen by
  re-reading the page.
- If Notion changes its batch semantics, the pre-flight check becomes redundant but stays
  harmless. If Notion's matcher starts normalizing text differently from exact substring
  matching, the pre-flight check could refuse a valid batch.
- Exit statuses 2 and 3 are specific to `ntn page edit`. Other commands still exit with 1 on
  every failure.

## References

- `docs/plans/50-add-a-page-edit-command-for-targeted-markdown-updates.md`
- `mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-1`
- `mori://shinzui/notion-client/packages/notion-client` (`Notion.V1.Pages.UpdatePageMarkdown`)
