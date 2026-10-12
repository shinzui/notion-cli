# 0005. Contain Notion errors at the executable boundary

Date: 2026-10-12

Status: Accepted

## Context

The Notion client throws `NotionError` for JSON API rejections. Its derived exception
representation includes HTTP response headers and body metadata, which previously escaped from
commands such as `page set` into the runtime's uncaught-exception output. `page edit` already
handles these errors locally and owns specific usage and content-mismatch exit statuses.

## Decision

The executable wraps `runCli` in a boundary that catches only `NotionError`. It writes one
`Error: ntn: CODE: MESSAGE` stderr line with the optional request ID and exits 1. CR and LF
characters in the formatted error become spaces. Formatting selects only the API code, message,
and request ID; it never renders the exception record, response headers, cookies, or backtrace.

The boundary does not catch explicit process exits, asynchronous cancellation, or unrelated
exceptions, and it does not retry operations. Errors already handled locally by `page edit`
keep their existing behavior, including usage exit 2 and validation/mismatch exit 3 as defined in
[ADR 0002](0002-page-content-edits-use-exact-match-markdown-updates.md).

## Consequences

Current and future commands receive the same handling for uncaught Notion API rejections without
adding individual handlers. This boundary covers `NotionError`, rather than every transport or
application exception. Any command that deliberately catches an API error itself owns its output
and must avoid rendering response metadata.

## References

- [ExecPlan 52](../plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md)
- `mori://shinzui/notion-client/packages/notion-client` (`Notion.V1.Error`)
