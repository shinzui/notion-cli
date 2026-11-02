---
id: 59
slug: list-inline-discussions-from-comment-list
title: "List inline discussions from comment list"
kind: exec-plan
intention: "intention_01m6ev06b3exzt91epfv03wcdb"
created_at: 2026-11-02T19:12:28Z
provenance:
  created_by:
    model: "gpt-6.1-sol"
    harness: "codex-cli"
    at: 2026-11-02T19:12:28Z
  revisions:
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-11-02T19:13:25Z
      mode: "implement"
      note: "Implement IR-12 recursive listing with preserved block and JSON interfaces"
---

# List inline discussions from comment list

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.
Record friction met while implementing in the friction-log bundle as it occurs (see FRICTION.md).


## Purpose / Big Picture


Implement [IR-12](../improvement-requests/list-inline-discussions-from-comment-list.md):
`ntn comment list PAGE` includes page comments and inline discussions (threads attached to
blocks), including nested blocks. Human output identifies the parent and discussion;
JSON retains the existing flat `comments` array with parent and discussion IDs for replies.


## Progress


- [x] (2026-11-02 19:20Z) Recursive collection, discussion headings, help and deterministic HTTP acceptance: 8 new HTTP scenarios and 33 PAT regression scenarios pass.
- [x] (2026-11-02 19:21Z) Full regression and live acceptance: 457 tests pass; all IR-12 criteria pass on a disposable page, subsequently trashed. Formatter, help, and whitespace checks pass.


## Surprises & Discoveries


The supplied target is an improvement request, so this separate ExecPlan tracks implementation.
The configured live token supports creating comments on block parents: the disposable
fixture could exercise nested inline discussions directly through the CLI without UI setup.


## Decision Log


2026-11-02: Created intention `intention_01m6ev06b3exzt91epfv03wcdb` with `mina ci --json` per user direction.

2026-11-02: Include inline comments by default, as requested. Fetch sequentially through
existing client methods and pagination; propagate errors rather than printing a successful
partial listing. Preserve the explicit `--block` path and its text format.


## Outcomes & Retrospective


Implemented the default recursive listing with grouped text, unchanged JSON envelope and
single-block behavior. `cabal build all` succeeded; `cabal test all --test-show-details=direct`
passed all 457 tests. The new HTTP fixture passed 8 scenarios and the PAT fixture passed
33. `nix fmt`, built `comment list --help`, and `git diff --check` passed.

Live validation in workspace `tan` on 2026-11-02 used disposable page
`40c01cd0-1a49-8186-94b3-eafebc52e32e`, created as a child of the request's example page.
Created a paragraph, toggle, and paragraph beneath the toggle with `block add`, then one
comment on the page and each paragraph with `comment add` (using `--block` for the latter).
The page-wide JSON returned exactly the three created comment IDs, with correct parent
and discussion IDs. Human output included all three bodies and corresponding page/block
headings. Explicit `--block` returned exactly the nested paragraph's comment. Finally,
`page delete --yes` trashed the disposable fixture. AC-1 through AC-4 pass.

A preceding read-only check on the request's original page found six inline comments in
one block discussion, all with reply metadata. No existing comments were changed.
No friction entries were recorded. Durable traversal scope, output and failure semantics
were distilled into [ADR 0012](../adr/0012-page-comment-list-includes-inline-discussions.md).
No acceptance work remains.


## Context and Orientation


`notion-cli-exe/src/NotionCli/Commands/Comment/Handler.hs` currently calls `listComments`
for only the page or explicit block. `Print.hs` in that directory owns comment text and
explicit JSON encoding; `Parser.hs` owns help. `NotionCli.Pagination.fetchAll` follows
cursor pages. A block is an individual page content item; its `hasChildren` field means
its children must also be fetched. Query comments even on blocks without children.

Dependency source was discovered through Mori at `mori://shinzui/notion-client/packages/notion-client`.
Its `Methods.listBlockChildren` and `Methods.listComments` provide the required APIs;
no dependency bounds or pins change. Follow [ADR 0011](../adr/0011-comment-display-preferences-and-capability-aware-name-resolution.md)
for author names and [ADR 0010](../adr/0010-response-json-uses-explicit-encoders-and-create-waits-for-completion.md)
for explicit JSON. Keep IDs intact and use server display labels before user lookup.


## Plan of Work


First update the handler to fetch page comments, paginate the page's children, and visit
each child recursively when it has children. Do not follow linked pages into other pages.
Add a text printer grouping by parent and discussion while preserving order within each
thread. Retain JSON shape and explicit block behavior. Update README and command help.
Add `scripts/test-inline-comments-cli.py` using a temporary local HTTP server and config,
covering nested blocks, both pagination paths, multiple discussions, empty results, block
isolation, reply IDs and failures. Adapt the existing PAT fixture for the new child read.

Then run full tests and both HTTP fixtures. Inspect available live setup without exposing
credentials. A disposable live page needs page-level, top-level paragraph, and nested
paragraph comments; creating an inline discussion may require Notion UI. Record any
unavailable live acceptance rather than claiming fixtures prove real service behavior.


## Concrete Steps


Run from the repository root:

```bash
cabal build all
cabal test all --test-show-details=direct
cabal list-bin ntn
python3 scripts/test-inline-comments-cli.py PATH_TO_BUILT_NTN
python3 scripts/test-pat-cli.py PATH_TO_BUILT_NTN
nix fmt
git diff --check
```

Expect all tests and HTTP scenarios to pass. Use the path printed by `cabal list-bin ntn`
for PATH_TO_BUILT_NTN. For live acceptance use the same executable with configured workspace
and disposable page: `ntn -w WORKSPACE comment list PAGE` and its `--json` variant.


## Validation and Acceptance


IR-12 AC-1 requires all three live comments, including the nested one. AC-2 requires a
separate discussion heading with page/block ID for each thread. AC-3 requires matching
JSON comments and intact `parent` and `discussion_id` usable by `comment add --discussion`.
AC-4 is proved by a fixture asserting only the explicit block's comments endpoint is
requested, with no page or child requests. Deterministic fixtures additionally prove
pagination, interleaved threads, no-comments output and traversal errors failing the command.
No partial success output is allowed on traversal failure. Live fixture acceptance remains
separate from offline evidence when a disposable page or inline discussion setup is unavailable.


## Idempotence and Recovery


Offline fixtures use isolated temporary configuration and never call Notion. Builds and
read checks are repeatable. Do not modify existing live discussions for acceptance; use
only a disposable fixture. Failed traversal exits through the existing error boundary;
retry the read after correcting the service error. No data migration is needed.


## Interfaces and Dependencies


Keep `printComments` for explicit blocks and add `printDiscussionComments` for page-wide
human output, both accepting a user resolver and `Vector CommentObject`. JSON uses the
existing `printCommentsJson`. The handler uses the current released client and `fetchAll`;
no extra dependency or user option is required. There is no parent MasterPlan.
