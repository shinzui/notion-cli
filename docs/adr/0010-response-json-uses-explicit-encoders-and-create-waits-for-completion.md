# 0010. Response JSON uses explicit encoders and create waits for completion

Date: 2026-10-13

Status: Accepted

## Context

The property `ToJSON` instance in `mori://shinzui/notion-client/packages/notion-client`
is deliberately shaped for mutation requests. Using it for CLI response output discards
property IDs/types and relation completeness. Page creation can also upload files,
append Markdown block batches, and create an alias after Notion has created the page.
Printing success JSON before these operations finish would misrepresent the command result.

## Decision

Page JSON uses the published `pageResponseJSON` and `propertyValueResponseJSON` encoders.
Request builders retain their existing `ToJSON` instances. Existing outer shapes remain:
query is an array, page props is a property map, and page get has page/blocks fields.
Search remains a summary, with partial and unknown objects handled explicitly.

Supplied relation `has_more` is preserved, including the difference between false and
missing. Neither reference count nor schema implies completeness, and serialization
does not fetch additional references. The contract covers modeled response data;
unknown top-level fields and original response bytes are not guaranteed.

`page create --json` emits its single create-response object after all appends and
requested alias work succeed. Progress, including upload progress, is suppressed in
this mode; warnings and failure diagnostics use stderr. A late failure exits nonzero,
leaves success stdout empty, and provides the created page ID/URL for recovery.
The result does not contain child blocks appended after the create response.

## Consequences

Scripts can inspect property metadata and parse page-create stdout without extracting
IDs from human output. Successful human-mode output keeps its wording and order.
A failed command can leave an existing page or uploaded files; users must recover
using the recorded page ID rather than blindly repeating creation. Cancellation is
re-thrown instead of being converted into an ordinary append or alias failure.

## References

- [Released dependency policy](0001-resolve-released-notion-client-packages-from-hackage.md)
- [ExecPlan 53](../plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md)
- `mori://shinzui/notion-client/docs/changelog`
