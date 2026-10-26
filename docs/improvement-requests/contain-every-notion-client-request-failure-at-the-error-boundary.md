---
type: Improvement Request
title: Contain every notion-client request failure at the error boundary
description: >-
  Extend the executable's error boundary from `NotionError` to the other request failures
  notion-client throws, `UnknownHTTPResponseError` and `RequestTimeoutError`, so a Notion
  edge-proxy error or a timeout prints one `Error:` line instead of an uncaught exception
  with a call stack.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-26T17:35:00Z"
requestId: IR-13
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      When a request ends in `UnknownHTTPResponseError`, ntn prints one stderr line that starts
      with `Error: ntn:` and carries the status code and, when present, the Cloudflare Ray ID,
      prints nothing on stdout, and exits 1.
    verification: >-
      Process test against the HTTP fixture: serve a 502 with `content-type: text/html` and a
      `cf-ray` header, run `ntn page props <id>`, and assert one stderr line, empty stdout,
      exit 1, and no `Uncaught exception`, `HasCallStack` or header text.
  - id: AC-2
    statement: >-
      When a request ends in `RequestTimeoutError`, ntn prints one `Error: ntn:` stderr line
      naming the timeout and exits 1.
    verification: Process test with a fixture that holds the response past the configured timeout.
  - id: AC-3
    statement: >-
      Explicit process exits, cancellation, unrelated exceptions and the `page edit` exits 2
      and 3 keep their current behavior.
    verification: The existing boundary probes from ExecPlan 52 still pass.
  - id: AC-4
    statement: >-
      ADR 0005 is amended or superseded to name the exception types the boundary catches.
    verification: Read the ADR.
timestamp: "2026-10-26T17:35:00Z"
---

# Contain every notion-client request failure at the error boundary

## Context

BUG-2 added `withNotionErrorBoundary` in `notion-cli-exe/src/NotionCli/Error.hs`, and
[ADR 0005](../adr/0005-contain-notion-errors-at-the-executable-boundary.md) limits it to
`NotionError` on purpose. notion-client, `mori://shinzui/notion-client`, throws two other
exceptions for failed requests (`classify` in its `src/Notion/V1/Client.hs`):

- `UnknownHTTPResponseError`, for a non-2xx response whose body isn't a Notion error, such as
  an HTML page from Notion's Cloudflare edge proxy.
- `RequestTimeoutError`, when the request times out.

Both reach the runtime's top-level handler. Both already have a one-line `displayException`
(`unknownResponseMessage` for the first), so the useful text exists.

The work-planner skill in `mori://shinzui/tan-os` (`agents/skills/work-planner/SKILL.md`) hit
this on 2026-10-26 with ntn `v0.1.0.0 (2e5078b)`, which includes the BUG-2 boundary:

```bash
ntn -w tan page props 3f501cd0-1a49-81c1-8798-efa547282cef
```

```text
ntn: Uncaught exception notion-client-0.10.0.0-…:Notion.V1.Error.UnknownHTTPResponseError:

Request to Notion API failed with status: 502. The response was returned by Notion's edge proxy before reaching the Notion API (content-type: text/html; charset=UTF-8). Cloudflare Ray ID: a50b2516fc00dcfa-LAX. Include this ID when contacting Notion support.

HasCallStack backtrace:
  throwIO, called at src/Notion/V1/Client.hs:260:13 in notion-client-0.10.0.0-…:Notion.V1.Client
```

The same command succeeded a minute later. The skill ran several `ntn` calls in one shell
loop, so the reader had to tell this transient failure apart from a crash.

## Requested change

Catch `UnknownHTTPResponseError` and `RequestTimeoutError` in the same boundary and print each
with its `displayException` text, in the `Error: ntn: …` form and with CR and LF replaced, then
exit 1. Keep everything else ADR 0005 leaves out of the boundary. IR-14 asks for the 502 to be
retried first; this request covers the output when retries run out.
