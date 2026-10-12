---
id: 52
slug: resolve-people-property-emails-and-contain-notion-api-errors
title: "Resolve people-property emails and contain Notion API errors"
kind: exec-plan
created_at: 2026-10-12T20:59:16Z
intention: "intention_01m4ryhzs5e87bxfxt1kynj1da"
provenance:
  created_by:
    model: "gpt-6.1-sol"
    harness: "codex-cli"
    at: 2026-10-12T20:59:16Z
  revisions:
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T21:05:28Z
      mode: "other"
      note: "Filled initial plan after source audit; linked individual Mina intentions and acceptance criteria."
---

# Resolve people-property emails and contain Notion API errors


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


People properties on `page set` and `page create` will accept the workspace members' emails documented by `ntn help pages`, including mixtures of emails and UUIDs. Rejected Notion requests will produce one useful stderr error line and exit 1, without a Haskell exception dump, response headers, or backtrace.

[BUG-1](../bug-reports/1-people-property-values-reject-emails-shown-in-help.md) has intention `intention_01m4ryhzs5e87bxfxt1kynj1da`. [BUG-2](../bug-reports/2-notion-api-errors-escape-as-uncaught-exceptions.md) has intention `intention_01m4ryj9jxeqd9y8wt8dvt49nw`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [ ] M1: Add and test a process-wide NotionError boundary.
- [ ] M2: Resolve people emails for create and set; reject invalid inputs before writes.
- [ ] M3: Validate live behavior, document input/error contracts, and close BUG-1 and BUG-2 separately.

## Surprises & Discoveries


(None recorded during implementation yet.)

## Decision Log


On 2026-10-12, combine BUG-1 and BUG-2 because the reported people-property write reproduces both failures. Keep the error boundary process-wide so other API commands and future commands receive the same behavior. Preserve `page edit`'s existing special exit codes. Resolve emails from one complete, paginated users list per command, fetched lazily only when email input occurs. Do not extend the persistent display-name cache in this change: it contains no emails, and a new cache would introduce stale membership and migration concerns. Accept case-insensitive email matching, trim comma-separated entries, reject empty entries inside nonempty comma lists and non-UUID/non-email values, and reject missing or ambiguous email matches locally.

## Outcomes & Retrospective


(To be filled during implementation. Before completion, summarize acceptance evidence for each report and promote durable decisions into `docs/adr/`.)

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-exe/src/NotionCli/Commands/Page/PropertyParse.hs` currently wraps every people entry in `UUID`; the UUID wrapper itself does not validate. `handleAssignment` and `parseAndResolve` in `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` serve both commands. `notion-cli-exe/src/NotionCli/UserCache.hs` stores only workspace/user-ID/display-name triples. `NotionCli.Cli.mkUserNameResolver` is an ID-to-display-name resolver for printing, not an email-to-ID resolver. `NotionCli.Pagination.fetchAll` already supports paginated `listUsers`.

`notion-cli-exe/src/NotionCli/Error.hs` has `formatNotionError`, which returns `ntn: CODE: MESSAGE` and an optional request ID. Most handlers call Methods directly. `page edit` catches failures locally. [ADR 0002](../adr/0002-page-content-edits-use-exact-match-markdown-updates.md) reserves edit exit 2 for usage problems and 3 for content mismatches; other commands fail with exit 1. In `mori://shinzui/notion-client`, source `src/Notion/V1/Users.hs` models optional person emails, and `src/Notion/V1/Error.hs` defines NotionError with attached response data.

## Plan of Work


### Milestone 1: Catch Notion API rejection at the executable boundary


Expose a small boundary helper from `notion-cli-exe/src/NotionCli/Error.hs` and wrap `runCli` in `notion-cli-exe/app/Main.hs`. Catch only `NotionError`, print `Error: ` followed by `formatNotionError` to stderr, and exit 1. Normalize embedded CR/LF to spaces for one-line output without printing the exception's Show representation. Do not catch ExitCode or asynchronous cancellation, and do not duplicate errors already handled by page edit. Add `notion-cli-exe/test/NotionCli/ErrorTest.hs` with a fabricated error containing distinctive cookie/header strings; capture the streams and assert the exact exit code and sanitized message. Run the common test command; this milestone is accepted when the injected failure never exposes headers and unrelated exceptions still propagate.

### Milestone 2: Resolve people entries before encoding properties


Add `notion-cli-exe/src/NotionCli/Commands/Page/PeopleResolve.hs` with pure entry classification and matching plus a lazy per-command directory loader. Use `listUsers methods (Just 100)` with `fetchAll`, not a single cursor page. Exclude bots and person entries without visible emails from email matches; preserve explicitly supplied valid UUIDs without loading users. Add a strict pure UUID normalizer to `notion-cli-core/src/NotionCli/Url.hs`: accept exactly 32 hexadecimal digits or the 36-character 8-4-4-4-12 form and normalize case. Url currently only extracts IDs from URLs; Alias/Resolve.hs's looksLikeUUID is a heuristic that does not validate hyphen positions. Do not use it as strict validation. Return errors naming the property and offending input, including ambiguous matches.

Thread the loader through `handleAssignment` and `parseAndResolve` in Page/Handler.hs. For PeopleSchema, return `peopleValue resolvedIds` directly, including an empty list for clearing; use `parsePropertyValue` for the other schema types; keep relations on their existing alias resolution path. Resolve all property assignments before uploads and before create/update writes. Unit-test mixed input, whitespace, case folding, unknown email, duplicate email directory entries, absent email, bots, malformed UUID, empty entries, and a match appearing on the second cursor page. Test that UUID-only input performs no user-list request and that two people properties share one directory fetch. Run the common tests; accepted behavior is correct request UUIDs and zero writes for invalid input.

### Milestone 3: Exercise both commands and update documentation


Update `notion-cli-exe/help/pages.md`, `notion-cli-exe/help/users.md`, and `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` with the email/UUID behavior, visibility limitations, and local errors. Run the live commands below on a scratch people property. Also provoke a genuine Notion rejection with a stub or disposable fixture that bypasses the newly added local validation, since `not-a-uuid` should now fail locally. Record independent closure evidence for each bug and preserve the edit exit contract.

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

```bash
ntn page set SCRATCH_ROW --prop 'Stakeholders=KNOWN_MEMBER_EMAIL,KNOWN_MEMBER_UUID'
ntn page create --data-source SCRATCH_DS --title 'People resolution probe' --prop 'Stakeholders=KNOWN_MEMBER_EMAIL'
ntn page props SCRATCH_ROW
ntn page set SCRATCH_ROW --prop 'Stakeholders=missing@example.invalid'
```

The successful commands assign the known users. The last command exits 1 with one local error and leaves the row unchanged. In a fake Methods/API fixture, trigger validation_error from retrieval and update and expect one `Error: ntn: validation_error: ...` line.

## Validation and Acceptance


BUG-1 is accepted when both create and set encode the same member UUIDs for email and UUID inputs, paginate users completely, and make no writes for missing/ambiguous/invalid entries. An entirely empty or whitespace-only people value clears the property by sending people: []; reject empty elements in a nonempty comma list. Test clearing on set and the empty assignment on create explicitly. BUG-2 is accepted when an uncaught NotionError from any command becomes exactly one stderr line and exit 1; stdout contains no success message for the failing operation. Assert that injected set-cookie, all response header markers, `Uncaught exception`, and `HasCallStack` are absent. Existing page-edit mismatch and usage tests still produce exits 3 and 2. Existing relation assignments and people UUID usage remain supported.

At completion, add evidence to this plan and update the linked report's status and resolution only after its acceptance succeeds. Maintain its bundle log and run the report checks shown in the planning index. Keep implementation progress separate from this planning session.

## Idempotence and Recovery


Unit tests are repeatable and need no credentials. Live property writes replace values; capture the scratch row's original people list and restore it afterward. Create probes produce new pages, so record each created ID and trash it through the existing block-delete command after verification. Failed create/set preflight must create no page and upload no file. The boundary formats errors; it must never automatically retry a mutation.

## Interfaces and Dependencies


Add pure `resolvePeopleEntries :: Vector UserObject -> Text -> Either Text [UUID]` and a loader whose callback returns `IO (Vector UserObject)`, memoized for a single invocation. Add `withNotionErrorBoundary :: IO () -> IO ()` in Error.hs. Export `normalizeUUID :: Text -> Either Text Text` from Url.hs with strict digit/hyphen checks. Continue using `peopleValue` for request encoding. Use the released `mori://shinzui/notion-client/packages/notion-client` APIs; no dependency version change or SQLite schema change is needed.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.
