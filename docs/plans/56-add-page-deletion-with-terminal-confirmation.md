---
id: 56
slug: add-page-deletion-with-terminal-confirmation
title: "Add page deletion with terminal confirmation"
kind: exec-plan
created_at: 2026-10-12T20:59:17Z
intention: "intention_01m4ryjk38e3tbt0hkgcqnrgp0"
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
      at: 2026-10-13T00:05:31Z
      mode: "implement"
      note: "Implement terminal confirmation, page trashing, and acceptance probes."
---

# Add page deletion with terminal confirmation


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


`ntn page delete PAGE_ID_OR_ALIAS` will move a page or database row to the Notion trash and print its title and ID. Interactive use requires confirmation; scripts must supply --yes.

[IR-6](../improvement-requests/add-a-page-delete-command.md) has intention `intention_01m4ryjk38e3tbt0hkgcqnrgp0`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/56-add-page-deletion-with-terminal-confirmation.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-13 00:15 UTC) M1: Added required page-delete parsing, pure confirmation policy, handle-based prompts, and cancellation/refusal tests.
- [x] (2026-10-13 00:15 UTC) M2: Resolved IDs/URLs/page aliases, retrieved once, built an in_trash-only update, and verified no-op/error/no-write behavior. Cabal build and all 379 tests passed.
- [x] (2026-10-13 00:15 UTC) M3 terminal probes: Live nonterminal refusal, terminal no/blank/EOF cancellation, terminal YES trashing, alias no-op, and datasource query omission passed.
- [ ] M3: Verify interactive/noninteractive behavior and trash restoration, document, and close IR-6.

## Surprises & Discoveries


The initial parser regressions failed before implementation: 2 out of 367 tests failed. After implementation, all 379 tests passed. The URL resolver returns compact UUIDs for share URLs, while retrieval returns the canonical hyphenated ID; tests compare resolver IDs without hyphens and require canonical retrieved IDs for prompt, mutation and output. The shared API error boundary from plan 52 has shipped; [ADR 0005](../adr/0005-contain-notion-errors-at-the-executable-boundary.md) governs this command's API failures.

## Decision Log


On 2026-10-12, use the page update endpoint with in_trash true, rather than making page delete an alias of block delete. Require an explicit page argument and support page IDs, aliases, and share URLs through the existing resolver; avoid an implicit FZF selection for a destructive operation. Ask for confirmation only on a terminal, accept y/yes case-insensitively, and treat blank, no, EOF, or other answers as cancellation without a mutation. Without --yes on nonterminal stdin, print an error and exit 1. Cancellation exits zero with a cancellation message. An already-trashed page returns an explicit no-op success.

On 2026-10-13, reject nonterminal use without --yes before resolution or retrieval, including already-trashed pages, so the required terminal policy is uniform and refused invocations perform no network call. Use the retrieved canonical page ID for mutation and output. Propagate NotionError to the shipped executable boundary; only EOF is treated as cancellation by the confirmation helper, and other input failures propagate before mutation.

## Outcomes & Retrospective


(To be filled during implementation. Before completion, summarize acceptance evidence for each report and promote durable decisions into `docs/adr/`.)

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`, Parser.hs, and Handler.hs define page subcommands; none includes delete. `notion-cli-core/src/NotionCli/Alias/Resolve.hs` resolves IDs/aliases/URLs with allowed resource types. Page/Print.hs's extractTitle can obtain a retrieved page title. `mori://shinzui/notion-client`, source `src/Notion/V1/Pages.hs`, supplies mkUpdatePage and optional inTrash on UpdatePage; `updatePage` returns PageObject. Existing `block delete` lacks the requested confirmation policy and does not replace this command's contract. No additional relevant local ADR was found beyond the dependency policy.

## Plan of Work


### Milestone 1: Add a testable confirmation contract


Add PageDelete and PageDeleteOpts with required pageId and yes fields; parse `page delete PAGE_ID_OR_ALIAS [--yes]` in Page/Parser.hs. Add `notion-cli-exe/src/NotionCli/Commands/Page/Delete.hs` with a pure confirmation decision and an I/O wrapper taking terminal status and input/output handles. Use System.IO.hIsTerminalDevice stdin. The prompt names the retrieved title and canonical ID and goes to stderr, then flushes before reading. A nonterminal without --yes is refused; --yes never reads stdin. Keep this helper explicit so tests can prove behavior without an actual terminal.

Extend Page/ParserTest.hs and add DeleteTest.hs. Test yes/no/blank/EOF, terminal/nonterminal, and --yes. Use a fake update callback to assert that every declined/refused path makes zero writes. Run common tests; this milestone passes when parsing and policy satisfy IR-6 AC-2.

### Milestone 2: Trash the resolved page


Resolve the supplied input using resolveIdOrAlias with PageResource, retrievePage once for title/current trash state, and handle the already-trashed no-op. After approval, call `updatePage` with `mkUpdatePage Map.empty` setting only `inTrash = Just True`. Do not alter properties, content, or aliases, and do not delete child blocks separately. Print `Trashed page: TITLE (ID)` only after successful update; include URL if useful without changing the required title/ID result.

Test the exact serialized request has in_trash true, no title/content replacement, and no unexpected changed property. Test raw ID, URL and alias resolution, API failures, and already-trashed behavior. Error handling should use the boundary described in plan 52 when it has shipped; this plan remains independently implementable by handling NotionError locally with Error.formatNotionError until then. Run common build/tests.

### Milestone 3: Verify trash and restore, then document


Create a scratch database row. Run the terminal prompt and decline first, then repeat and confirm. In a separate probe use --yes with stdin redirected. Confirm deletion removes the row from ordinary datasource queries and that restoring it in Notion returns it with its content intact. Update `notion-cli-exe/help/pages.md`, README's page command overview, and the embedded assistant catalog. Explain that deletion is trashing, not permanent erasure, and retain aliases so restoring a page preserves their use.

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

Replace SCRATCH_ROW with a row created only for this test:

```bash
ntn page delete SCRATCH_ROW < /dev/null
ntn page delete SCRATCH_ROW
ntn page delete SCRATCH_ROW --yes < /dev/null
ntn datasource query SCRATCH_DS --json
ntn page delete --help
```

The first exits 1 with an instruction to pass --yes and leaves the row untouched. In the second, answer no first and verify no change, then repeat and answer yes. Use a separate restored or new row for the --yes test. Successful output contains its title and ID, and normal queries omit it. Restore the page through Notion's trash UI and re-query.

## Validation and Acceptance


IR-6 AC-1 passes when both a UUID and an alias target the intended page, the page is in_trash after success, normal data-source queries omit its row, and Notion restoration recovers the same page/content. AC-2 passes for terminal approval, terminal decline, nonterminal refusal, EOF, and nonterminal --yes. Failures must not print a successful trash message. --yes must work without reading stdin. Assert already-trashed handling is repeatable and aliases remain available after restoration.

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in the planning index. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


The mutation is reversible via Notion's trash UI. Use only disposable pages for live checks. Record the canonical ID and original title/content before trashing. A successful delete can be repeated as a no-op; after a network failure, retrieve state before retrying. Cancel/refusal sends no mutation. Do not add automatic permanent deletion or remove aliases as cleanup.

## Interfaces and Dependencies


Add `PageDeleteOpts {pageId :: Text, yes :: Bool}` and PageDelete in Page/Types.hs; the Delete module exposes the confirmation helper and request builder for tests. Use `hIsTerminalDevice`, `retrievePage`, `updatePage`, `mkUpdatePage`, and existing alias resolution. No new dependency or schema migration is required.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.
