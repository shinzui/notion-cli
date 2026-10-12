---
id: 57
slug: complete-markdown-mentions-inline-block-text-and-soft-break-handling
title: "Complete Markdown mentions inline block text and soft-break handling"
kind: exec-plan
created_at: 2026-10-12T20:59:17Z
intention: "intention_01m4ryjs06ez9r9rk050edhvh9"
provenance:
  created_by:
    model: "gpt-6.1-sol"
    harness: "codex-cli"
    at: 2026-10-12T20:59:17Z
  revisions:
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T21:05:29Z
      mode: "other"
      note: "Filled initial plan after source audit; linked individual Mina intentions and acceptance criteria."
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T23:23:18Z
      mode: "implement"
      note: "Implement mention parsing, shared block Markdown, and live acceptance."
---

# Complete Markdown mentions inline block text and soft-break handling


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


A Markdown file used by page create will support real Notion user/page mentions and join wrapped paragraph lines with spaces while preserving explicit hard breaks. `block add --markdown` and `block update --markdown` will accept inline formatting. Existing comment Markdown support remains available and is verified for the same documented syntax.

[IR-7](../improvement-requests/support-mentions-in-markdown-sent-to-page-create.md) has intention `intention_01m4ryjs06ez9r9rk050edhvh9`. [IR-8](../improvement-requests/accept-inline-markdown-in-block-and-comment-text.md) has intention `intention_01m4ryjtzre74bgqnf7m98thdj`. [IR-9](../improvement-requests/join-soft-line-breaks-with-a-space.md) has intention `intention_01m4ryjx55erh9kh9ynhs6p07f`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-12 23:28 UTC) M1: Added strict mention recognition and soft-break normalization; regressions failed in six cases against the original implementation.
- [x] (2026-10-12 23:28 UTC) M1 validation: parser regressions and existing chunking/fixture tests pass.
- [x] (2026-10-12 23:28 UTC) M2: Shared inline parser, opt-in block add/update, pure payload tests and unsupported-mode checks implemented; build and all 297 tests pass.
- [x] (2026-10-12 23:30 UTC) M3: Existing server comment parser passed live formatting/mention/reply checks; plain/verbatim payload regressions pass. No comment encoder changes needed.
- [x] (2026-10-12 23:30 UTC) M4 implementation: Updated help/README/assistant and plan 40, recorded ADR 0007, passed live acceptance and scratch cleanup, and closed each request with its own evidence.
- [x] (2026-10-12 23:32 UTC) M4 final validation: Both Nix targets, packaged help, Cabal build, 297 tests, report/profile/log checks, formatting and whitespace checks passed.

## Surprises & Discoveries


The live Notion API normalizes https://example.com to https://example.com/; acceptance compares normalized URLs. Existing comment CLI JSON exposes flattened text without rich_text, so live acceptance reads authoritative comment rich text from GET /v1/comments using the same configured integration. No comment encoder change is needed.

cmark emits HTML_BLOCK for a standalone custom mention tag. Reparse a block only when its initial tag is a valid supported mention; unrelated HTML retains the existing literal fallback. The initial regression suite failed 6 of 50 tests against HEAD, including typed user/page mentions and space-separated wrapping.

## Decision Log


On 2026-10-12, extract pure block request builders into `notion-cli-exe/src/NotionCli/Commands/Block/Request.hs` so payload acceptance is tested independently of IO handlers. Reject unsupported Markdown add types before any file upload.

On 2026-10-12, combine IR-7/IR-8/IR-9 because they share the inline rich-text translator. IR-8 is partly delivered: Comment/Parser.hs already accepts --markdown and Comment/Request.hs sends CommentMarkdown to Notion. Preserve that server-side path instead of replacing it with a new local comment encoder. Add missing block support and verify comments live; only change the comment path if a requested construct demonstrably fails. Change default SOFTBREAK to a single space and keep LINEBREAK as newline; no preserve-line-breaks option is required by the request. Well-formed supported mention tags become mentions; malformed tags and unrelated HTML retain literal text. Inline block parsing accepts one paragraph only and refuses multiline block structures, lists, headings, or fences rather than silently discarding them.

## Outcomes & Retrospective


IR-7 passed real page-create user/page mentions with matching IDs and literal-fallback fixtures. IR-8 passed local typed payload tests and live block add/update, comments and replies containing bold, italic, code, links and both mentions; plain mode remained literal. IR-9 passed wrapped paragraphs and both hard-break forms locally and live. The suite passed 297 tests. Durable shared-parser and server-comment boundaries are recorded in [ADR 0007](../adr/0007-share-inline-markdown-for-page-and-block-text.md). Both Nix targets and packaged help passed; report/profile/log, format and whitespace checks passed. No acceptance work remains.

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-core/src/NotionCli/Markdown/ToBlocks.hs` exports markdownToBlocks. Its internal inlineNode recognizes validated mention HTML_INLINE nodes and retains literal fallback for other tags. SOFTBREAK maps to space and LINEBREAK to newline; plainTextNode uses the same break behavior. inlineNodes merges compatible text runs. Do not merge a mention with a text run or another mention. Page-create chunking in Markdown/Chunk.hs and its tests cap request sizes.

`notion-cli-exe/src/NotionCli/Commands/Block/Types.hs`, Parser.hs, and Handler.hs hold block add/update. `notion-cli-exe/src/NotionCli/Commands/Block/Request.hs` now owns the pure buildBlockContent/updateBlockContent/requireNewRichText builders, selected by markdownInput. Handler.hs checks unsupported Markdown types before uploads. Comments already have markdownInput, buildCommentRequest, and request-key tests in `notion-cli-exe/test/NotionCli/Commands/CommentTest.hs`. `docs/plans/40-page-create-markdown-limitations.md` originally excluded mentions and chose newline soft breaks; a dated revision now records this plan superseding those decisions without changing its historical completed evidence.

[ADR 0002](../adr/0002-page-content-edits-use-exact-match-markdown-updates.md) favors page edit for targeted changes that detect stale content. Formatting preservation in block update does not add stale-content detection: it still replaces whole block text. `mori://shinzui/cmark-gfm-hs`, source `CMarkGFM.hsc`, supplies commonmarkToNode, HTML_INLINE and SOFTBREAK. `mori://shinzui/notion-client`, source `src/Notion/V1/RichText.hs`, supplies MentionContentWrapper, UserMention and PageMention. Find both dependency projects with Mori before using their APIs; no new parser library is needed.

## Plan of Work


### Milestone 1: Parse mentions and normalize paragraph wrapping


In ToBlocks.hs, recognize exactly the requested self-closing `<mention-user url="user://UUID"/>` and `<mention-page url="PAGE_URL_OR_ID"/>` HTML_INLINE forms. Accept normal attribute whitespace and quoted values; reject extra/duplicate attributes, missing/invalid UUIDs, unsupported user URL schemes, nonself-closing tags, and other tag names by returning their literal input. Use `looksLikeNotionUrl` and `extractIdFromUrl` from `notion-cli-core/src/NotionCli/Url.hs` for page URLs. Add or reuse a strict pure UUID normalizer in that module for raw page/user IDs: exactly 32 hexadecimal digits or 8-4-4-4-12 with correctly placed hyphens. Plan 52 also introduces this helper; accommodate it if already implemented. Parse user:// only as a valid UUID. Construct a rich text run with type mention and the proper typed user/page payload, current annotations, and no fabricated href. Do not perform user lookup or network calls.

Map SOFTBREAK to one space and retain LINEBREAK as newline. Preserve code-block contents and inline-code literals. Extend `notion-cli-exe/test/NotionCli/Markdown/ToBlocksTest.hs` for valid user/page tags, compact IDs/URLs, adjacent text, bold/italic surroundings, invalid literal tags, escaped tags, tags inside inline/fenced code, soft breaks, both hard-break spellings, and wrapped list/table/quote text. Include a fixture with many wrapped lines to ensure merging still respects existing rich-text limits. Run common tests; acceptance is real mention request JSON and normalized wrapped paragraphs without changed hard breaks.

### Milestone 2: Share inline translation with block commands


Export `markdownToRichText :: Text -> Either Text (Vector RichText)` from ToBlocks.hs, parsing with the same extensions and annotation traversal as markdownToBlocks. Accept empty input as an empty vector for the helper, but retain each command's existing required-text checks. For nonempty input, require exactly one paragraph; a soft/hard break inside that paragraph is allowed. Reject full block syntax with a clear 'inline Markdown only' error. Preserve unknown inline HTML literal fallback.

Add markdownInput Bool to BlockAddOpts and BlockUpdateOpts and parse --markdown. Refactor buildBlockContent/updateBlockContent to accept the selected rich-text builder instead of unconditionally using mkRichText. Apply it only to text-bearing blocks: paragraph, headings, list items, todo, toggle, quote, and callout. For code, equation, media, bookmark, divider, or other nontext content, reject --markdown locally rather than reinterpret code, URLs or math. Keep captions plain in this scope. Preserve checked/language/placement options and updating todo without replacement text.

Add `notion-cli-exe/test/NotionCli/Commands/Block/MarkdownTest.hs` covering formatted add/update and unsupported modes. Plain mode must produce the same literal payloads as before. Run common tests; acceptance is typed links/code/bold/italic/mentions in new blocks and updates.

### Milestone 3: Check the already-shipped comment path


Run CommentTest.hs unchanged and add any missing tests for its plain/Markdown choice and replies. Use comment add --markdown against a scratch page with links, code, bold, italic and mention tags; retrieve the comment rich text to verify server output. If it already satisfies IR-8, record evidence and keep CommentMarkdown as-is. If a specific requested construct fails, implement the smallest correction with a recorded design decision and preserve plain mode and reply targeting. Do not claim local mention-parser work automatically proves server comment semantics. Run common tests; acceptance covers all IR-8 commands, not only blocks.

### Milestone 4: Publish clear syntax and acceptance evidence


Update `notion-cli-exe/help/pages.md`, `notion-cli-exe/help/databases.md` if its examples describe multiline page creation, README's relevant examples, and the assistant prompt. Explain --markdown opt-in for block text, existing comments, mention tag syntax, literal fallback, and soft versus hard breaks. Append a dated superseding decision to plan 40 and record its provenance with the skill script. Preserve the page-edit recommendation for concurrent edits from ADR 0002. Complete each source request only after its own criteria pass; consider an ADR for the shared inline Markdown contract.

## Concrete Steps


Run all commands from the repository root:

```bash
cd /Users/shinzui/Keikaku/bokuno/notion-cli
nix develop -c cabal build all
nix develop -c cabal test notion-cli-test --test-show-details=direct
nix fmt
git diff --check
```

Build and test commands must exit zero, and the test runner must report all tests passing. Add regression tests before fixing the relevant behavior and record the failing-then-passing evidence. The formatting and whitespace checks must succeed. If new source files are not yet tracked, add only those intended files before the final Nix checks, since Nix excludes untracked files:

```bash
nix build .#notion-cli-exe -L
nix build .#checks.aarch64-darwin.notion-cli-test -L
```

The last check name targets this checkout's macOS architecture; use the corresponding exposed system on another host. For the live commands below, `ntn` means the newly built executable (`cabal run ntn --` inside `nix develop` also works). Choose an explicitly configured workspace with `ntn -w WORKSPACE` and disposable resources accessible to its integration. Replace uppercase fixture identifiers before running. Record outputs, exit statuses, and resource IDs without recording tokens or response headers.

Prepare `/tmp/ntn-markdown-probe.md` with a paragraph wrapped over two source lines, separate examples of trailing backslash/two-space hard breaks, and these tags using real fixture IDs:

```markdown
**Owner** <mention-user url="user://KNOWN_USER_UUID"/> and
[context](https://example.com) <mention-page url="KNOWN_PAGE_URL"/>.
```

Run:

```bash
ntn page create --page SCRATCH_PARENT --title 'Markdown probe' --markdown /tmp/ntn-markdown-probe.md
ntn block children CREATED_PAGE_ID --json
ntn block add CREATED_PAGE_ID --type paragraph --markdown '**bold** and *italic* with [link](https://example.com)'
ntn block update CREATED_BLOCK_ID --markdown 'Updated with `code` and **bold**'
ntn comment add CREATED_PAGE_ID --markdown '**bold** and *italic* with [link](https://example.com)'
ntn comment list CREATED_PAGE_ID --json
```

Use the created IDs reported by each command. Run equivalent plain block/comment commands without --markdown to confirm punctuation remains literal.

## Validation and Acceptance


IR-7 AC-1 passes when page-create blocks contain mention runs whose payload IDs equal the supplied user/page IDs; AC-2 requires literal output for every malformed or unrelated tag fixture. IR-8 AC-1 requires links, code, bold and italic in both block add/update and comment output with --markdown; include mention tags where supported and record any server limitation explicitly rather than marking the request complete with unmet criteria. AC-2 requires byte-equivalent plain request shapes. IR-9 AC-1 requires wrapped lines to yield a single paragraph whose plain text uses spaces; AC-2 requires both explicit hard-break forms to preserve newline. AC-3 is conditional and inapplicable because this plan does not add a preserve option. Code literals and unrelated Markdown constructs keep their prior behavior. Existing chunking and long-document parser tests pass.

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in the planning index. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


Parser fixtures are read-only and repeatable. Live page/block/comment creates are additive, so record IDs and inspect before retrying interrupted writes. Block update replaces the whole text: save its original content and perform tests only on scratch blocks. Clean up via the existing block-delete command or Notion UI. Comments can be cleaned by trashing the disposable parent. If cmark represents a tag as HTML_BLOCK instead of HTML_INLINE at paragraph boundaries, add focused fixtures and handle only supported tag forms while keeping other HTML literal; record that discovery here.

## Interfaces and Dependencies


Export `markdownToRichText :: Text -> Either Text (Vector RichText)` alongside markdownToBlocks from ToBlocks.hs. Use typed MentionContent from the current released Notion client, validating exact UserValue construction against its source. `notion-cli-exe/src/NotionCli/Commands/Block/Request.hs` exports pure buildBlockContent and updateBlockContent builders with a leading Bool selecting Markdown or literal text. The handler passes markdownInput and validates unsupported add types before uploads. Keep `buildCommentRequest :: Parent -> Maybe Text -> Bool -> Text -> CreateComment` and its CommentMarkdown branch unless live acceptance proves a gap. No dependency bound or pin change is planned.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Implemented mention and break parsing, added regressions, and began the shared inline block integration. Final parser/block validation and live acceptance remain pending.

Revision note (2026-10-12): Completed parser/block validation and documented the shared contract in ADR 0007. Added plain reply/verbatim comment tests; live comment assertions and final Nix checks remain.

Live acceptance (2026-10-12): workspace `shinzui`, scratch page `3f799d8a-8dd8-81ef-98f0-dc4efd436c47` under `test-page`. Page creation returned user `e62befc8-9da3-492f-8d4b-7c2ee2684cfb` and page `33d99d8a-8dd8-80c7-bc39-ef38d1739054` mention payloads. Wrapped text was `wrapped one wrapped two`; trailing-backslash and two-space examples retained newline. Block add/update and comment/reply rich text had bold, italic, code, links and both mention types. Plain block add/update and comment text matched the input literally. Comment acceptance used authenticated GET /v1/comments, because existing CLI --json exposes flattened text. The comment/reply IDs are recorded in the source requests. Every command and assertion exited zero. Scratch page deletion exited zero; all probe resources were confined to that page. All acceptance is complete; do not recreate the fixture.

Revision note (2026-10-12): Passed independent live acceptance for all three requests, kept the server comment path, documented the syntax and durable contract, closed reports, and trashed the fixture. Final packaging validation is running.

Final validation (2026-10-12 23:32 UTC): `nix develop -c cabal build all`, `nix develop -c cabal test notion-cli-test --test-show-details=direct`, `nix build .#notion-cli-exe -L`, and `nix build .#checks.aarch64-darwin.notion-cli-test -L` exited zero. Cabal and Nix each reported all 297 tests passing. The new parser regression suite failed 6 of 50 tests against the original implementation before passing with the new parser. `nix fmt`, `git diff --check`, and both profile/log-enforced report checks from `docs/plans/report-triage-2026-10-12.md` passed (3 bug concepts, 9 improvement concepts). Packaged `block add --help`, `block update --help`, and `help pages` exited zero and showed --markdown, mention syntax and line-break behavior. Database help has no multiline page-create examples requiring changes.

```text
All 297 tests passed (Cabal: 0.12s; Nix: 0.47s)
All live assertions passed
cleanup exit 0
OK: 3 concepts (okf_version 0.2)
OK: 9 concepts (okf_version 0.2)
```

Revision note (2026-10-12): Completed all four milestones and final packaging validation. Reviewed Decision Log, Surprises & Discoveries and Outcomes & Retrospective; ADR 0007 holds the durable shared-inline contract and preserves ADR 0002's recommendation for concurrent edits. IR-7, IR-8 and IR-9 each passed their acceptance and are completed. No dependency bounds or pins changed.
