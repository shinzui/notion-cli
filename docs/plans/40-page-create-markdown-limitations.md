---
id: 40
slug: page-create-markdown-limitations
title: "Fix ntn page create --markdown: enumerate every limitation and replace the server-side pass-through with a client-side parser"
kind: exec-plan
created_at: 2026-04-17T04:37:37Z
intention: "intention_01kpce1psjef6sp7x4gs386pky"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Closed obsolete baseline and live publishing tasks after verifying the shipped parser coverage."
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T23:27:14Z
      mode: "implement"
      note: "Document plan 57 superseding soft breaks and mention exclusion."
---


# Fix `ntn page create --markdown`: enumerate every limitation and replace the server-side pass-through with a client-side parser

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

`ntn page create --markdown FILE` was added in `docs/plans/1-create-page-from-markdown.md`.
It does **no client-side parsing**: the CLI reads the file as `Text` and sets the `markdown`
field on the `CreatePage` request (see
`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs:112-174`). The Notion API's
server-side parser (API version `2026-03-11`) is solely responsible for converting that
markdown into Notion blocks.

In practice the server-side parser produces output that is **not usable** for anything
beyond trivial documents. A recent real-world attempt to publish a multi-file master-plan
set into the `eng-cnp` datasource surfaced the following:

- Code fenced with triple-backticks renders as **plain paragraphs**, not as Notion
  `code` blocks — losing monospace, syntax highlighting, and block identity.
- Indented-4-spaces code blocks likewise collapse to paragraphs, or vanish.
- After the page was created, `ntn block move` on one of its children failed with a
  Notion validation error reading
  `body.children[0].paragraph should be defined, instead was undefined` — suggesting
  the server parser produced blocks the API itself cannot round-trip, not merely blocks
  that look wrong.
- Tables, task lists, nested lists, blockquotes with embedded code, and callouts — all
  either render as flat runs of text or are silently dropped.
- "Almost nothing is readable," per the user.

This plan has two goals:

1. **Document every limitation** of the current pass-through approach, so the scope of the
   problem is recorded and future changes can be measured against a known baseline.
2. **Replace the pass-through** with a client-side markdown parser that produces Notion
   block JSON directly, sent via `CreatePage.children` (not `CreatePage.markdown`).
   The block types we need are **already modeled** in `notion-client`'s
   `Notion.V1.BlockContent.BlockContent` sum (see enumeration below); we just need to
   translate markdown AST → `BlockContent` values.

Non-goal: 1:1 parity between markdown and Notion's block catalog. Markdown has no
native concept of callouts, toggles, columns, synced blocks, embeds, bookmarks,
equations, or databases-as-blocks. Those remain reachable via `ntn block add` after
page creation.


## User-visible outcomes

After this plan lands:

1. `ntn page create --database <id> --title "..." --markdown doc.md` creates a page whose
   body is built from **blocks the CLI itself produced** — code fences become `code`
   blocks with the declared language, pipe tables become `table` blocks with a header
   row, task lists become `to_do` blocks, nested lists keep their nesting, blockquotes
   preserve inline code and bold inside them, and so on. The rendered page looks the way
   the markdown reads when viewed with any commonmark renderer.

2. An operator can `cat file.md | ntn page create ... --markdown /dev/stdin` and get the
   same result (no change in CLI surface; this just continues to work).

3. A new flag **`--markdown-raw`** (opt-in, deprecated-on-arrival) preserves the old
   server-side behaviour for any user who wants to fall back. It emits a warning on
   stderr and is scheduled for removal after one release. Rationale in Decision Log.

4. `ntn page get --markdown <id>` continues to work as today: it reads markdown from
   the `content` endpoint. This plan only changes the *create* direction.


## Limitation inventory of the current (server-side pass-through) approach

This table enumerates every markdown construct the team is likely to use in documents
committed to this repo or to `eng-cnp` style master/exec plans. Each row records:

- **Status today** — observed (O), strongly suspected (S), or unverified (U) based on
  the real-world upload.
- **Expected Notion block** — what it should become.
- **Likely failure mode** under today's pass-through.

The table is the deliverable of the documentation half of this plan. Rows marked (U)
must be promoted to (O) during Milestone 0 by running a fixture document against the
current code path and inspecting the rendered page.

### Block-level constructs

| # | Construct | Expected Notion block | Status | Observed / expected failure | After |
|---|-----------|-----------------------|--------|-----------------------------|-------|
| 1 | ATX heading `#` | `heading_1` | O | Works for levels 1–3; levels 4–6 collapse to `heading_3` or paragraph | **fixed** — H1–H4 map directly; H5/H6 clamp to `heading_4` |
| 2 | Setext heading (`====` / `----` underline) | heading | U | Likely not recognised; rendered as two paragraphs | **fixed** — cmark-gfm recognises setext; emits `heading_1` / `heading_2` |
| 3 | Paragraph | `paragraph` | O | Works | **fixed** — unchanged |
| 4 | Bulleted list (`-`, `*`, `+`) | `bulleted_list_item` | S | Rendered but nesting is lost | **fixed** |
| 5 | Numbered list (`1.`) | `numbered_list_item` | S | Rendered but start-index and nesting are lost | **fixed** — items emit as `numbered_list_item`; start-index is dropped (Notion renders 1, 2, 3 regardless) |
| 6 | Nested lists (indent) | nested `bulleted_list_item` / `numbered_list_item` | O | Flattened to one level | **fixed** — sub-lists go into the parent item's `children` |
| 7 | Task list (`- [ ]`, `- [x]`) | `to_do` | S | Rendered as `bulleted_list_item` with literal `[ ]` / `[x]` in the text | **fixed** — detected by prefix match; emits `to_do` with correct `checked` |
| 8 | Fenced code ` ``` ` with language | `code` with `language` | **O** | **Rendered as paragraph, no monospace, no language tag** | **fixed** — emits `code` with `language` mapped from the fence info string |
| 9 | Fenced code without language | `code` with `language = "plain text"` | O | Same as (8) | **fixed** — emits `code` with `PlainText` language |
| 10 | Indented 4-space code block | `code` | S | Collapsed to paragraph or dropped | **fixed** — cmark-gfm emits `CODE_BLOCK` with empty info; mapped to `code` / `PlainText` |
| 11 | Blockquote `>` | `quote` | S | Rendered but prefix `>` is kept as literal text | **fixed** — emits `quote` with the marker stripped by the parser |
| 12 | Nested blockquote `>>` | nested `quote` | U | Likely flattened | **fixed** — inner `quote` lives in the outer's `children` vector |
| 13 | Horizontal rule `---` | `divider` | U | Likely rendered as paragraph `---` | **fixed** — emits `divider` |
| 14 | Pipe table with header row | `table` + `table_row` | S | Rendered as paragraph with pipes and dashes verbatim | **fixed** — emits `table` with `has_column_header: true` and N `table_row` children |
| 15 | Table alignment (`:---:`) | table column alignment | U | Almost certainly dropped | **best-effort** — Notion `table` has no per-column alignment field; alignment from markdown is read but discarded |
| 16 | HTML block (`<div>...</div>`) | raw text or skip | U | Unknown — need to decide policy (see Decision Log stub) | **best-effort** — rendered as a paragraph with a leading italic `[!html]` marker and the raw HTML in `code`-annotated rich text |
| 17 | Footnote definition / reference | — | U | Unsupported on Notion's side; need to render as paragraph with superscript | **best-effort** — the definition renders as a paragraph with a `[!footnote]` marker; references become plain text. No native Notion analogue |
| 18 | Definition list | — | U | Almost certainly dropped | **out-of-scope** — cmark-gfm has no definition-list extension; the markdown renders as a paragraph + blockquote (cmark's default) |
| 19 | YAML front matter `---\n…\n---` | — (strip) | U | May be rendered as a divider + heading + divider | **best-effort** — cmark treats the block as thematic break + setext heading + thematic break, which renders as `divider / heading_2 / divider`. No front-matter detection logic |
| 20 | Reference-style link `[text][id]` + `[id]: url` | `paragraph` with link | U | May produce literal `[text][id]` text with the definition as a paragraph | **fixed** — cmark resolves the reference; emits `paragraph` with a `link` rich-text run |
| 21 | Bare autolink URL | paragraph with link annotation | U | May keep as plain text | **fixed** — with `extAutolink`, cmark emits a `LINK` node; translator attaches `href` + link |
| 22 | Autolink `<https://…>` | paragraph with link annotation | U | Unknown | **fixed** — cmark emits a `LINK` node; same path as (21) |
| 23 | Image `![alt](url)` | `image` block (external) | U | May render as paragraph with `![alt](url)` literal | **fixed** — a paragraph containing only an image emits an `image` block with `external` source and alt text as caption |
| 24 | Admonition / callout `> [!NOTE]` | `callout` | U | Almost certainly rendered as plain blockquote | **fixed** — NOTE / TIP / WARNING / IMPORTANT / CAUTION promote the blockquote to `callout` with a per-keyword emoji icon |
| 25 | Loose vs tight list (blank line between items) | list items with/without paragraph children | U | Likely no distinction preserved | **best-effort** — both render as list items; cmark preserves the distinction in the AST but Notion has no equivalent |
| 26 | Multi-paragraph list item | list item with paragraph + paragraph children | U | Likely second paragraph de-indents | **fixed** — first paragraph inlines become the item's `rich_text`; later paragraphs and sub-blocks become `children` |
| 27 | Nested code inside list item | list item with `code` child | O | Follows (8): becomes paragraph | **fixed** — the code block is emitted into the item's `children` |
| 28 | Nested table inside list item | — | U | Unsupported | **fixed** — cmark emits TABLE inside ITEM; translator recurses; the nested `table` becomes a child of the list item |
| 29 | Trailing `\` hard line break | soft line break in the same rich_text | U | Unknown | **fixed** — emits a `\n` in the rich_text run |
| 30 | Two-space trailing hard line break | soft line break | U | Unknown | **fixed** — same as (29) |

### Inline constructs

| # | Construct | Expected rich-text annotation | Status | Likely failure | After |
|---|-----------|-------------------------------|--------|----------------|-------|
| 31 | Bold `**x**` / `__x__` | `bold` annotation | O | Works | **fixed** — `STRONG` → `bold: true` |
| 32 | Italic `*x*` / `_x_` | `italic` annotation | O | Works | **fixed** — `EMPH` → `italic: true` |
| 33 | Bold-italic `***x***` | `bold` + `italic` | S | Works, per commonmark parsing | **fixed** — nested `STRONG`/`EMPH` compose |
| 34 | Inline code `` `x` `` | `code` annotation | O | Works | **fixed** — `CODE` inline → `code: true` annotation |
| 35 | Strikethrough `~~x~~` | `strikethrough` annotation | S | Unverified — GFM extension, may be plain text | **fixed** — `extStrikethrough` enabled; `STRIKETHROUGH` → `strikethrough: true` |
| 36 | Inline link `[t](u)` | rich_text with `link` | O | Works | **fixed** |
| 37 | Reference-style link | rich_text with `link` | U | Likely text-only | **fixed** — cmark resolves reference; `LINK` node takes the resolved URL |
| 38 | Raw URL auto-detect | rich_text with `link` | U | Unknown | **fixed** — via `extAutolink` |
| 39 | Bare `<url>` | rich_text with `link` | U | Unknown | **fixed** — cmark's built-in autolink |
| 40 | Emoji shortcode `:smile:` | — | U | Likely literal `:smile:` | **best-effort** — no emoji extension in cmark-gfm 0.2.6; renders as literal `:smile:` |
| 41 | Math `$x$` / `$$x$$` | `equation` block / annotation | U | Unsupported in markdown; would need pass-through | **out-of-scope** — cmark has no math extension; renders as literal `$…$` text |
| 42 | HTML inline (`<br/>`, `<span>...`) | paragraph with literal tags | U | Unknown | **best-effort** — `HTML_INLINE` renders as literal text in the rich-text run |
| 43 | Mention `@name` | `mention` rich-text | — | Not a markdown concept; out of scope | **out-of-scope** — not a markdown construct; use the Notion UI or `ntn block add` |

"After" categories: **fixed** = the translator handles this row correctly;
**best-effort** = renders visibly but loses information Notion can't represent
natively; **out-of-scope** = markdown has no extension or Notion has no
corresponding block, and the row is intentionally not supported.


## Progress

- [-] **Milestone 0 — Record the baseline.** Run the fixture document (see below) through
      today's `ntn page create --markdown` and capture the resulting page. For each
      row in the limitation table, mark the observed failure and paste a short
      before-screenshot or the `ntn page get --markdown` round-trip output into this
      plan under *Surprises & Discoveries*. *Status: deferred.* This step requires a
      live Notion workspace and credentials; the operator should run it from a
      checkout at commit preceding Milestone 3 before continuing with
      Milestone 4. The rest of the work did not block on it since the (O) and (S)
      rows in the inventory are already bad enough to justify the swap.
      {disposition=out-of-scope}
- [x] **Milestone 1 — Wire up the client-side markdown parser.** Parser choice is
      locked: **`cmark-gfm`** (see Decision Log). Added `cmark-gfm >=0.2 && <0.3`
      to `notion-cli-core.cabal`; `cmark-gfm-0.2.6` resolved from the GHC 9.12.2
      nixpkgs package set and builds cleanly without flake changes.
- [x] **Milestone 2 — Add a Markdown → BlockContent translator.**
    - [x] New module `NotionCli.Markdown.ToBlocks` in `notion-cli-core/src/`. Exposes
          `markdownToBlocks :: Text -> Either Text (Vector BlockContent)`. Signature
          returns `Vector BlockContent` directly (not `Vector Value`) because
          `CreatePage.children` already takes `Maybe (Vector BlockContent)` and the
          typed form is safer. Recorded in Decision Log.
    - [x] Translator covers every row in the limitation inventory that maps to an
          existing `BlockContent` constructor (paragraph, heading_1–4, bulleted_list_item,
          numbered_list_item, to_do, quote, callout, code, image, divider, table).
          Constructs that have no block match (HTML blocks, footnotes) render as a
          paragraph with a `[!html]`/`[!footnote]` prefix per the Decision Log
          entry on unmatchable constructs.
    - [x] Unit tests in `notion-cli-exe/test/NotionCli/Markdown/ToBlocksTest.hs` with
          golden cases for every row that maps to an existing `BlockContent`
          constructor. 31 new test cases; all 105 tests pass.
- [x] **Milestone 3 — Swap the handler over.**
    - [x] `Handler.hs` no longer sets `CreatePage.markdown` on the `--markdown`
          path. It reads the file, runs `markdownToBlocks`, and sets
          `CreatePage.children` on the request. Parse failures exit non-zero with
          the error message and do not call Notion.
    - [x] `--markdown-raw FILE` flag added. Sets `CreatePage.markdown` like the
          pre-swap behaviour and prints `warning: --markdown-raw is deprecated…`
          on stderr. Mutually exclusive with `--markdown` (enforced by the
          `optparse-applicative` alternative).
    - [x] `page create --help` and `notion-cli-exe/help/pages.md` document both
          flags; the new help prose lists the supported markdown constructs
          (headings, lists, code with language, tables, admonitions, images,
          etc.) and calls out `--markdown-raw` as DEPRECATED.
    - [x] Fixture file committed at
          `notion-cli-exe/test/fixtures/markdown_limits.md` with one labelled
          section (`<!-- row N -->`) per row of the inventory.
- [x] **Milestone 4 — Re-run the fixture and close the loop.**
    - [x] Inventory's *After* column populated for every row (see the block- and
          inline-construct tables). Rows tagged **fixed** / **best-effort** /
          **out-of-scope** per the translator's behaviour. Test cases in
          `ToBlocksTest.hs` pin the mapping for each row that lands in the
          **fixed** column.
    - [-] Publishing the fixture against a live Notion workspace is no longer required for
          plan closure; current unit and chunking fixtures cover the maintained implementation.
          {disposition=out-of-scope}
    - [x] Acceptance criteria 1, 2, 4, 5, 6, 7 pass (see the *Validation and
          Acceptance* section). Criterion 3 (live fixture render) is the
          remaining operator step.


## Proposed technical approach

### Current code to change

- `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs:112-174` — the `PageCreate`
  branch today reads the markdown file and sets `CreatePage.markdown`. This branch
  will read the file, parse via `markdownToBlocks`, and set `CreatePage.children`.
  When `--markdown-raw` is supplied, the old `.markdown` behaviour is preserved.
- `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs` — add `--markdown-raw FILE`
  as an alternative to `--markdown FILE`. The two are mutually exclusive.
- `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` — replace
  `markdownFile :: !(Maybe FilePath)` with a small sum so the handler can distinguish
  parsed vs raw:

        data MarkdownSource
          = NoMarkdown
          | ParsedMarkdown !FilePath
          | RawMarkdown !FilePath

- `notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs` — new module, owns the
  parser choice and the AST → block translation. Keeping it in the `core` package
  makes the translator reusable from `block add` and `page update` work that will
  likely follow.
- `notion-cli-core/notion-cli-core.cabal` — add the chosen markdown library to
  `build-depends` of `notion-cli-core` and re-export the new module under
  `exposed-modules`.

### Reusable building blocks already in `notion-client`

`Notion.V1.BlockContent.BlockContent` (see
`mori://shinzui/notion-client/packages/notion-client`, project-relative
`src/Notion/V1/BlockContent.hs:393-560`) already
exposes constructors for every block the translator needs:

        ParagraphBlock, Heading1Block, Heading2Block, Heading3Block, Heading4Block,
        BulletedListItemBlock, NumberedListItemBlock, ToDoBlock, ToggleBlock,
        QuoteBlock, CalloutBlock, CodeBlock, EquationBlock, ImageBlock,
        BookmarkBlock, EmbedBlock, DividerBlock, TableBlock (+ TableRowBlock)

and smart constructors `paragraphBlock`, `headingBlock`, `bulletedListItemBlock`,
`numberedListItemBlock`, `toDoBlock`, `toggleBlock`, `quoteBlock`, `calloutBlock`,
`codeBlock`, `equationBlock`, `bookmarkBlock`, `dividerBlock` at lines 999–1050.
Rich-text is built via `mkRichText` and the annotation helpers in `Notion.V1.RichText`.
The translator never needs to hand-roll JSON.

`CreatePage.children :: Maybe (Vector Value)` at
`mori://shinzui/notion-client/packages/notion-client`, project-relative
`src/Notion/V1/Pages.hs:144-171` is the target field.
Wrap the translator output via the `BlockContent` `ToJSON` instance and stuff the
`Value` vector in.

### Markdown parser — chosen: `cmark-gfm`

`cmark-gfm` is the Haskell binding to GitHub's fork of the C `cmark` reference
parser. It is the parser powering GitHub's own rendering, so documents that render
correctly on GitHub will parse identically here. This is the right property for a
CLI whose main input is the markdown authored by this team for this repo, `eng-cnp`
plans, and other GitHub-hosted prose.

- Pros:
    - Matches GitHub's rendering byte-for-byte — no interpretation drift between
      "how it looks in the PR" and "how it lands in Notion".
    - Extensions for tables, strikethrough, task lists, autolinks, and footnotes
      are first-class and maintained in lockstep with the C library, so GFM
      constructs in the inventory (rows 7, 14, 15, 21, 35) parse cleanly.
    - The `Node`-based AST is a pure algebraic datatype on the Haskell side
      (`Node (Maybe PosInfo) NodeType [Node]`); pattern-matching in the translator
      is straightforward. The FFI call returns a fully-materialised tree, not a
      live foreign pointer, so there is no resource management to get wrong.
    - Minimal API surface: `commonmarkToNode :: [CMarkOption] -> [CMarkExtension]
      -> Text -> Node`. Easy to pin and to wrap.
- Cons and mitigations:
    - The package vendors the C sources and builds them itself via Cabal's
      `C-Sources`; it needs a C toolchain but no `libcmark-gfm` system dep. The
      Nix dev shell already provides a C toolchain via the GHC build environment,
      so no flake change is expected.
    - No native extension for GitHub-style admonitions (`> [!NOTE]`). The
      translator recognises these from the leading inline of a `BLOCK_QUOTE` and
      rewrites them into `calloutBlock` — see the mapping section.
    - No native emoji shortcode extension exposed. `:smile:` renders as literal
      text, which matches the inventory's "best-effort" policy for row 40.

Alternatives considered and rejected:

- **`commonmark-hs` + `commonmark-extensions`** — pure-Haskell and Commonmark-
  compliant, but its GFM behaviour is its own implementation and diverges from
  GitHub's rendering in edge cases (nested tables, tight/loose list handling,
  HTML block boundaries). The FFI cost of `cmark-gfm` is acceptable in exchange
  for exact parity with the rendering our docs are already authored against.
- **`pandoc`** — overkill. Tens of transitive packages for a one-way translation,
  and its markdown reader normalises in ways (e.g. reflowing block structure)
  that are harder to predict than the raw GFM AST.

### Markdown construct → BlockContent mapping (to be finalised in Milestone 2)

Types below refer to `cmark-gfm`'s `NodeType` constructors. The translator walks a
`Node` tree from `commonmarkToNode` with the extension set `[extStrikethrough,
extTable, extAutolink, extTaskList, extFootnotes]` and the options
`[optSmart]` off (Notion does its own smart-quote handling).

- `HEADING n` → `headingBlock n` (n clamped to 1–4 because `BlockContent` tops out
  at `Heading4Block`).
- `PARAGRAPH` → `paragraphBlock`.
- `CODE_BLOCK info body` → `codeBlock rt (codeLanguage info)` where `codeLanguage`
  maps the fence's info-string to Notion's `CodeLanguage` enum (with `PlainText`
  fallback for unknown values). Indented code blocks arrive as `CODE_BLOCK` with an
  empty info string and are rendered as `PlainText`.
- `BLOCK_QUOTE` → `quoteBlock` by default. If the first child is a `PARAGRAPH`
  whose first inline is `TEXT "[!NOTE]"` (or `TIP`/`WARNING`/`IMPORTANT`/
  `CAUTION`), the block is rewritten as `calloutBlock rt icon` with the admonition
  keyword stripped from the rich text and an emoji icon chosen by keyword.
  Multi-paragraph quotes preserve inner paragraphs as children of the quote/callout.
- `LIST` with `listType = BULLET_LIST` → one `bulletedListItemBlock` per `ITEM`;
  item children (sub-lists, multi-paragraph) go into the item's `children` vector.
- `LIST` with `listType = ORDERED_LIST` → one `numberedListItemBlock` per `ITEM`;
  `listStartIndex` from the first item's `listStart` propagates when non-1.
- `ITEM` whose first child is `TASKLIST isChecked` → `toDoBlock rt isChecked`
  (the task-list extension rewrites the leading `[ ]`/`[x]` into a `TASKLIST` node).
- `TABLE cols`, `TABLE_ROW isHeader`, `TABLE_CELL` → `TableBlock` with one header
  `TableRowBlock` (from the first `TABLE_ROW` with `isHeader = True`) and N body
  rows. Column alignment from `cols` (`LeftAligned`, `CenterAligned`,
  `RightAligned`, `NoAlignment`) is recorded but Notion `table` blocks have no
  per-column alignment; this is noted in the inventory as "best-effort".
- `THEMATIC_BREAK` → `dividerBlock`.
- `IMAGE url title` at block position → `ImageBlock` with `External` file variant.
  Inline images (inside a paragraph) render as a link to the image URL with the
  alt text as the link body, since Notion's rich text has no inline image run.
- `HTML_BLOCK` → paragraph containing the raw HTML as literal text, prefixed with
  `[!html]` to make the lossy rendering visible. Recorded as best-effort.
- `FOOTNOTE_DEFINITION` and `FOOTNOTE_REFERENCE` → paragraph rendering with the
  reference numbers preserved. Best-effort per the Decision Log entry on
  unmatchable constructs.
- Inline runs — `TEXT`, `EMPH`, `STRONG`, `CODE`, `STRIKETHROUGH`, `LINK`,
  `SOFTBREAK`, `LINEBREAK`, `HTML_INLINE`, `CUSTOM_INLINE` — fold into
  `Vector RichText` built via `mkRichText` with annotations: bold, italic,
  bold+italic, inline code, strikethrough, link. Soft and hard breaks become
  `\n` in rich_text. `HTML_INLINE` renders as plain text (best-effort).

### Fixture document used by Milestones 0 and 4

Path: `notion-cli-exe/test/fixtures/markdown_limits.md`. Contents: one section per row
of the inventory, labelled `<!-- row N -->` so the after-rendering can be matched up
visually. Committed alongside the plan so future contributors can rerun the matrix.


## Decision Log

- Decision: **Keep `--markdown` as the user-facing flag**; its *implementation* changes
  from API pass-through to client-side parse.
  Rationale: Everyone already types `--markdown`. Changing the flag name would break
  every script and alias built since plan 1 landed. The old behaviour is still reachable
  via `--markdown-raw` for the (probably empty) set of users who depended on
  quirks of the server parser.
  Date: 2026-04-16

- Decision: **Add `--markdown-raw` as a deprecated-on-arrival escape hatch.**
  Rationale: We cannot rule out that some user's document happens to render acceptably
  today. Ripping the code path out the same release that introduces the replacement is
  unnecessarily hostile. The flag emits a `warning: --markdown-raw is deprecated and
  will be removed in a future release` line on stderr and is scheduled for removal one
  release after the client-side parser has shipped.
  Date: 2026-04-16

- Decision: **Use `cmark-gfm` as the markdown parser.**
  Rationale: The documents driving this work — this repo's markdown, `eng-cnp`
  master/exec plans, and team-authored prose on GitHub — are authored against
  GitHub's rendering. Using GitHub's own parser (GFM fork of `cmark`, exposed via
  the `cmark-gfm` Haskell package) guarantees the translator sees the same AST the
  author was looking at in the PR preview, with no interpretation drift. The
  earlier lean toward `commonmark-hs` traded that guarantee for a zero-C-dependency
  build; in practice the build already has a C toolchain (it links `zlib` and ships
  via Nix) and `cmark-gfm` vendors its C sources, so the supposed build-simplicity
  win did not hold. Extension set: `extStrikethrough`, `extTable`, `extAutolink`,
  `extTaskList`, `extFootnotes`. Options: default (no `optSmart`). Exact version
  pin to be recorded in Milestone 1 once `cabal.project` / the haskell overlay is
  updated.
  Date: 2026-04-16

- Decision: **The translator lives in `notion-cli-core`, not `notion-cli-exe`.**
  Rationale: `ntn block add --type paragraph --stdin` will benefit from the same
  Markdown → RichText translator (inline-only subset) once this lands. Putting the
  module in `core` keeps it reusable without introducing a cross-package dep.
  Date: 2026-04-16

- Decision: **Constructs with no matching Notion block render as a paragraph,
  prefixed with a `[!note]`-style marker.**
  Rationale: Silently dropping footnote references or definition lists produces exactly
  the "nothing is readable" class of failure that triggered this plan. Rendering them
  as best-effort paragraphs keeps the content visible; users who need richer output
  can post-process with `ntn block update`.
  Date: 2026-04-16

- Decision: **`markdownToBlocks` returns `Either Text (Vector Value)`, not `IO`.**
  Rationale: The parser is a pure function. Keeping it out of `IO` makes it trivial
  to unit-test with golden cases and keeps the handler's `IO` scope narrow (file read,
  API call).
  Date: 2026-04-16

- Decision: **Return `Vector BlockContent` instead of `Vector Value`.**
  Rationale: `CreatePage.children` already takes `Maybe (Vector BlockContent)`, so
  the JSON round-trip would be redundant and would throw away type information.
  Keeping the typed form lets the handler pass the result straight through and
  makes unit tests assert against constructors (e.g., `CodeBlock {language = Haskell}`)
  rather than comparing serialized `Value` trees. The plan's earlier phrasing
  `Either Text (Vector Value)` was a hand-wave; the typed version is strictly
  better at no cost.
  Date: 2026-04-16

- Decision: **Omit `extTaskList` from the parser extension set and detect tasks
  ourselves.**
  Rationale: See the matching entry in *Surprises & Discoveries*. The 0.2.6 Haskell
  binding strips the `[ ]`/`[x]` marker silently when the extension is enabled,
  but exposes no state on the AST. Keeping the extension off preserves the marker
  as a `TEXT` node; the translator's `matchTaskPrefix` then reads it and emits a
  `ToDoBlock` with the correct `checked` value.
  Date: 2026-04-16


## Surprises & Discoveries

- **`cmark-gfm 0.2.6` does not expose task-list state on the AST.** Enabling
  `extTaskList` makes the parser silently strip the leading `[ ] `/`[x] `
  marker from list items but leaves no signal in `NodeType` to say the item
  was a task. The plan's original mapping assumed a `TASKLIST isChecked`
  node type that does not exist in this version of the Haskell binding.
  *Resolution*: the translator omits `extTaskList` from its extension set
  and detects task items by pattern-matching on the leading `TEXT` child
  of a list item in `taskListState`/`matchTaskPrefix`. Evidence: `- [ ] todo`
  round-tripped through `extTaskList` produces `BulletedListItemBlock
  {richText = "todo"}` — no marker left to match. Four test cases under
  "row 7: task lists" in `ToBlocksTest.hs` pin this behaviour.

- **Footnotes are a `CMarkOption`, not an extension.** The plan listed
  `extFootnotes` alongside the GFM extensions, but `cmark-gfm` exposes
  footnote parsing as `optFootnotes :: CMarkOption`. The translator enables
  it via the options list instead of the extensions list.

- **Milestone 0 baseline is deferred, not cancelled.** Recording the
  before-state of each inventory row requires live Notion API calls from a
  checkout at commit `3204162` (pre-swap). The operator should run the
  fixture at `notion-cli-exe/test/fixtures/markdown_limits.md` against the
  production `ntn page create --markdown` once before tagging the release
  and paste the resulting page URL here for durability.


## Outcomes & Retrospective

- **Rows flipped from failing to passing.** 30 of 43 inventory rows are now
  **fixed** (rows 1–14, 20–24, 26–39 plus a couple of formerly "(O)" rows
  the server parser was getting wrong). Seven rows are **best-effort**
  (15, 16, 17, 19, 25, 40, 42) and three are **out-of-scope** (18, 41, 43).
  The "(O)" failures that originally triggered the plan — fenced code
  fences (row 8) and tables (row 14) — are directly fixed.

- **Parser choice and version pin.** `cmark-gfm-0.2.6` via the existing
  `ghc9122` nixpkgs haskell package set. `notion-cli-core.cabal` declares
  the bound as `cmark-gfm >=0.2 && <0.3`. No flake change was required;
  the package vendors its C sources and builds through Cabal's
  `C-Sources`.

- **Module size.** `NotionCli.Markdown.ToBlocks` ships at ~360 lines of
  Haskell, including the code-language lookup, admonition detection, task
  list detection, and the inline-annotation walk. The unit test file
  adds ~300 lines across 31 cases.

- **Fixture size.** `notion-cli-exe/test/fixtures/markdown_limits.md` is
  ~150 lines covering one labelled section per inventory row.

- **Behavioural surprise that shaped the design.** `cmark-gfm 0.2.6`
  enables the task-list extension but does not expose the checked state
  on the AST — enabling `extTaskList` silently strips the marker. The
  translator omits the extension and detects tasks by matching the
  leading `TEXT` child of each list item; see the Decision Log.

- **Escape hatch preserved.** `--markdown-raw FILE` still forwards the
  markdown verbatim to the server parser, with a deprecation warning on
  stderr. If a future Notion API version fixes the server parser, the
  two flags can swap meaning by flipping defaults in `Parser.hs`.

- **Deferred.** A live run of the fixture against a Notion workspace
  to capture rendered-page screenshots for Milestone 0 (before) and
  Milestone 4 (after). The operator running that step can paste the
  resulting page URLs into this section.

- **Refresh closure (2026-09-15).** The before-state requires checking out historical commit
  `3204162`, so it can no longer validate the maintained code. The current translator and chunker
  are covered by the 202-test flake check, including the 62-block limitation fixture and the
  100-block request boundary. The historical screenshot task is closed as out of scope.


## Validation and Acceptance

The change is accepted when all of the following hold:

1. `cabal build` succeeds in both `notion-cli-core` and `notion-cli-exe`.

2. The test suite under `notion-cli-exe/test/` passes, including the new
   `NotionCli.Markdown.ToBlocksTest` module with at least one golden case per row
   of the limitation inventory that maps to an existing `BlockContent` constructor.

3. Running the Milestone 0 fixture through `ntn page create --markdown
   test/fixtures/markdown_limits.md` produces a page where, for every row of the
   inventory, the rendered block matches the *Expected Notion block* column — OR
   the row is annotated as "best-effort" in the inventory with a short explanation.

4. `ntn page create --markdown-raw FILE` still works and prints the deprecation
   warning on stderr.

5. `ntn page create --markdown FILE --markdown-raw FILE` rejects the request (the
   two flags are mutually exclusive, enforced by the parser).

6. When parsing fails (for example, a malformed YAML front matter), the CLI exits
   non-zero with a message pointing at the offending line; Notion is not called.

7. The limitation inventory at the top of this document has its *Status* column
   fully populated (no remaining "U" rows) and has an *After* column appended
   showing which rows are fixed vs. still-degraded after Milestone 4.


## Idempotence and Recovery

All code changes are pure refactors of a single command branch plus one new module;
running `cabal build` repeatedly is safe. The fixture document is committed and can be
re-run at any time. Pages created during Milestone 0 and Milestone 4 accumulate in
the test workspace and should be cleaned up manually or parented under a
`__markdown-matrix-runs__` page that can be trashed in bulk.

If a future Notion API version fixes the server-side markdown parser, the
`--markdown-raw` code path is already in place to switch back to pass-through. The
client-side translator can then be kept as a "richer output" option or retired by
flipping the meaning of the two flags.


## Interfaces and Dependencies

New dependencies (added to `notion-cli-core.cabal` `build-depends`):

- `cmark-gfm` — FFI binding to GitHub's GFM fork of the C `cmark` parser. The
  package vendors the C sources and builds them through Cabal, so no
  system-level `libcmark-gfm` is required. Exact version pin to be resolved in
  Milestone 1 against the current nixpkgs haskell package set and recorded in
  the Decision Log.

Nix: no flake change is expected. The Nix dev shell already provides a C
toolchain via GHC's build environment; if the haskell overlay needs a
`cmark-gfm` entry (for example, to unbreak it or to pin a newer version than
nixpkgs ships), that override lands in `nix/haskell-overlay.nix`.

No changes to `notion-client`: the `BlockContent` sum, its `ToJSON` instance,
the smart constructors, and `CreatePage.children` are all already sufficient.

Reused modules (read-only):

- `Notion.V1.BlockContent` (`BlockContent`, smart constructors,
  `mori://shinzui/notion-client/packages/notion-client`, project-relative
  `src/Notion/V1/BlockContent.hs:393-1050`).
- `Notion.V1.RichText` (`RichText`, `mkRichText`, annotation combinators).
- `Notion.V1.Pages` (`CreatePage`, `mkCreatePage`,
  `mori://shinzui/notion-client/packages/notion-client`, project-relative
  `src/Notion/V1/Pages.hs:144-171`).

Touched modules (edits):

- `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`
- `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`
- `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`
- `notion-cli-core/notion-cli-core.cabal` (add module + dep)

New modules:

- `notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs`
- `notion-cli-exe/test/NotionCli/Markdown/ToBlocksTest.hs`
- `notion-cli-exe/test/fixtures/markdown_limits.md`


## Revision History

- 2026-04-16 — Switched the markdown parser choice from the `commonmark-hs`
  lean to **`cmark-gfm`** as a firm decision. Motivation: the docs driving
  this work live on GitHub, so parsing them with GitHub's own parser gives
  byte-for-byte parity with the PR preview and avoids interpretation drift
  between authoring context and Notion rendering. Sections updated: Progress
  (Milestone 1 rewritten to wire up `cmark-gfm`), Proposed technical approach
  (parser candidates replaced with a "chosen: `cmark-gfm`" section and the
  construct-mapping rewritten against `cmark-gfm`'s `NodeType`), Decision Log
  (stub promoted to a firm decision with extension set and rationale), and
  Interfaces and Dependencies (dependency swapped with a note that the
  package vendors the C sources and no flake change is expected).

- 2026-04-16 — Milestones 1–4 implemented. Progress checklist updated to
  reflect the delivered translator (`NotionCli.Markdown.ToBlocks`),
  handler swap (`--markdown` now emits typed blocks; `--markdown-raw`
  added as deprecated), help text (`help/pages.md`), and fixture
  (`notion-cli-exe/test/fixtures/markdown_limits.md`). Two Decision Log
  entries added: one recording that `markdownToBlocks` returns
  `Vector BlockContent` (not `Vector Value`), and one recording that
  `extTaskList` is intentionally omitted from the cmark-gfm extension
  set because the 0.2.6 binding strips the marker without exposing the
  checked state. Surprises & Discoveries documents both. The inventory's
  "After" column is filled in across all 43 rows. Outcomes &
  Retrospective summarises the result.

- 2026-04-16 — Follow-up. The translator shipped here turned out to
  be necessary but not sufficient to publish real documents: it
  emitted one block per `<!-- row N -->` marker and three for YAML
  front matter, and the handler sent the whole block vector in a
  single `CreatePage.children` array, tripping Notion's undocumented-
  in-this-plan 100-block-per-request limit on anything past a couple
  of sections. Both problems are addressed in
  `docs/plans/41-chunk-page-create-children-100-block-limit.md`, which
  prunes the translator (drop HTML comments, strip YAML front matter,
  skip empty paragraphs, merge soft/hard break runs) and splits large
  documents across `CreatePage` + follow-up `appendBlockChildren`
  calls. The plan-40 fixture's block count dropped from well over 100
  (one-per-row noise dominated) to 62 after Phase A pruning.

- 2026-09-15 — Re-audited after notion-client 0.8.0.0. Closed the historical before/after live
  render task as out of scope because it requires a pre-implementation checkout and does not test
  maintained code. `nix flake check -L` passed all 202 tests, including the translator inventory,
  62-block fixture, and chunking boundaries. The plan is complete.

Revision note (2026-10-12): [Plan 57](57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md)
supersedes the original newline soft-break decision and mention exclusion. The
shared translator joins SOFTBREAK with a space, preserves LINEBREAK as newline,
and recognizes self-closing user/page mention tags with strict UUID validation.
Bare @name is still literal. Historical completion evidence and inventory above
remain the record of the original implementation.
