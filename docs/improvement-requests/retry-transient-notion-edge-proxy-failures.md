---
type: Improvement Request
title: Retry transient Notion edge-proxy failures
description: >-
  Retry a 502, 503 or 504 that Notion's edge proxy returns as a non-JSON page, with the same
  back-off and method rules ntn already applies to Notion's own 5xx errors, so a momentary
  gateway error doesn't fail a read.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-26T17:35:00Z"
requestId: IR-14
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      A GET or DELETE that receives a non-JSON 502, 503 or 504 is retried up to the configured
      `maxRetries`, with the existing exponential back-off and `retry-after` handling.
    verification: >-
      HTTP fixture test: serve a 502 HTML page with a `cf-ray` header on the first request and
      a valid page on the second, run `ntn page props <id>`, and assert exit 0, the page's
      properties on stdout, and two requests received.
  - id: AC-2
    statement: >-
      A POST or PATCH that receives the same response is not retried, matching the rule for
      Notion's `internal_server_error` and `service_unavailable`.
    verification: HTTP fixture test that `ntn page set` makes one request and exits 1.
  - id: AC-3
    statement: >-
      When the retries run out, the last error is reported as one stderr line, as IR-13 asks.
    verification: HTTP fixture test that serves the 502 on every request.
  - id: AC-4
    statement: >-
      Each retry is visible when logging is on, with the status code and Ray ID.
    verification: Run the AC-1 fixture with request logging enabled and read the log lines.
timestamp: "2026-10-26T17:35:00Z"
---

# Retry transient Notion edge-proxy failures

## Context

notion-client, `mori://shinzui/notion-client`, retries failed requests in `withRetries`
(`src/Notion/V1/Client.hs`) under the policy in `src/Notion/V1/Retry.hs`. `canRetry` retries
`rate_limited` and `service_overload` for any method, and `internal_server_error` and
`service_unavailable` for GET and DELETE. `withRetries` only sees `NotionError`, so it retries
only responses whose body is a Notion JSON error. A 502 from Notion's Cloudflare edge proxy has
an HTML body, becomes `UnknownHTTPResponseError`, and is thrown on the first attempt. ntn uses
the default retry options, so it inherits this.

The work-planner skill in `mori://shinzui/tan-os` (`agents/skills/work-planner/SKILL.md`) hit
it on 2026-10-26 with ntn `v0.1.0.0 (2e5078b)` and notion-client 0.10.0.0:

```bash
ntn -w tan page props 3f501cd0-1a49-81c1-8798-efa547282cef
```

The command failed with `Request to Notion API failed with status: 502. The response was
returned by Notion's edge proxy before reaching the Notion API (content-type: text/html;
charset=UTF-8). Cloudflare Ray ID: a50b2516fc00dcfa-LAX.` The same GET succeeded when it was
run again a minute later. The default policy's two retries would have covered it.

## Requested change

Treat a non-JSON 502, 503 or 504 as retryable under the same method rule as
`internal_server_error`: retried for GET and DELETE, not for POST or PATCH. The change belongs
in notion-client's retry loop, which ntn would then pick up through a version bump. If
notion-client keeps its policy as is, ntn can wrap its reads in the same rule. Either way, the
acceptance tests run against `ntn`.
