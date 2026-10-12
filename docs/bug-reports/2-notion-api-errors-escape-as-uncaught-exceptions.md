---
type: Bug Report
title: Notion API errors from page set escape as uncaught exceptions with response headers
description: >-
  When Notion rejects a `ntn page set` request, ntn dies with "Uncaught exception … NotionError",
  a Haskell record dump that includes every HTTP response header (including `set-cookie`), and a
  backtrace, instead of a one-line `Error:` message.
bugId: BUG-2
status: fixed
fixedVersion: unreleased
resolution: >-
  Fixed by cc0f871 through ExecPlan 52. The executable catches uncaught NotionError,
  prints only a sanitized code/message/request-ID line on stderr, and exits 1.
  Process probes exclude cookie/header/body/backtrace markers and preserve unrelated
  exceptions and explicit exits. HTTP retrieval/update rejection scenarios and genuine
  live validation_error/object_not_found failures produced one line and no stdout.
  Existing page edit usage/mismatch exits 2 and 3 passed both HTTP and live checks.
severity: degraded
origin: mori://shinzui/tan-os
affects: mori://shinzui/notion-cli
affectedVersion: 0.1.0.0
workaround: >-
  Read the `message = "…"` field in the dump for Notion's reason, and redirect stderr before sharing the output.
observed: >-
  A people value that is not a UUID makes `ntn page set` print
  `ntn: Uncaught exception notion-client-0.8.0.0-…:Notion.V1.Error.NotionError:` followed by the
  full `NotionError` record, the `HttpErrorResponse` headers including a `__cf_bm` `set-cookie`
  value, and `HasCallStack backtrace:`.
expected: >-
  ntn's own convention for failures: other commands print one `Error: …` line on stderr
  (for example "Error: Unknown property 'Foo'. Available properties: …" in `ntn help filtering`),
  and `ntn page edit` formats Notion errors with `formatNotionError`.
reproduction:
  - Run `ntn page set <page-id> --prop '<People property>=not-a-uuid'` on a database row.
  - Observe the uncaught exception, the response header dump and the backtrace on stderr.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:35:00Z"
targetPlan: docs/plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md
timestamp: "2026-10-12T22:51:03Z"
---

# Notion API errors from page set escape as uncaught exceptions with response headers

## What happens

Any request that Notion rejects during `ntn page set` ends the process with an uncaught
exception. The output is about 20 lines: the `NotionError` record, every HTTP response header,
and a backtrace. The useful part, Notion's `message`, is buried in the middle.

The header dump includes `set-cookie` (a Cloudflare `__cf_bm` cookie in the observed run). That
value is short-lived and not a credential, but error output is often pasted into issues and
chat, and it shouldn't carry cookies.

## Cause

`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` formats Notion errors with
`formatNotionError` on the `page edit` paths (lines 304 and 319). The `PageSet` branch (line 113)
calls the update through `methods` without catching `NotionError`, so the exception reaches the
runtime's top-level handler.

## Suggested fix

Catch `NotionError` around the update in `PageSet`, and in any other command that calls the API
without a handler, and print it with `formatNotionError`. A top-level handler in `main` for
`NotionError` would cover commands added later. Neither path should print response headers by
default.

## Severity

`degraded`: the command fails correctly and the exit status is right, but the error is hard to
read and leaks response headers into logs.

## Implementation planning

Linked to [Resolve people-property emails and contain Notion API errors](../plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md) on 2026-10-12. Intention: `intention_01m4ryj9jxeqd9y8wt8dvt49nw`. Acceptance passed on 2026-10-12; see Resolution below.

## Resolution

Fixed on the default branch by `cc0f871` (unreleased), verified on 2026-10-12.
`notion-cli-exe/app/Main.hs` now wraps `runCli` with `withNotionErrorBoundary` from
`notion-cli-exe/src/NotionCli/Error.hs`. The handler catches only `NotionError` and emits
`Error: ntn: CODE: MESSAGE`, plus a request ID when present, followed by exit 1.
CR/LF characters in formatted error fields become spaces. The exception record and response
metadata are never rendered by the boundary.

The process regression failed before the boundary was added, exposing fabricated cookie,
header, body, and backtrace markers; all four probes now pass. Explicit process exits,
unrelated IO exceptions, and cancellation still propagate. The full 268-test suite and Nix
check passed, and the 25-scenario HTTP fixture checks retrieval/update rejections and empty
stdout for failing operations.

Live failures in workspace `shinzui` confirmed one stderr line, exit 1, and empty stdout for
an invalid user UUID rejected by Notion (`validation_error`, request
`ab537b98-4240-4e44-8fad-ef391a7af1ee`) and retrieval of a missing page (`object_not_found`,
request `d6c7e353-e1bb-4d89-849a-4cd77d26f539`). No response headers or backtraces appeared.
Live `page edit` usage and unmatched-content probes retained exits 2 and 3. All disposable
resources were trashed after validation.
[ADR 0005](../adr/0005-contain-notion-errors-at-the-executable-boundary.md) records the typed
boundary and preservation of command-specific exits.
