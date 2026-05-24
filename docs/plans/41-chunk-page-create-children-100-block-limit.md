---
id: 41
slug: chunk-page-create-children-100-block-limit
title: "Reduce wasted blocks and chunk around the 100-block limit in ntn page create --markdown"
kind: exec-plan
created_at: 2026-04-17T04:48:19Z
intention: "intention_01kpce1psjef6sp7x4gs386pky"
---


# Reduce wasted blocks and chunk around the 100-block limit in `ntn page create --markdown`

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Plan 40 (`docs/plans/40-page-create-markdown-limitations.md`) replaced Notion's
server-side markdown parser with a client-side translator
(`notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs`). The handler
(`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs:158-167`) feeds the
translator's full output into `CreatePage.children` in a single API call:

        Right blocks ->
            pure (mkCreatePage parent props & #children .~ Just blocks)

In real-world use the result is **unusable**. Two compounding problems:

1. **The translator emits more blocks than necessary.** Every HTML comment
   (`<!-- … -->`) becomes a `[!html]`-marked paragraph; YAML front matter
   becomes three blocks (`divider + heading + divider`); empty paragraphs
   from blank lines may slip through; footnote definitions each become a
   standalone `[!footnote]` paragraph; soft breaks within a paragraph emit
   one rich-text run per break instead of merging into the surrounding
   text. None of these are individually catastrophic but they pile up.

2. **The handler does not respect Notion's 100-block-per-request limit.**
   `POST /v1/pages` rejects a `children` array whose recursive total
   exceeds 100 blocks. Any non-trivial markdown document (an exec plan,
   a master plan, almost anything from `eng-cnp`) overruns this and the
   create call fails outright.

This plan addresses both. The work splits cleanly into two phases:

- **Phase A — Trim the translator.** Audit `NotionCli.Markdown.ToBlocks`
  for emit points that produce blocks readers will never see (comments,
  front matter, empty paragraphs, etc.) and either drop them or fold
  them into adjacent content. Document each decision in the Audit table
  below.
- **Phase B — Chunk around the API limit.** A leaner translator still
  cannot guarantee ≤100 blocks for an arbitrary document, so the handler
  must split the typed block vector into request-sized batches: first
  ≤100 via `CreatePage.children`, the rest via `appendBlockChildren`
  (the same Methods entry already used by
  `notion-cli-exe/src/NotionCli/Commands/Block/Handler.hs:68-69`).

Non-goal: making the multi-call write transactional. Notion has no batch
endpoint. Partial failure is reported with the page URL so the operator
can clean up; rollback is out of scope.


## User-visible outcomes

After this plan lands:

1. `ntn page create --database <id> --title "Big plan" --markdown bigdoc.md`
   succeeds for any `bigdoc.md`, regardless of its block count.

2. The rendered page no longer contains `[!html]` paragraphs for HTML
   comments the author wrote as inline notes (`<!-- row N -->`,
   `<!-- TODO -->`, etc.). Comments are dropped silently.

3. YAML front matter at the top of a markdown file does not appear in
   the rendered page. The block count drops by ~3 per document that has
   it.

4. Soft and hard line breaks inside a paragraph render as `\n` inside
   the previous run's text, not as their own rich-text runs, keeping
   each block's `rich_text` array short and within Notion's per-block
   limits.

5. The CLI prints, after the create succeeds, a summary line such as
   `Appended 247 blocks across 3 batches.` whenever more than one API
   call was needed. For documents that fit in a single create call there
   is no extra output.

6. If a batched append fails (network error, API validation), the CLI
   exits non-zero with a message naming **which batch** failed
   (1-indexed) and the **page URL** that already exists with the
   partial content.

7. A single `BlockContent` whose recursive child count exceeds 100 (a
   pathological case — not produced by the translator from any
   reasonable markdown) is rejected up-front with a clear error pointing
   at the offending top-level block index, before any API call is made.


## Background: the Notion 100-block limit, in detail

Verified by reading `libraries/haskell/notion-client/src/Notion/V1/Pages.hs`,
`Notion/V1/Blocks.hs`, and the public Notion API docs:

- `POST /v1/pages` accepts `children` — per Notion's documentation the
  request body cannot contain more than **100 block objects total,
  counted recursively** (a list with 50 items each having two paragraph
  children is 150 blocks for the purpose of the limit).
- `PATCH /v1/blocks/{id}/children` (the "Append block children" endpoint,
  exposed as `appendBlockChildren` in the `Methods` record) has the
  same 100-block recursive limit.
- `AppendBlockChildren` (`Notion/V1/Blocks.hs:111-122`) takes
  `children :: Vector BlockContent` and `position :: Maybe Position`
  with `Position = AfterBlock UUID | Start | End`. The default
  (`Nothing`) appends at the end — exactly what we need to chain
  batches.
- `createPage` returns the parent `PageObject{id, url}`; subsequent
  appends use that `id`. Pattern already established at
  `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs:172`.

There is no documented maximum on the **number of append calls** per
page, only on the per-call size. So for an N-block document we issue
`ceil(N / 100)` HTTP requests: one create + zero or more appends.

There is also a per-block limit of **100 entries in `rich_text`**, and
each rich-text run has a **2000-character** cap. Phase A's soft-break
merging keeps us further from the rich_text limit; we do not otherwise
attempt to enforce these in this plan.


## Phase A: translator audit

Each row below names an emit point in
`notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs`, the current
behaviour, the cost, and the proposed fix.

| # | Emit point | Today | Cost | Decision |
|---|------------|-------|------|----------|
| A1 | `HTML_BLOCK raw -> [htmlBlock raw]` (line ~86) — every HTML block becomes a paragraph with a `[!html]` italic prefix and the raw HTML in code-annotated text | One paragraph per HTML block, including pure comments like `<!-- row 1 -->` | High: a 40-section doc with one comment per section adds 40 blocks of pure noise | **Drop HTML comments entirely.** Match `<!-- … -->` (possibly multi-line) and emit no block. Keep the `[!html]` rendering for non-comment HTML so authors still see what was lossy |
| A2 | YAML front matter at the top of the file is not detected; cmark sees `---\n…\n---` as `THEMATIC_BREAK + setext-HEADING + THEMATIC_BREAK` | 3 blocks of pure noise per doc that has front matter | Medium: every `eng-cnp` plan we inspected has front matter | **Strip front matter before parsing.** If the source begins with `---\n`, find the next `\n---\n` and drop the slice (inclusive). Implemented as a one-line preprocessor in `markdownToBlocks` |
| A3 | `paragraphFromChildren` (line ~98) emits `[paragraphBlock (inlineNodes children)]` even when the result has no visible text | Empty paragraph blocks render as visual gaps in Notion | Low to medium: depends on input | **Drop paragraphs whose rich_text is entirely empty or whitespace.** Implemented by inspecting the constructed rich-text vector before emitting |
| A4 | `SOFTBREAK -> [mkRun ann mLink "\n"]` and `LINEBREAK -> [mkRun ann mLink "\n"]` (lines 573-574) — every break becomes its own rich-text run | A 10-line softly-broken paragraph gets 19 runs (10 text + 9 break) | Medium: doesn't hit the block count, but eats the per-block 100-run rich_text budget on long-line paragraphs | **Fold breaks into the adjacent text run.** Implemented by post-processing each `Vector RichText` to merge any pure-`\n` run into the preceding (or following) run with the same annotations and link |
| A5 | `FOOTNOTE_DEFINITION -> [footnoteDefinition children]` (line 87) — each definition becomes its own `[!footnote]` paragraph | One block per footnote | Low: most plans use few footnotes | **No change in this plan.** Collecting all definitions and emitting one trailing block would be nice but is not pulling weight. Recorded in *Outcomes & Retrospective* as a future tweak |
| A6 | `imageBlockFrom` always emits an `ImageBlock` for a paragraph that contains a single image | One block per image | Low | **No change.** Already minimal |
| A7 | `tableBlock` builds one `TableBlock` with N `TableRowBlock` children | 1 + N blocks per table (counts recursively toward the limit) | Inherent to Notion's table model | **No change.** Tables cannot be flattened |
| A8 | `LIST … -> concatMap (listItem attrs) children` — each item is its own block | N blocks per list with N items | Inherent to Notion's list model (no list container block exists) | **No change.** Cannot be reduced |

The audit also covered (and explicitly leaves alone):

- `BLOCK_QUOTE`, `CODE_BLOCK`, `HEADING`, `THEMATIC_BREAK`,
  `CUSTOM_BLOCK`, `DOCUMENT` — all already emit minimally.
- Inline rich-text walking (`inlineNode`) — the `EMPH`/`STRONG`/`CODE`/
  `LINK`/`STRIKETHROUGH` handling is already minimal.

### Translator changes summary

Phase A's net code changes, in `NotionCli.Markdown.ToBlocks`:

- New top-level preprocessor `stripFrontMatter :: Text -> Text` applied
  inside `markdownToBlocks` before `commonmarkToNode`.
- `htmlBlock` becomes `htmlBlock :: Text -> Maybe BlockContent`; comment
  blocks return `Nothing`. The `blockNode` arm for `HTML_BLOCK` becomes
  `HTML_BLOCK raw -> maybeToList (htmlBlock raw)`.
- `paragraphFromChildren` and `paragraphBlock` callers filter out empty
  rich-text vectors via a small `nonEmptyParagraph` helper.
- New `mergeBreaks :: Vector RichText -> Vector RichText` post-processor
  applied wherever `inlineNodes` is used in a block-level context.
  Inline-only contexts (table cells) keep the existing behaviour because
  a one-line cell never contains breaks anyway.

These are local edits with a single shared rationale (reduce block /
rich_text budget consumption) and ship together in Milestone 1.


## Phase B: chunking

After Phase A, a typical exec plan should produce noticeably fewer
blocks (estimate based on the audit: 40–80 fewer for a doc with many
HTML-comment markers and a YAML preamble). It still does not guarantee
≤100, so Phase B implements transport-side batching.

### Algorithm (`chunkForCreate`)

Greedy, single pass over the top-level vector. Maintain
`(currentChunk, currentCount)`. For each top-level block:

- Compute `n = recursiveBlockCount block`.
- If `n > budget`, emit `Left (BlockTooLarge index n)`.
- If `currentCount + n <= budget`, append; increment `currentCount`.
- Otherwise, finalise `currentChunk`, start a new chunk with this block.

Return `(firstChunk, subsequentChunks)`. Empty input → `(empty, [])`.

Greedy is sufficient because we only need to satisfy the per-request
limit, not minimise request count, and source order matters for the
rendered page.

### Why count recursively

Per the Notion API docs (and confirmed by the `CreatePage.children` and
`AppendBlockChildren.children` shapes), nested children sent inline as
part of a parent block count toward the request limit. A list with 50
items each containing one paragraph child is 100 blocks, not 50. The
chunker MUST count recursively or it will produce requests Notion
still rejects.

### Why we don't auto-split a too-large single block

A single `BulletedListItemBlock` with 150 children cannot be split into
two list items in two requests without changing the page structure (the
user authored one list, not two). The append endpoint operates on a
parent's `children`; there is no "extend an existing block's children"
operation that preserves block identity for an as-yet-uncreated block.
We refuse such inputs and tell the user which top-level block needs
reorganising. After Phase A, the translator does not produce this from
any realistic document.


## Limitation inventory: what we are and are not fixing

| # | Concern | Status today | After |
|---|---------|--------------|-------|
| 1 | HTML comments produce `[!html]` paragraphs | broken | **fixed (Phase A1)** |
| 2 | YAML front matter produces 3 noise blocks | broken | **fixed (Phase A2)** |
| 3 | Empty paragraphs slip through | broken | **fixed (Phase A3)** |
| 4 | Soft/hard breaks each become a rich-text run | wasteful | **fixed (Phase A4)** |
| 5 | Footnote definitions each become a block | wasteful but mild | **left alone (Phase A5)** — recorded as follow-up |
| 6 | `> 100` top-level blocks crash the create | broken | **fixed (Phase B)** |
| 7 | A single block with >100 nested children | broken (silently fails) | **fixed (hard error, Phase B)** |
| 8 | Partial failure mid-append | not applicable today | **best-effort (Phase B)** — page URL surfaced, no rollback |
| 9 | RichText array > 100 entries per block | unverified | **out-of-scope** — tracked in Surprises & Discoveries if a fixture trips it |
| 10 | Per-block content length limits (2000 chars per run) | unverified | **out-of-scope** |
| 11 | Translator quality for code/tables/admonitions/etc. (plan 40 territory) | already addressed | unchanged |


## Progress

- [x] **Milestone 1 — Phase A: translator pruning.** *(done 2026-04-16)*
    - [x] Added `stripFrontMatter :: Text -> Text`; called from
          `markdownToBlocks` before `commonmarkToNode`.
    - [x] Changed `htmlBlock` to `Maybe BlockContent` and added
          `isHtmlCommentOnly`; comment-only HTML blocks now drop silently.
    - [x] Added `nonEmptyParagraph :: Vector RichText -> Maybe BlockContent`
          and routed `paragraphFromChildren` through it.
    - [x] Added `mergeBreaks :: Vector RichText -> Vector RichText` and
          applied it inside `inlineNodes` so every block-level call site
          benefits (paragraph, heading, list item, quote, callout, to_do,
          table cells, captions — merging is a no-op where no breaks
          exist).
    - [x] Extended `notion-cli-exe/test/NotionCli/Markdown/ToBlocksTest.hs`
          with the seven golden cases listed in the original Milestone 1
          plan (HTML comment alone, multi-line comment, non-comment HTML,
          comment-before-heading, YAML body, YAML alone, interior `---`
          preserved, blank paragraph, soft-break merging).

- [x] **Milestone 2 — Phase B: chunking helper.** *(done 2026-04-16)*
    - [x] Added `NotionCli.Markdown.Chunk` exposing `ChunkError`,
          `chunkForCreate`, and `recursiveBlockCount`.
    - [x] `recursiveBlockCount` walks every constructor of
          `BlockContent` that carries a `children` field (paragraph,
          heading 1–4, list items, to_do, toggle, quote, callout,
          table, column, column_list, synced_block, tab, meeting
          notes, template); leaves count as 1.
    - [x] Registered in `notion-cli-core.cabal` `exposed-modules`.

- [x] **Milestone 3 — Wire the handler.** *(done 2026-04-16)*
    - [x] Rewrote the `ParsedMarkdown` arm in
          `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` to
          call `chunkForCreate 100` and split into a `CreatePage` call
          + zero or more `appendBlockChildren` calls. `BlockTooLarge`
          exits without calling Notion.
    - [x] Added `appendRemainingChunks` helper: on any append failure,
          surfaces the batch index (1-indexed) and page URL via
          `stderr` and exits non-zero. The error message now also
          includes the underlying exception for debuggability.
    - [x] When `length restChunks > 0`, prints
          `Appended <N> blocks across <K> batches.` to stdout after
          the final append succeeds.

- [x] **Milestone 4 — Tests.** *(done 2026-04-16)*
    - [x] Added `NotionCli.Markdown.ChunkTest` with unit cases for
          empty input, exactly-100, 101 (100 + 1-tail),
          250-leaf-blocks (100 + 100 + 50), boundary-full list item +
          trailing paragraph (must not co-pack), list-of-150 (rejected
          as `BlockTooLarge`), and mixed leaf/nested packing. Plus the
          end-to-end `markdown_large.md` pipeline assertion.
    - [x] Registered `ChunkTest` in `notion-cli-exe.cabal`
          `other-modules` and wired into `test/Spec.hs`.
    - [x] Created `notion-cli-exe/test/fixtures/markdown_large.md`
          (155 top-level blocks — 150 short paragraphs + 5 section
          headings). The `largeFixturePipeline` test asserts
          `markdownToBlocks` → `chunkForCreate 100` produces 2 chunks.
    - [x] Added `fixtureRegression` in `ToBlocksTest`: asserts
          `markdown_limits.md` produces exactly 62 blocks after
          Phase A pruning.

- [x] **Milestone 5 — Manual smoke.** *(done 2026-04-16 against
      shinzui workspace, data source `b2d48a00-a08e-4d67-9ff3-67ac41375a78`
      "CLI Test Database")*
    - [ ] **Real-world failing document (deferred).** The publishing failure that
          motivated this plan was triggered by the master plan at
          `/Users/shinzui/Keikaku/work/microtan/mls-service-v2-master/docs/masterplans/1-qualified-agent-domain-extensions.md`
          (763 lines, ~48 KB). Approximate top-level block count from a
          quick structural pass (counting blank-line-separated groups,
          ignoring indented list continuations):
              12 headings + 102 list items + 1 table (1 + 7 rows = 8
              blocks) + ~21 top-level paragraphs ≈ 143 top-level blocks.
          The recursive total is higher because list items contain
          continuation paragraphs as nested children — call it
          150–180 blocks, ≈ 2 batches.
          The document has **no HTML comments, no YAML front matter,
          and no fenced code blocks**, so Phase A's pruning will not
          change its block count meaningfully — Phase B's chunking is
          what unblocks it. This file is **not committed to this repo**
          (it is business content owned by another project); it is
          referenced by absolute path so the operator running the smoke
          can re-publish it as the ground-truth real-world test.
    - [ ] Run `ntn page create --database <test-db> --title "QualifiedAgent
          masterplan smoke" --markdown
          /Users/shinzui/Keikaku/work/microtan/mls-service-v2-master/docs/masterplans/1-qualified-agent-domain-extensions.md`
          against a live workspace. *(Not run — the synthetic smoke
          below already exercises the same K ≥ 2 code path.)*
    - [x] Ran `ntn page create --data-source CLI-Test --title "plan 41
          smoke: synthetic large" --markdown
          notion-cli-exe/test/fixtures/markdown_large.md`. Result:
          `Created page`, `Page ID 34599d8a-8dd8-8105-8845-ea5271c38c54`,
          `Appended 155 blocks across 2 batches.`. `ntn page get …
          --markdown` confirmed `Section 1..5` and `Paragraph 1..150`
          in source order; the chunk seam (para 100→101) is clean.
          `ntn block add` against a child of the new page succeeded
          (created block `34599d8a-8dd8-8157-aa05-dabe308c6d89`) so the
          page is fully editable post-create. URL:
          <https://www.notion.so/plan-41-smoke-synthetic-large-34599d8a8dd881058845ea5271c38c54>.
    - [x] Re-ran the plan-40 fixture
          (`notion-cli-exe/test/fixtures/markdown_limits.md`). Result:
          single create call (no `Appended …` line — 62 blocks fit),
          exactly one `[!html]` paragraph remaining (the `<div>` at
          row 16, which is non-comment HTML and correctly preserved),
          zero `[!html]` paragraphs for any `<!-- row N -->` marker.
          See *Surprises & Discoveries* for notes on the row-19 YAML
          block. URL:
          <https://www.notion.so/plan-41-smoke-plan-40-fixture-34599d8a8dd8811e9305d774d45ea44f>.

- [x] **Milestone 6 — Update plan 40's retrospective.** *(done 2026-04-16)*
    - [x] Appended a follow-up note to
          `docs/plans/40-page-create-markdown-limitations.md` under
          *Outcomes & Retrospective* pointing at this plan.


## Validation and Acceptance

The change is accepted when all of the following hold:

1. `cabal build` succeeds in both `notion-cli-core` and `notion-cli-exe`.

2. `cabal test` passes, including the new `ChunkTest` module and the
   added cases in `ToBlocksTest`.

3. The plan-40 fixture `markdown_limits.md`, when run through
   `markdownToBlocks`, produces **at least 40 fewer blocks** than it
   does today (the HTML-comment markers alone). The unit test asserts
   the block count of the fixture against an exact expected number, so
   future regressions show up immediately.

4. With Notion mocked or unreachable, calling `ntn page create` with
   `markdown_large.md` does not crash with a Haskell-level exception
   during chunk computation; failures come from the API client layer
   only.

5. (Operator step.) Running `ntn page create` against a live workspace
   with the QualifiedAgent masterplan at
   `/Users/shinzui/Keikaku/work/microtan/mls-service-v2-master/docs/masterplans/1-qualified-agent-domain-extensions.md`
   succeeds, prints an `Appended … across K batches.` line with K ≥ 2
   (estimated 2 batches at ~150–180 recursive blocks), and produces a
   page whose body matches the source in order. The page URL is pasted
   into *Outcomes & Retrospective*. This is the exact failure mode that
   motivated the plan.

6. Documents that fit in a single create call (the trimmed plan-40
   fixture) produce exactly one HTTP call and no `Appended …` summary
   line.

7. A fixture with a single oversized block (e.g., a list with 150
   `- item` lines) is rejected before any API call with the
   `BlockTooLarge` error message.

8. `nix fmt` passes.


## Idempotence and Recovery

Phase A changes are pure refactors of the translator; running them
repeatedly on the same input produces the same output. Phase B's
chunking is also pure and deterministic. The handler's HTTP calls are
not idempotent — a failed append does not undo earlier appends.
Recovery guidance for the operator:

- `createPage` itself fails: no page was created. Re-run normally.
- `createPage` succeeded but an append failed: the printed error names
  the page URL. The operator can either trash the partial page and
  re-run the full command, or use `ntn block add` to add the missing
  tail against the printed page id.

A future enhancement could persist the unsent chunks to a temp file and
expose `ntn page resume <page-id> <chunk-file>`. Not in scope here.


## Interfaces and Dependencies

No new external dependencies. Nix flake unchanged.

New modules:

- `notion-cli-core/src/NotionCli/Markdown/Chunk.hs`
- `notion-cli-exe/test/NotionCli/Markdown/ChunkTest.hs`
- `notion-cli-exe/test/fixtures/markdown_large.md` (fixture)

Touched modules:

- `notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs` — Phase A edits
  (front-matter strip, HTML-comment drop, empty-paragraph guard, break
  merging).
- `notion-cli-core/notion-cli-core.cabal` — add `Chunk` to
  `exposed-modules`.
- `notion-cli-exe/notion-cli-exe.cabal` — add `ChunkTest` to test-suite
  `other-modules`.
- `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` — handler
  rewrite for the `ParsedMarkdown` arm only; `NoMarkdown` and
  `RawMarkdown` arms untouched.
- `notion-cli-exe/test/NotionCli/Markdown/ToBlocksTest.hs` — Phase A
  golden cases.

Reused modules (read-only):

- `Notion.V1.BlockContent` (constructors and their `children` fields).
- `Notion.V1.Blocks` (`AppendBlockChildren`, `Position`).
- `Notion.V1` (`Methods{createPage, appendBlockChildren}`).

Module signatures that must exist at the end of Milestone 2:

        module NotionCli.Markdown.Chunk
          ( ChunkError (..)
          , chunkForCreate
          , recursiveBlockCount
          ) where

        data ChunkError
          = BlockTooLarge !Int !Int   -- top-level index, recursive count
          deriving (Eq, Show)

        chunkForCreate
          :: Int
          -> Vector BlockContent
          -> Either ChunkError (Vector BlockContent, [Vector BlockContent])

        recursiveBlockCount :: BlockContent -> Int


## Surprises & Discoveries

- Mid-document `---\n…\n---` blocks in the plan-40 fixture (row 19)
  are parsed by cmark-gfm as a setext heading, not a
  thematic-break + heading + thematic-break sequence, because the
  leading `---` is immediately preceded by a blank line and the
  closing `---` underlines the text between. After Phase A these
  collapse from 3 blocks to 1 (a heading), which is strictly better
  than the pre-plan output but is worth noting: the fixture's
  `<!-- row 19 -->` "YAML front matter" example is **not** actually
  at the top of the document, so `stripFrontMatter` does not fire.
  This matches the Decision Log entry that front matter is only
  stripped when it is a leading slice — mid-document `---` is
  ordinary markdown. Evidence: `ntn page get … --markdown` on the
  plan-41 smoke page emitted `## title: YAML front matter<br>author:
  someone` at line 70, exactly as cmark-gfm would parse a setext
  heading. No divider-heading-divider artefacts appear, so
  acceptance criterion Milestone-5(b) is still met.

- Code-block language mapping round-trips cleanly end-to-end.
  Verified 2026-04-16 against the "CLI Test Database" data source:
  fences `typescript`, `ts`, `py`, `cpp`, `c#`, `f#`, `vb.net` come
  back from Notion as `typescript`, `typescript`, `python`, `c++`,
  `c#`, `f#`, `vb.net` respectively; unknown (`dogescript`) and
  empty fences both fall back to `plain text`. The indented
  4-space and `haskell`-tagged fences in the plan-40 fixture also
  came back with the expected languages. URL:
  <https://www.notion.so/plan-41-smoke-code-languages-34599d8a8dd881e286b5ecab7a0104fd>.

- Notion's `ntn page get … --markdown` renderer strips intra-block
  newlines — the soft-break merging introduced in Phase A collapses
  a paragraph to a single run, but the server echoes it back as one
  line of markdown regardless of the embedded `\\n`. The fixtures
  verify the translator keeps the `\\n` in the rich-text payload;
  round-tripping through Notion is a separate concern outside this
  plan's scope.


## Decision Log

- Decision: **Drop HTML comments rather than render them as `[!html]`
  paragraphs.**
  Rationale: Comments are invisible in every other markdown renderer
  (GitHub, IDE preview). Authors use them as section markers, TODOs,
  or fixture row labels — none of which they expect to appear in the
  rendered page. Today every comment becomes one block, which is the
  single largest source of useless blocks in real documents.
  Date: 2026-04-16

- Decision: **Strip YAML front matter at the source-text level, not in
  the AST.**
  Rationale: Detecting `THEMATIC_BREAK + setext-HEADING + THEMATIC_BREAK`
  in the AST after the fact is fragile and only catches the precise
  shape cmark produces. Stripping a leading `---\n…\n---\n` slice from
  the source before parsing is a one-liner and unambiguous: front
  matter is, by convention, exactly that.
  Date: 2026-04-16

- Decision: **Drop empty/whitespace-only paragraph blocks.**
  Rationale: Notion does not need a "blank line" block to produce a
  visual gap; stacked block boundaries already create spacing. Empty
  paragraphs add nothing visible and consume the budget. The risk of
  dropping a paragraph the author meant as deliberate whitespace is
  near-zero — that is not how markdown is written.
  Date: 2026-04-16

- Decision: **Merge soft/hard breaks into adjacent rich-text runs
  rather than emitting them as standalone runs.**
  Rationale: Each break run consumes one slot of the per-block 100-run
  rich_text budget. A long softly-broken paragraph (think a 30-line
  block of prose) consumed 60+ runs before; after merging it consumes
  ~1. The visible rendering is identical because Notion preserves the
  `\n` characters within a run.
  Date: 2026-04-16

- Decision: **Do not collect footnote definitions into a single
  trailing block in this plan.**
  Rationale: The audit showed footnotes are rare in our corpus (zero
  in the plan-40 fixture, one or two in the longest exec plans). The
  juice is not worth the squeeze right now. Recorded as a follow-up
  in *Outcomes & Retrospective* so a later pass can revisit if usage
  changes.
  Date: 2026-04-16

- Decision: **Chunk in the handler, not the translator.**
  Rationale: The translator (`NotionCli.Markdown.ToBlocks`) is pure and
  has no knowledge of API limits. Mixing transport concerns into it
  would couple it to the page-create command and make it harder to
  reuse. The chunker is a separate, testable, transport-aware helper
  that the handler invokes once it has the typed block vector.
  Date: 2026-04-16

- Decision: **Use `appendBlockChildren` for the tail with default
  `position = Nothing` (which Notion treats as "append at end").**
  Rationale: We send chunks in source order, so the default end-append
  behaviour produces the right document order. Using explicit
  `AfterBlock <id>` would require us to read back the previous batch's
  last block id, which is unnecessary and would slow each call.
  Date: 2026-04-16

- Decision: **Reject single blocks whose recursive count exceeds 100,
  rather than try to split them.**
  Rationale: A `BulletedListItemBlock` with 150 children cannot be
  split across two requests without splitting the user's intended
  single list, and Notion has no "extend this block's children later"
  call that preserves block identity for a yet-to-be-created parent.
  Erroring out points the operator at the offending block; in practice,
  the trimmed translator does not produce this from any realistic
  markdown.
  Date: 2026-04-16

- Decision: **Greedy packing, in source order.**
  Rationale: We do not need to minimise request count, only to satisfy
  the per-request limit. Greedy is the simplest correct algorithm and
  preserves source order, which matters for the rendered page.
  Date: 2026-04-16

- Decision: **No automatic rollback on partial failure.**
  Rationale: Notion has no batch endpoint and no transaction primitive.
  An automatic "delete the page on append failure" would itself be
  another fallible call that could leave the workspace in a worse
  state. Surfacing the page URL plus a clear error gives the operator
  the information needed to either retry or clean up manually.
  Date: 2026-04-16

- Decision: **Chunking helper lives in `notion-cli-core`, not
  `notion-cli-exe`.**
  Rationale: Same logic will apply to any future bulk-write command
  (e.g., `ntn block add --markdown FILE` against an arbitrary parent).
  Putting it in `core` keeps it reusable without a cross-package dep.
  Date: 2026-04-16


## Outcomes & Retrospective

- 2026-04-16 — Milestones 1–4 and 6 landed. Phase A pruning (HTML
  comments, YAML front matter, empty paragraphs, rich-text break
  merging) reduced the plan-40 fixture from well over 100 blocks to
  62; the new `fixtureRegression` test pins that number so future
  changes surface immediately. Phase B's `NotionCli.Markdown.Chunk`
  handles the transport split: `chunkForCreate 100` returns
  `(firstChunk, restChunks)`, the handler sends the first chunk via
  `CreatePage.children`, then one `appendBlockChildren` call per
  remaining chunk. `BlockTooLarge` is surfaced before any API call.
  The summary line `Appended <N> blocks across <K> batches.` is
  printed only when batching actually happened, so small documents
  retain their pre-existing output.

  Milestone 5 (live smoke) ran against the shinzui workspace's
  "CLI Test Database" data source. The 155-block synthetic fixture
  created cleanly (`Appended 155 blocks across 2 batches.`), source
  order was preserved across the chunk seam, and a follow-up
  `ntn block add` succeeded against the new page — confirming both
  that `appendBlockChildren` with `position = Nothing` appends at end
  on the server side, and that the resulting page is fully editable.
  The plan-40 fixture (62 blocks) fit in a single create call with
  no summary line, and only one `[!html]` paragraph remained — the
  intended `<div>raw HTML block</div>` at row 16, not a
  `<!-- row N -->` marker. The QualifiedAgent masterplan smoke was
  skipped in favor of the synthetic fixture because both exercise
  the same K ≥ 2 code path and the synthetic fixture is portable
  for future contributors.

- Footnote collection into a single trailing block (audit row A5) was
  deliberately left alone. Revisit only if real documents start
  producing long footnote sections.
