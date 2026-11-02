# 0012. Page comment listing includes inline discussions

Date: 2026-11-02

Status: Accepted

## Context

Notion's comment list endpoint returns comments for the supplied page or block ID.
A page-only request therefore misses discussions attached to its content blocks.
Callers reading threads before replying need both kinds of discussion.

## Decision

Without `--block`, `comment list` fetches comments for the page and every block in
its content tree, following all comment and block-child cursors. Blocks with children
are traversed recursively, except child pages and child databases, which are separate
resources. Requests run sequentially through the existing client. A traversal failure
fails the command before emitting comment output rather than implying completeness.

Human page-wide output groups by parent and discussion ID in first-seen order, retaining
API order within each discussion. Each heading identifies the page or block by ID and
includes the discussion ID. Author labels retain [ADR 0011](0011-comment-display-preferences-and-capability-aware-name-resolution.md).
JSON keeps the flat `comments` array with each comment's parent and discussion ID.
Explicit `--block` keeps the existing single-target lookup and text output.

## Consequences

The default finds nested inline discussions without callers first locating their blocks.
Large pages require one or more requests per block plus child-list requests. No opt-in
flag is required. Callers wanting a bounded target can use `--block`. Linked child pages
and databases need their own listing; a page's content traversal does not scan an entire
workspace. Returned discussions are limited to what Notion's comments endpoint exposes.

## References

- [IR-12](../improvement-requests/list-inline-discussions-from-comment-list.md)
- [ExecPlan 59](../plans/59-list-inline-discussions-from-comment-list.md)
- `mori://shinzui/notion-client/packages/notion-client`
