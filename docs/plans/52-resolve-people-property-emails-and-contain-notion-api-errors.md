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
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-12T22:36:43Z
      mode: "implement"
      note: "Implement process boundary and command-local people resolution with regression and live validation."
---

# Resolve people-property emails and contain Notion API errors


This ExecPlan is a living document. Keep Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective current during implementation.

## Purpose / Big Picture


People properties on `page set` and `page create` will accept the workspace members' emails documented by `ntn help pages`, including mixtures of emails and UUIDs. Rejected Notion requests will produce one useful stderr error line and exit 1, without a Haskell exception dump, response headers, or backtrace.

[BUG-1](../bug-reports/1-people-property-values-reject-emails-shown-in-help.md) has intention `intention_01m4ryhzs5e87bxfxt1kynj1da`. [BUG-2](../bug-reports/2-notion-api-errors-escape-as-uncaught-exceptions.md) has intention `intention_01m4ryj9jxeqd9y8wt8dvt49nw`. The first intention is the primary frontmatter intention. In a combined plan, retain the other intentions here and include an `Intention:` trailer for every report a commit advances, together with an `ExecPlan: docs/plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md` trailer. Complete each report only when its own acceptance passes.

## Progress


- [x] (2026-10-12 22:44 UTC) Added process regression probes and reproduced both bugs with the pre-fix executable.
- [x] (2026-10-12 22:46 UTC) M1: Added the process-wide NotionError boundary; all four process probes passed, with the full 268-test suite passing.
- [x] (2026-10-12 22:44 UTC) Implemented strict input classification, complete users loading, memoization, and create/set preflight; added pure and HTTP regression fixtures.
- [x] (2026-10-12 22:46 UTC) M2: All pure classification, matching, lazy-fetch, and pagination regressions passed in the 268-test suite.
- [x] (2026-10-12 22:49 UTC) M2: All 25 executable HTTP scenarios passed, including create/set request UUIDs, two-page listing, one load across properties, clearing, zero mutations/uploads for invalid input, relation append, and edit exit codes.
- [x] (2026-10-12 22:44 UTC) Updated help and agent input/error contracts and distilled durable decisions into ADRs 0004 and 0005.
- [x] (2026-10-12 22:49 UTC) Built all Cabal components and both required Nix targets; the Nix check also passed all 268 tests. Formatting and whitespace checks passed.
- [x] (2026-10-12 22:50 UTC) M3: Live create/set, clearing, local rejection/no-change, genuine API rejection, edit exit contracts, restoration, and cleanup passed.
- [x] (2026-10-12 22:51 UTC) M3: Closed BUG-1 and BUG-2 as fixed/unreleased with independent evidence, added separate bundle log entries, and passed both profile/log-enforced report checks.

## Surprises & Discoveries


On 2026-10-12, the installed executable reproduced BUG-1 against `scripts/test-people-cli.py`: it sent `ALICE@EXAMPLE.COM` as a people ID with no users request. A live rejected update on the disposable row `3f799d8a-8dd8-814c-9bdf-ce3ef330c209` exited 1 with seven stderr lines, an uncaught exception marker, and a set-cookie header (values deliberately not recorded). The scratch database is `0799a885-a11b-4258-a9cf-a6c2a8af1f03`, with data source `ff0d0870-7db5-48b3-9f70-3c8dfdd90768`, under the existing integration test page in workspace `shinzui`. Its original row properties were restored, and it and its probe pages were trashed after validation.

The M1 regression initially reported `1 out of 4 tests failed`: the expected one-line error was instead the fabricated NotionError record, including all dummy response markers and `HasCallStack`. Explicit exit, unrelated IO exception, and asynchronous cancellation probes passed before the boundary was added.

Two overlapping Cabal builds caused temporary-file rename failures. Both runs were interrupted and subsequent Cabal commands are sequential; this is build-directory contention, not a source failure. The live absence check must filter search results by exact title: Notion search also returns partial title matches, so an empty search-result array is not a valid assertion for a failed create.

## Decision Log


On 2026-10-12, combine BUG-1 and BUG-2 because the reported people-property write reproduces both failures. Keep the error boundary process-wide so other API commands and future commands receive the same behavior. Preserve `page edit`'s existing special exit codes. Resolve emails from one complete, paginated users list per command, fetched lazily only when email input occurs. Do not extend the persistent display-name cache in this change: it contains no emails, and a new cache would introduce stale membership and migration concerns. Accept case-insensitive email matching, trim comma-separated entries, reject empty entries inside nonempty comma lists and non-UUID/non-email values, and reject missing or ambiguous email matches locally.

On 2026-10-12, normalize CR/LF inside `formatNotionError` itself, so local callers such as page edit also receive sanitized code/message/request-ID fields. The boundary still catches only NotionError; no exit or cancellation handling is broadened. Keep the pure parser strict as well as the command preflight, and add a local HTTP regression fixture to verify the actual executable and transport without credentials.

## Outcomes & Retrospective


All three milestones are complete. Commit `cc0f871` delivers strict people input resolution for both create and set, with a command-local, lazy, complete users directory and preflight before writes/uploads. It also delivers a typed executable error boundary, sanitized formatting, regression fixtures, help changes, and ADRs 0004 and 0005. BUG-1 and BUG-2 are separately fixed on the current default branch (`fixedVersion: unreleased`) with their own resolution evidence and bundle log entries.

BUG-1 acceptance passed with mixed email/UUID assignments, case/space handling, missing and ambiguous matches, bots/hidden emails, strict UUID forms, clearing and empty creation, second-page matches, zero writes/uploads for invalid entries, and one directory load across two properties. The credential-free HTTP fixture exercises the actual executable and passed all 25 scenarios. Live tests in workspace `shinzui` assigned the known visible person UUID `e62befc8-9da3-492f-8d4b-7c2ee2684cfb` on email create and mixed-input set. The final scratch database was `0a81cdc5-0119-422e-b8fb-f60cea405268`, data source `43d497d2-7536-40ae-a979-7fcf078978b5`, and baseline row `3f799d8a-8dd8-81ea-bbb2-fdeec3b2e53f`. The email probe page `3f799d8a-8dd8-8194-83ed-c3fbe8c523f1` contained that member; empty probe `3f799d8a-8dd8-8115-a5f1-d70c3f5bec3f` contained no people. Missing-email, malformed-ID, and empty-element sets exited 1 and left the row unchanged; missing-email creation produced no exact-title match. The original people lists were restored before every disposable page/database was trashed. The earlier scratch fixture listed in Surprises & Discoveries was also restored and trashed.

BUG-2 acceptance passed first as a failing process regression and then as four passing probes. The probes excluded fabricated cookie, header, body, uncaught-exception, and backtrace markers while preserving explicit exits, unrelated errors, and cancellation. HTTP and live retrieval/update rejections produced one stderr line, exit 1, and no success output. A genuine invalid-user update returned `validation_error` with request ID `ab537b98-4240-4e44-8fad-ef391a7af1ee`; a missing-page retrieval returned `object_not_found` with request ID `d6c7e353-e1bb-4d89-849a-4cd77d26f539`. Both omitted response metadata. Page edit retained exits 2 for usage and 3 for unmatched content in HTTP and live probes, without duplicate API error reports.

The final validation evidence is:

```text
nix develop -c cabal build all: exit 0
nix develop -c cabal test notion-cli-test --test-show-details=direct:
  All 268 tests passed (0.12s)
python3 scripts/test-people-cli.py <newly built executable>:
  All 25 CLI fixture scenarios passed (no credentials).
nix build .#notion-cli-exe .#checks.aarch64-darwin.notion-cli-test -L --no-link:
  exit 0; Nix test check: All 268 tests passed (0.19s)
nix fmt: exit 0; final run formatted 0 files (0 changed)
okf validate docs/bug-reports --profile mori/bug-reports-profile.dhall --profile-enforce --log-enforce:
  OK: 3 concepts (okf_version 0.2)
okf validate docs/improvement-requests --profile mori/improvement-requests-profile.dhall --profile-enforce --log-enforce:
  OK: 9 concepts (okf_version 0.2)
git diff --check: exit 0
```

No implementation or acceptance work remains. The fix is unreleased; no dependency or persistent cache schema change was necessary. Existing compiler warnings in unrelated modules and pre-existing missing home-module declarations remain outside this change. The main lesson is to validate users before invoking the request encoder, and to put the default typed API-error policy at the executable boundary while preserving command-owned exits.

## Context and Orientation


This is a Haskell command-line application. `notion-cli-core/` contains shared parsing and configuration; `notion-cli-exe/` contains the `ntn` executable and commands. `notion-cli-exe/app/Main.hs` calls `NotionCli.Cli.runCli`. Tests use Tasty, the test runner registered in `notion-cli-exe/test/Spec.hs`; new test modules must also be registered in `notion-cli-exe/notion-cli-exe.cabal`.

[ADR 0001](../adr/0001-resolve-released-notion-client-packages-from-hackage.md) requires published Notion client packages from Hackage, compatible Cabal bounds, and exact Nix versions/hashes. On 2026-10-12, Hackage preferred-version metadata and upstream Git tags both showed `notion-client-0.8.0.0` and `notion-client-effectful-0.2.0.0`. These match `nix/haskell-overlay.nix`. Find dependency source with `mori registry search notion-client`, `mori registry show shinzui/notion-client --full`, and `mori registry docs shinzui/notion-client`; read the returned source location. Never inspect `/nix/store`. Dependency references below identify canonical projects; a project-relative source path following a project URI is a source location whose artifact-level URI is pending.

`notion-cli-exe/src/NotionCli/Commands/Page/PropertyParse.hs` previously wrapped every people entry in `UUID` without validation. It now uses strict resolution with an empty directory for its pure people branch. `handleAssignment` and `parseAndResolve` in `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` serve both commands and use `PeopleResolve.hs` to load visible users lazily for email assignments before any upload or property write. `notion-cli-exe/src/NotionCli/UserCache.hs` stores only workspace/user-ID/display-name triples. `NotionCli.Cli.mkUserNameResolver` is an ID-to-display-name resolver for printing, not an email-to-ID resolver. `NotionCli.Pagination.fetchAll` already supports paginated `listUsers`.

`notion-cli-exe/src/NotionCli/Error.hs` has `formatNotionError`, which returns sanitized `ntn: CODE: MESSAGE` and an optional request ID, plus `withNotionErrorBoundary`. `notion-cli-exe/app/Main.hs` wraps `runCli` in that typed boundary. Most handlers call Methods directly. `page edit` catches failures locally. [ADR 0002](../adr/0002-page-content-edits-use-exact-match-markdown-updates.md) reserves edit exit 2 for usage problems and 3 for content mismatches; other commands fail with exit 1. In `mori://shinzui/notion-client`, source `src/Notion/V1/Users.hs` models optional person emails, and `src/Notion/V1/Error.hs` defines NotionError with attached response data.

The durable decisions are recorded in [ADR 0004](../adr/0004-people-property-inputs-resolve-visible-workspace-users.md), which specifies command-local visible-user resolution and pre-write validation, and [ADR 0005](../adr/0005-contain-notion-errors-at-the-executable-boundary.md), which specifies the typed boundary and preservation of command-owned exit codes.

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


The command-level HTTP regression fixture is `scripts/test-people-cli.py`. After `cabal build all`, locate the built executable with `nix develop -c cabal list-bin ntn` and run `python3 scripts/test-people-cli.py BUILT_EXECUTABLE_PATH`. It creates only a temporary local config and an HTTP server on loopback, requires no credentials, and asserts outbound property UUIDs, pagination and request counts, zero writes/uploads on invalid input, and error exit/stream contracts. Its pre-fix run failed because an email was encoded as a user ID.

Add pure `resolvePeopleEntries :: Vector UserObject -> Text -> Either Text [UUID]` and a loader whose callback returns `IO (Vector UserObject)`, memoized for a single invocation. Add `withNotionErrorBoundary :: IO () -> IO ()` in Error.hs. Export `normalizeUUID :: Text -> Either Text Text` from Url.hs with strict digit/hyphen checks. Continue using `peopleValue` for request encoding. Use the released `mori://shinzui/notion-client/packages/notion-client` APIs; no dependency version change or SQLite schema change is needed. The pure property parser now also uses the resolver with an empty directory, so direct callers cannot encode unchecked email text as a UUID. Email resolution for commands supplies the live directory. Tests use process isolation for error probes, so parallel Tasty cases never redirect shared handles.

Revision note (2026-10-12): Created after auditing current command handlers, request encoders, tests, local ADRs, and the source reports. This document plans implementation; it does not claim the requests are delivered.

Revision note (2026-10-12): Implementation started with process-level regression probes, a credential-free HTTP fixture, strict UUID and email classification, and a command-local users-directory loader. Captured pre-fix fixture and live failure evidence; milestones remain unchecked until their validations pass.

Revision note (2026-10-12): M1 and pure M2 validation passed after the intended red boundary regression. Executable fixture, live behavior, report closure, and packaging checks remain pending.

Revision note (2026-10-12): All 25 HTTP command scenarios and both Nix targets passed. The fixture uses the documented `--replace`/`--with` edit flags. Live create absence checks compare exact titles because Notion returns partial search matches; final live acceptance is still underway.

Revision note (2026-10-12): Completed live acceptance and resource cleanup, recorded independent BUG-1/BUG-2 resolution evidence, passed both report bundle checks, and finalized the retrospective. ADR distillation is complete in ADRs 0004 and 0005.
