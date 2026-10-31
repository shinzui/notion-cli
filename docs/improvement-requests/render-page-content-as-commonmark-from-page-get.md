---
type: Improvement Request
title: Render page content as CommonMark from page get
description: >-
  Add an opt-in `ntn page get` output that renders a page's block tree as standard CommonMark,
  with a blank line between blocks and every mention, attachment and layout block turned into
  text or a link, so tools that store Notion pages as markdown files stop reimplementing a
  converter for Notion-flavored markdown.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-31T13:15:46Z"
requestId: IR-17
status: proposed
origin: mori://tan/tan-product-management
acceptanceCriteria:
  - id: AC-1
    statement: >-
      `ntn page get <page>` gains an opt-in CommonMark output (for example
      `--format commonmark`). `--markdown` keeps printing Notion's markdown unchanged, because
      `page edit` matches search strings against it and Notion accepts it back on writes.
    verification: >-
      Existing `--markdown` tests pass unchanged; a new test asserts the two outputs differ for
      a page that holds a mention.
  - id: AC-2
    statement: >-
      The CommonMark output is rendered from the block tree (`listBlockChildren`, recursively),
      not by rewriting the markdown endpoint's text. Sibling blocks are separated by a blank
      line, except consecutive items of one list, which stay a tight list. Children are
      indented under their parent so nesting survives. A line break inside one block's rich
      text becomes a CommonMark hard break (trailing backslash).
    verification: >-
      Fixture test: parse the output with a CommonMark parser and assert that each top-level
      fixture block becomes exactly one top-level node, so no two paragraphs merge and no
      paragraph swallows the next line.
  - id: AC-3
    statement: >-
      A divider renders as `---` preceded by a blank line, so it never turns the line above it
      into a setext heading. A paragraph whose text is only `=` or `-` characters is escaped so
      it stays literal text.
    verification: >-
      Fixture test with a paragraph followed by a divider, and a paragraph holding `=====`:
      the parser reports no heading nodes.
  - id: AC-4
    statement: >-
      Inline mentions keep their content. A user mention renders as a link whose target is
      `user://<id>` and whose text is the mention's plain text, so a caller can rewrite or
      redact it by ID. A page mention renders as a link to the page URL with the page title as
      text. A date mention renders as its date, time and time zone. Link mentions and link
      previews render as links.
    verification: >-
      Fixture test covering each mention type, asserting the link target or date text.
  - id: AC-5
    statement: >-
      Every block type has a defined rendering. Headings, quotes, to-dos, code (fenced, with
      the language) and equations map to their CommonMark forms; callouts and quotes become
      blockquotes that keep nested lists; toggles render their summary line followed by their
      children; tables become GFM tables; columns are flattened in reading order; synced
      blocks render their content; child pages and child databases become links with their
      titles; bookmarks and embeds become links. Images, files, audio, video and PDFs render
      as a placeholder with the file name and caption, never the signed download URL, which
      expires after an hour.
    verification: >-
      One fixture per block type, checked against expected output. A grep of all fixture
      output for `X-Amz-` finds nothing.
  - id: AC-6
    statement: >-
      A block type ntn does not know renders as a visible placeholder naming the type and block
      ID, and writes a `warning:` line to stderr. Nothing is dropped silently. With `--strict`,
      ntn exits 3 when any placeholder was written.
    verification: >-
      Fixture with an unsupported block type: assert the placeholder, the stderr line, and the
      exit status with and without `--strict`.
  - id: AC-7
    statement: >-
      With `--json`, the CommonMark output is returned with the page ID and the list of
      placeholder block IDs, matching the shape of the existing `--markdown --json` report.
    verification: Run against a scratch page and parse the output with `jq`.
---

# Render page content as CommonMark from page get

## Context

`ntn page get --markdown` prints the `markdown` field of Notion's page markdown endpoint
(`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`, `PageGet`). That field is
Notion-flavored markdown, not CommonMark. Notion separates blocks with a single newline and
carries mentions, attachments and layout as tags: `<mention-user url="user://…"/>`,
`<mention-page>`, `<mention-date>`, `<callout>`, `<columns>`, `<table>`, `<synced_block>`,
`<embed>`, `<file src="…">`, `<unknown alt="bookmark">` and `<empty-block/>`.

The interview sync in `mori://tan/tan-product-management` (project-relative path
`scripts/interviews/sync_interviews.py`; the artifact-level URI is pending) stores about 270
Notion call notes as markdown files. On 2026-10-31 it had three defects, all caused by this
format:

- A divider directly under a paragraph (`text\n---`) is a setext heading in CommonMark. HEAD had
  76 false level-2 headings across 17 notes.
- Stripping unknown tags deleted staff mentions, page mentions, dates, bookmarks and embeds.
  For example, "See <mention-page …/> for my first call" became "See  for my first call".
- Paragraphs that are separate blocks in Notion merge into one paragraph, because a single
  newline is a soft break in CommonMark.

The sync now patches the first two with regular expressions. The third can't be fixed reliably
from the text. Once Notion's in-block `<br>` and its between-block newline are both a newline,
nothing tells them apart. ntn already reads the block tree for `page get` without
`--markdown`, where block boundaries are exact.

## Requested change

Add a CommonMark rendering of the block tree as a new, opt-in output of `page get`. Leave
`--markdown` as it is.

Keep the output policy-neutral. ntn should not redact anything or resolve user IDs to names
beyond the mention's own plain text. Consumers apply their own policy: the interview sync
replaces staff IDs with names from its own map and withholds everyone else.

The sync's current conversion table, built from the tags found in 270 real pages, is a ready
fixture source. Once this ships, the sync can switch to it, drop its tag conversion and divider
code, and re-render every note.

## Related

- IR-9 (`mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-9`) changed how the
  client-side parser reads soft breaks when writing. This request is the read-side counterpart.
  The forms it emits, such as hard breaks as a trailing backslash, should be ones
  `page create --markdown` reads back into the same blocks.
- IR-2 (`mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-2`) reports incomplete
  markdown. The block-tree renderer needs the same honesty about blocks it could not fetch.
