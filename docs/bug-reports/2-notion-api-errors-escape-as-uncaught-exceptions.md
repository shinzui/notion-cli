---
type: Bug Report
title: Notion API errors from page set escape as uncaught exceptions with response headers
description: >-
  When Notion rejects a `ntn page set` request, ntn dies with "Uncaught exception … NotionError",
  a Haskell record dump that includes every HTTP response header (including `set-cookie`), and a
  backtrace, instead of a one-line `Error:` message.
bugId: BUG-2
status: reported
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
timestamp: "2026-10-12T21:05:28Z"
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

Linked to [Resolve people-property emails and contain Notion API errors](../plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md) on 2026-10-12. Intention: `intention_01m4ryj9jxeqd9y8wt8dvt49nw`. This report remains open until its acceptance is verified.
