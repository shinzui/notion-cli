# 0004. People property inputs resolve visible workspace users

Date: 2026-10-20

Status: Accepted

## Context

The pages help promises emails for people properties, but the request encoder expects user UUIDs.
The display-name cache contains only IDs and names, so it cannot resolve emails. Integration
permissions may hide people or their emails, and multiple visible people can share an email.

## Decision

`page create` and `page set` resolve people assignments before any file upload or property write.
Entries accept strict compact or hyphenated UUIDs, normalized to lowercase hyphenated text, and
emails matched case-insensitively. A command lazily fetches the entire paginated users directory
once when it encounters an email and reuses it across assignments. UUID-only and empty inputs
require no users request. The directory lives only for that invocation; the persistent display-name
cache and its schema remain unchanged.

Only person users with visible emails participate in matching. Missing and ambiguous emails fail
locally with the property name and offending input; callers can instead supply a UUID. Malformed
IDs and empty entries inside a nonempty comma-separated list fail locally. Entirely empty or
whitespace-only values encode an empty people list, including on create. All entries in one
assignment are classified before fetching users. Append and remove operators remain relation-only.

A typed `RestrictedResource` directory rejection is remembered for the invocation. Email
input then fails with the property and input identified, explains that this credential
cannot access the directory, and recommends a known user UUID without recommending
`user list`. PATs can deny that endpoint entirely. Authentication and transport failures
still propagate. UUID-only, empty and malformed inputs continue to avoid the directory.

## Consequences

Email assignments pay for a complete users listing, rather than relying on a stale membership
cache or a first-page-only match. Restricted integrations can still assign known UUIDs. Invalid
property input cannot create pages, update properties, or upload files. Relations retain their
existing alias and append/remove behavior.

## References

- [ExecPlan 58](../plans/58-support-pat-workflows-and-comment-author-display.md)
- [ExecPlan 52](../plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md)
- `mori://shinzui/notion-client/packages/notion-client` (`Notion.V1.Users`)
