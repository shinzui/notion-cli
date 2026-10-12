# 0007. Share inline Markdown for page and block text

Date: 2026-10-12

Status: Accepted

## Context

Page creation translates Markdown to typed Notion blocks locally. Block add/update
previously accepted only literal text, while comments already used Notion's inline
Markdown endpoint. Wrapped source paragraphs acquired unwanted newlines, and Notion
mention tags remained literal. cmark represents a custom tag on its own line as an
HTML block rather than an inline node.

## Decision

Page creation and opt-in block Markdown share the inline translator in
`notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs`. `markdownToRichText` accepts
one paragraph, including soft and hard breaks, and refuses block structures.
Only text-bearing paragraph, heading, list-item, todo, toggle, quote and callout
blocks accept `--markdown`; code, equations and media reject it before writes or
uploads. Captions stay plain. Default block and comment text stays literal.

SOFTBREAK becomes one space; LINEBREAK remains a newline. Code stays literal.
Exactly self-closing `mention-user` and `mention-page` tags with one quoted `url`
attribute become typed mention runs after strict UUID validation. User values must
use `user://`; page values accept UUIDs or recognized Notion URLs. Invalid and
unrelated HTML retain literal fallback. A valid mention at the start of an HTML
block is reparsed in paragraph context. Mentions never merge with adjacent runs
and inherit annotations without inventing a link or performing a user lookup.

Comments retain Notion's server-side Markdown path. Their behavior requires
independent live verification rather than inference from the local translator.
Block update replaces the whole text; page edit remains the preferred exact-match
operation on shared pages, as described in ADR 0002.

## Consequences

The local inline contract has one implementation for page and block content.
Wrapped drafts can use normal source line lengths. Mention IDs are validated
without network access. Comment syntax remains subject to Notion's parser.
Unsupported block Markdown fails clearly instead of silently discarding content.

## References

- `docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md`
- `docs/adr/0002-page-content-edits-use-exact-match-markdown-updates.md`
- `mori://shinzui/notion-client/packages/notion-client`
- `mori://shinzui/cmark-gfm-hs/packages/cmark-gfm`
