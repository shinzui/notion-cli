---
id: 58
slug: support-pat-workflows-and-comment-author-display
title: "Support PAT workflows and comment author display"
kind: exec-plan
created_at: 2026-10-20T04:44:16Z
intention: "intention_01m5bsyxvhet9bjqxv416m76q5"
provenance:
  created_by:
    model: "gpt-6.1-sol"
    harness: "codex-cli"
    at: 2026-10-20T04:44:16Z
  revisions:
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-20T04:47:17Z
      mode: "other"
      note: "Complete initial three-milestone plan with read-only tan PAT evidence and explicit attribution limits"
    - model: "gpt-6.1-sol"
      harness: "codex-cli"
      at: 2026-10-20T13:20:46Z
      mode: "implement"
      note: "Implement comment display preferences, capability-aware reads, and owner identity"
---

# Support PAT workflows and comment author display

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.


## Purpose / Big Picture

Let someone using a personal access token (PAT), a static API credential belonging to one
Notion user in one workspace, use pages and comments without user-directory permissions.
Let them explicitly choose the visible author label for new comments with
`ntn -w tan comment add PAGE TEXT --display-as user`, and save that preference once per
workspace. Show the server's resolved author label when listing comments, while retaining
the actual creator ID in JSON. Make `user me` expose the token owner's ID so a PAT can be
verified without assuming that the returned bot object is the human owner.

The token already works in the existing workspace `token` field. This work adds a comment
preference and handles restricted API capabilities; it does not introduce a second token
field, browser OAuth login, token refresh, or a way to assign arbitrary page authors.
The visible comment label and the server-controlled `created_by` field are different facts;
successful label selection must never be presented as proof of changed page authorship.


## Progress

- [x] (2026-10-20 13:24Z) Read the plan, relevant ADRs, and dependency source; retained the active intention and verified runtime provenance.
- [x] (2026-10-20 13:25Z) Milestone 1: comment preference, flag precedence and request encoding; 43 focused comment tests passed and built CLI help exposes both choices.
- [x] (2026-10-20 13:25Z) Milestone 2: capability-aware name lookup, comment labels/JSON and people errors; full 442-test suite and 33 HTTP fixture scenarios passed. Updated ADR 0004 and added ADR 0011.
- [x] (2026-10-20 13:29Z) Milestone 3 implementation: owner identity and PAT documentation; 448 tests, 14 focused people tests, and 33 PAT HTTP fixture scenarios passed.
- [x] (2026-10-20 13:30Z) Milestone 3 final acceptance: Nix package/test builds, both 33-scenario fixtures against the packaged executable, serial live reads, formatter, local Markdown links, and whitespace checks passed. Completed ADR distillation and retrospective.
- [x] (2026-10-20 13:30Z) Recorded the optional live write/authorship gate as unverified: no disposable parent or live-write authorization was provided; all performed live operations were reads.


## Surprises & Discoveries

The existing `scripts/test-people-cli.py` already exercises real create/set command preflight
against an HTTP fixture. Extended it with denied-directory cases rather than duplicating
handler mocks: 33 scenarios pass, including no upload or write after an email denial, and
UUID/empty assignments without any directory call. The deterministic suite now has 442
passing tests after milestones 1 and 2 (394 baseline plus new cases). The completed implementation has 448 tests; the additional six cover owner
variants, unchanged person/bot shapes, and decoding the nested user-owner envelope.

The new `scripts/test-pat-cli.py` drives the real CLI against a local HTTP server.
Its 33 scenarios verify owner text/JSON without a directory request, config/flag
precedence for comment bodies and targets, resolved-label lookup bypass, one denied
directory request for multiple authors/people, preserved cache entries, and propagation
of unauthorized errors. It also verifies the configured Bearer credential wins over
`NOTION_TOKEN`, using fixture credentials only.


## Decision Log

On 2026-10-20 UTC, keep PAT authentication in the existing workspace `token` setting.
PATs and integration tokens use the same Bearer header. Do not infer credential kind from
the token prefix or bot name, and do not require an `auth-type` setting to obtain graceful
handling of an unavailable users directory. Handle the typed capability error at the
directory call instead.

On 2026-10-20 UTC, choose explicit comment attribution: a command flag overrides an optional
workspace preference; no choice leaves `display_name` absent, preserving existing behavior.
Support `user` and `integration` in this change. Custom names are available upstream but are
not necessary for the requested workflow and remain outside this plan.

On 2026-10-20 UTC, restrict recovery to `NotionError` with code `RestrictedResource` returned
by a user-directory request. Authentication failures, transport errors and unrelated failures
must retain their existing handling. A display-only lookup may fall back to an ID; resolving
a mutation's people assignment must instead fail clearly before any write if an email
cannot be resolved.

On 2026-10-20 UTC, plan live creation/attribution checks only against an explicitly selected
disposable page after authorization for those writes. Current authorization covered
read-only PAT verification and creating this plan; no live page or comment was created.


On 2026-10-20 UTC, memoize directory denial for both display and people resolution within
the command. Catch only the directory action; cache-save failures must propagate. Preserve
the existing populated-cache policy, so missing names in a populated cache remain IDs
without forcing a directory refresh. Durable behavior is recorded in ADRs 0004 and 0011.


## Outcomes & Retrospective

All three milestones are complete. Comment creation now supports explicit user/integration
labels and a workspace preference, retaining omission when unset. Human comment output
uses resolved labels, JSON preserves creator IDs and display metadata, restricted-directory
reads fall back without clearing caches, and email assignments fail before any write/upload.
Owner identity is exposed through explicit encoders without requiring directory access.
README and embedded config/users help describe these contracts.

Validation completed with 448 passing deterministic tests (394 baseline plus 54 new),
43 focused comment tests at milestone 1, 14 focused people tests, `cabal build all`,
`nix build .#checks.aarch64-darwin.notion-cli-test --no-link`, and `nix build .#default`.
Both HTTP scripts passed all 33 scenarios each against `./result/bin/ntn`. `nix fmt`,
`git diff --check`, and local Markdown link validation passed. No separate documentation
or ADR check command exists in this checkout; the ADR corpus has no OKF profile.
The Nix builds succeeded despite an ignored evaluation-cache SQLite busy warning.

Serial live reads against the configured PAT workspace `tan` on 2026-10-20 UTC produced:

```text
page get admin-tool-qualifications --json: exit 0; page object, 7 blocks
comment list admin-tool-qualifications --json: exit 0; 4 comments, 4 resolved labels, creator IDs retained
comment list admin-tool-qualifications: exit 0; all supplied resolved labels rendered
user me --json: exit 0; bot identity, user owner ID present and distinct from bot ID
user list --json: exit 1; restricted_resource: Personal access tokens cannot list users.
```

These summaries omit credentials, page bodies and private names/IDs. Existing user config
and persisted caches were preserved. Workspace preferences and flag overrides were exercised
in isolated fixture configs. No live page/comment was created or modified, and no live
Notion UI inspection was performed. Therefore live new-comment attribution and page
creator behavior remain unverified; neither request-encoding tests nor existing labels
prove changed authorship. The optional write gate can be run later with an explicitly
authorized disposable parent.

Durable context was distilled into updated ADR 0004 and new ADR 0011, including explicit
owner encoding. The main lesson is to distinguish optional display enrichment from mutation
input resolution: directory denial may degrade a label to an ID, but must never silently
remove an intended people assignment.


## Context and Orientation

Run commands from the repository root. `notion-cli-core` contains shared configuration and
storage; `notion-cli-exe` contains command parsing, request construction and output. The
executable is named `ntn`. A workspace name such as `tan` is a local profile label that also
scopes aliases and name caches. Keep that label when replacing an integration token with a
PAT so existing aliases remain available.

`notion-cli-core/src/NotionCli/Config/Types.hs` defines `WorkspaceConfig`, `ResolvedConfig`
and the KDL decoders. KDL is the configuration syntax used in `~/.config/ntn/config.kdl`.
`notion-cli-core/src/NotionCli/Config/Resolve.hs` chooses the workspace, uses its configured
token, and only falls back to `NOTION_TOKEN` when that workspace is absent. `NTN_CONFIG`
can select a different user config file. `notion-cli-exe/src/NotionCli/Client.hs` sends
the resolved token through `makeMethodsWithEnv`; no credential prefix validation prevents
PAT use. A separate `pat` or `personal-access-token` field is unnecessary.

The dependency is `mori://shinzui/notion-client/packages/notion-client`, upgraded in the
working tree to Hackage 0.10.0.0 with companion
`mori://shinzui/notion-client/packages/notion-client-effectful` 0.4.0.0. Find its current
source with `mori path mori://shinzui/notion-client/packages/notion-client`. Its
`Notion.V1.Comments` module already has `CommentDisplayNameRequest` constructors
`DisplayAsUser` and `DisplayAsIntegration`. `CreateComment.displayName` is optional.
Response `CommentDisplayName.resolvedName` is the server's rendered label. No dependency
change is required for these fields. `Notion.V1.Users.UserOwner` contains a `UserOwner`
constructor carrying the owner's UUID, a workspace-owner variant and an unknown variant;
the modeled human owner holds an ID, not a complete user profile.

`notion-cli-exe/src/NotionCli/Commands/Comment/Types.hs`, `Parser.hs`, `Handler.hs` and
`Request.hs` carry comment options into `buildCommentRequest`. The request builder currently
chooses page/block versus discussion and literal rich text versus server-side Markdown;
it leaves the display name unset. `notion-cli-exe/src/NotionCli/Commands/Comment/Print.hs`
currently ignores returned display-name data and resolves every human-readable author's
`createdBy` through the users directory. Its JSON encoder also omits display-name data.

`notion-cli-exe/src/NotionCli/Cli.hs:mkUserNameResolver` lazily fills a SQLite name cache
through `listUsers` when the workspace cache is empty. A directory denial therefore can
break otherwise successful page-property or comment rendering. The cache implementation
is `notion-cli-exe/src/NotionCli/UserCache.hs`.
`notion-cli-exe/src/NotionCli/Commands/Page/PeopleResolve.hs` separately fetches users to
resolve people-property emails; UUID-only input and empty assignments already avoid this
request. Keep those guarantees. `notion-cli-exe/src/NotionCli/Commands/User/Print.hs` builds
a custom JSON subset and currently drops `BotUser.owner`, so existing `user me --json`
cannot prove which human owns the token.

Local ADRs were discovered by scanning `docs/adr/` filenames and headings. Relevant
decisions are [released dependencies](../adr/0001-resolve-released-notion-client-packages-from-hackage.md),
[people-property resolution](../adr/0004-people-property-inputs-resolve-visible-workspace-users.md),
[safe Notion error rendering](../adr/0005-contain-notion-errors-at-the-executable-boundary.md),
and [literal/default versus opt-in comment Markdown](../adr/0007-share-inline-markdown-for-page-and-block-text.md).
Their applicable rules are: use published client versions; resolve mutation inputs before
writes or uploads; never print the exception's raw response metadata; retain literal
comment defaults and the server-side Markdown path. No existing ADR covers PAT capability
fallback or author display preferences. The repository uses ordinary Markdown ADRs, with
no `docs/adr` profile declared in `mori.dhall`; preserve that convention.

Read-only pre-plan testing on 2026-10-20 UTC used the installed `ntn`, not an implementation
of this plan. `ntn -w tan user me --json` succeeded and reported workspace `TAN` and type
`bot`. This is consistent with the token endpoint returning a bot associated with its
human owner; it does not refute PAT authentication. `ntn -w tan user list --json` failed:

```text
restricted_resource: Personal access tokens cannot list users.
```

`ntn -w tan page get admin-tool-qualifications --json` succeeded, returning a `page`
and its blocks. `ntn -w tan comment list admin-tool-qualifications --json` succeeded and
returned four comments. The local alias resolves to page
`30b01cd0-1a49-80f6-8917-f40811ca74b4`. An unfiltered, fully paginated search was interrupted
without an outcome; do not report search as verified. Concurrent alias-backed reads
briefly hit SQLite `ErrorBusy`; serial retry succeeded. Keep live validation serial and
leave general SQLite concurrency changes outside this plan. No live writes were performed.


## Plan of Work

### Milestone 1: Select comment author display explicitly

Add a small `CommentDisplayAs` type with `user` and `integration` cases in
`notion-cli-core/src/NotionCli/Config/Types.hs`, plus a shared validating text parser.
Extend `WorkspaceConfig` and `ResolvedConfig` with an optional comment-display preference.
Decode the optional workspace node `comment-display-as "user"`; reject unsupported values
with a useful config error. Propagate it in `resolveConfig`, with `Nothing` in the
environment-only fallback. Update every record construction affected by the new field.
In `notion-cli-exe/src/NotionCli/Commands/Config/Handler.hs`, show the effective preference
as `user`, `integration`, or `Notion default (unset)` without changing credential masking.

Add optional `--display-as user|integration` to comment-add types and parser. The handler
selects flag first, workspace preference second, otherwise no explicit display. Extend
`buildCommentRequest` to accept that optional selection and set `CreateComment.displayName`
after constructing either a new comment or a discussion reply. Both literal and Markdown
content, page and block targets, replies, and stdin must carry the selection consistently.
Default requests must continue omitting `display_name`; explicit integration must override
a workspace default of user. Do not change page create payloads to send `created_by`.

Extend `notion-cli-exe/test/NotionCli/Commands/CommentTest.hs`, add parser tests in
`notion-cli-exe/test/NotionCli/Commands/Comment/ParserTest.hs` and config tests in
`notion-cli-exe/test/NotionCli/Config/CommentDisplayTest.hs`, and register new modules in
`notion-cli-exe/notion-cli-exe.cabal` and
`notion-cli-exe/test/Spec.hs`. Test valid choices, invalid choices, precedence, unchanged
default payloads, and exact user/integration JSON for both content modes and replies.
This milestone is accepted when those tests pass and `comment add --help` describes the
new flag; it requires no live write.

### Milestone 2: Make reads and people input tolerate a restricted directory

Extract testable name-resolution logic from `notion-cli-exe/src/NotionCli/Cli.hs` into a
new `notion-cli-exe/src/NotionCli/UserNameResolver.hs` and keep SQLite access in its existing
cache adapter. Inject lookup, directory-load and cache-save actions so tests can simulate
denial without credentials or a live server. Preserve names already cached for the selected
workspace. If a directory load returns typed `RestrictedResource`, remember the unavailable
directory for the rest of that command and return cached names or raw IDs. Do not replace
the cache with an empty directory on denial, and do not repeat the rejected request for
each author. Never catch `SomeException` to implement this fallback.

In `notion-cli-exe/src/NotionCli/Commands/Comment/Print.hs`, use a nonblank
`displayName.resolvedName` before consulting the user resolver. Add a pure or injectable
author-label helper so a test can prove that a resolved label makes zero directory calls.
When absent or blank, retain the creator-ID fallback behavior. Add response `display_name`
to full-comment JSON when supplied; preserve the existing `created_by` ID, other keys, and
partial-comment output. A response with no display-name data should keep the old shape.

In `notion-cli-exe/src/NotionCli/Commands/Page/PeopleResolve.hs`, handle a denied directory
as an explanatory `Left` for email input: name the input, explain that this credential
cannot access the users directory, and recommend a known user UUID. Do not advise a PAT
holder to run the unsupported `user list` command. Continue fetching and memoizing the
whole directory when supported; preserve case-insensitive matching and ambiguity checks.
UUID-only, empty and syntactically invalid inputs must never trigger the directory call.
Avoid an empty successful list that falsely reports an unknown email. Retain the existing
before-any-write ordering in page create/set.

Add `notion-cli-exe/test/NotionCli/UserNameResolverTest.hs` and extend
`notion-cli-exe/test/NotionCli/Commands/Page/PeopleResolveTest.hs` with typed permission-denial
fixtures. Verify that restricted display lookup falls back once per invocation and leaves
the cache intact, cached names survive, resolved labels bypass lookup, and unauthorized or
transport failures still propagate. Verify that denied email lookup results in no page
create/update or upload, while UUID-only input succeeds without a users request. Run the
full suite after the new tests pass. Acceptance is rendering useful content with a denied
directory, without hiding invalid authentication or silently dropping people assignments.

### Milestone 3: Expose owner identity and document the PAT workflow

Extend `notion-cli-exe/src/NotionCli/Commands/User/Print.hs` to retain the existing bot ID,
type, name and workspace keys while adding `owner` when modeled: for a user owner, encode
`{"type":"user","user":{"id":"..."}}`; preserve the workspace-owner variant and
the raw unknown-owner value. Do not assume a `ToJSON UserOwner` instance exists; the
current dependency supplies decoding only. Human output should show the owner user ID
when present without listing all users. Update the `user me` help to explain the returned
bot and its owner. Do not claim the bot name distinguishes PATs from public integrations.
Add deterministic response-output tests in
`notion-cli-exe/test/NotionCli/Commands/User/PrintTest.hs` and register that module.

Update `README.md`, `notion-cli-exe/help/config.md` and `notion-cli-exe/help/users.md` with
the existing token syntax, config-over-environment precedence, PAT directory restrictions,
UUID fallback and new comment preference. The new flag must be described in command help.
Document that display labels do not override the server's `created_by`. Keep actual tokens
and private page contents out of examples and evidence. Validate against the local build
rather than a potentially stale `ntn` on PATH.

Once automated checks pass, run the serial read-only acceptance commands below with the
already configured `tan` workspace. Record command exits and sanitized summaries. A live
write check is an additional attribution gate: obtain an explicitly selected disposable
parent and authorization for creating a test page/comment, then compare the response's
`created_by` with the owner ID and inspect the comment's `resolved_name` and Notion UI.
Record actual results for comments and pages separately. If no authorized fixture is
available, record live authorship as unverified without claiming that a display-name test
proved it. Finally update ADR 0004 for capability-aware email input, and create an ADR for
explicit comment-display preferences and safe read fallback; run the repository's applicable
documentation checks and record the outcomes in this plan.


## Concrete Steps

Start at the repository root and inspect the working tree; the dependency upgrade and this
plan may already be uncommitted. Preserve unrelated edits and stay on the current branch.

```bash
git status --short
mori registry search notion-client
mori registry docs shinzui/notion-client
mori path mori://shinzui/notion-client/packages/notion-client
nix develop
```

Inside the development shell, implement milestones in order and run focused tests and then
the complete suite. Cabal may need its Hackage index refreshed to see the verified released
client; use `cabal update` if dependency solving cannot find it, not local source overrides.

```bash
cabal test notion-cli-test --test-show-details=direct --test-options='-p /Comment/'
cabal test notion-cli-test --test-show-details=direct --test-options='-p /People/'
cabal test notion-cli-test --test-show-details=direct
cabal build all
nix fmt
git diff --check
nix build .#checks.aarch64-darwin.notion-cli-test --no-link
```

The last command is for the tested Apple Silicon host; on another host use its system
name in place of `aarch64-darwin`. The baseline before implementation is 394 passing tests
under the upgraded Nix check, so the completed suite should contain those tests plus the
new cases. Do not hard-code a future total. Build a local executable for manual acceptance:

```bash
nix build .#default
./result/bin/ntn -w tan user me --json
./result/bin/ntn -w tan comment add --help
python3 scripts/test-pat-cli.py ./result/bin/ntn
python3 scripts/test-people-cli.py ./result/bin/ntn
```

The returned identity should include the owner when present, and help must show the two
accepted display choices. Inspect selected identity fields only; never dump the config file
or put credentials into a command line. Use the existing configured PAT for live reads.

The intended optional configuration after implementation is:

```kdl
workspace "tan" {
    token "REDACTED"
    comment-display-as "user"
}
```

Edit only the display preference when exercising that acceptance case; preserve the real
token, base URL, data directory and other settings. Record one revision provenance entry
at the first implementation stopping point using the installed exec-plan
`record-provenance.ts` script and the current agent's verified runtime model.


## Validation and Acceptance

Automated acceptance must show exact `display_name` request encoding for user and integration,
flag-over-config precedence, omission when unset, rejection of unsupported values, and
unchanged content/target semantics. A resolved comment label must be printed even when the
injected directory action fails if called. A restricted directory must not prevent page or
comment rendering, and must not clear cached names or trigger repeated calls. A real
authentication failure must still fail. Email assignments with denied directory access
must fail before writes; known UUID assignments must not require that access. Tests for
identity output must preserve bot fields and expose modeled owner identity without a
directory request. All existing tests must remain green.

Run read-only live commands sequentially against the existing alias:

```bash
./result/bin/ntn -w tan page get admin-tool-qualifications --json
./result/bin/ntn -w tan comment list admin-tool-qualifications --json
./result/bin/ntn -w tan comment list admin-tool-qualifications
./result/bin/ntn -w tan user me --json
./result/bin/ntn -w tan user list --json
```

Expect page content and comments to remain readable. Comment count is live data, not a
fixed acceptance number. Human comment output should use resolved names where present,
otherwise a cached name or UUID, with no required directory permission. `user me` should
expose the owner ID alongside the bot. `user list` should still fail cleanly with Notion's
PAT restriction; it must not masquerade as an empty successful directory. These commands
must not print the token or raw exception headers. Record summaries rather than page bodies.

The optional authorized write fixture should exercise both a workspace default of `user`
and an explicit `--display-as integration` override, for new comments and a discussion
reply. Inspect JSON `display_name.resolved_name` and the UI, while preserving and checking
`created_by` independently. Page creation must use its existing API and report the server's
actual creator. Treat any mismatch with the desired human authorship as a documented API
finding, not a reason to relabel the creator ID locally.


## Idempotence and Recovery

Builds, offline tests and read-only acceptance can be repeated. New config fields are
optional, so existing configs continue to work; removing the preference restores omission
of `display_name`. No alias or SQLite schema migration is required. A denied directory
must leave persisted data unchanged. Never clear a name cache merely to force a live test;
use injected empty-cache fixtures for deterministic coverage.

Keep live commands serial because the existing alias database can reject concurrent
initialization. On a transient database lock, let the previous invocation finish and retry
the read once. Do not remove user databases or reset working-tree changes to recover.
Live create operations are not inherently repeatable: if a response is uncertain, inspect
the disposable fixture before retrying to avoid duplicate pages/comments. Any cleanup
must remain within the authorized fixture; do not delete existing workspace content.


## Interfaces and Dependencies

Use the existing released Notion dependency and typed error constructors; do not add a
new OAuth dependency. `NotionCli.Config.Types` owns the two-case `CommentDisplayAs` type
and optional workspace/resolved preference. `NotionCli.Commands.Comment.Types` owns the
optional command override, and `NotionCli.Commands.Comment.Request` converts the selected
mode into upstream `CommentDisplayNameRequest` only at request construction. A suitable
final request-builder interface is:

```haskell
buildCommentRequest
  :: Parent -> Maybe Text -> Bool -> Text -> Maybe CommentDisplayAs
  -> Comments.CreateComment
```

`NotionCli.UserNameResolver` owns the injectable per-invocation lookup state and narrowly
scoped recovery from typed directory denial. `NotionCli.UserCache` retains persistent
workspace-scoped names. `NotionCli.Commands.Page.PeopleResolve` retains an interface
returning `IO (Either Text [UUID])` for each assignment, so handler-side preflight can
report a useful input failure before writes. `NotionCli.Commands.Comment.Print` retains
creator IDs while adding modeled display metadata. `NotionCli.Commands.User.Print` emits
owner metadata through explicit encoders rather than assuming upstream encoding instances.

Register new exposed modules, test modules and any direct test-only dependencies in
`notion-cli-exe/notion-cli-exe.cabal`; the test executable compiles selected `src` modules
directly, so adding a source module to the library list alone is insufficient. Update
`notion-cli-exe/test/Spec.hs` to run every new test group. No new package version, token
storage mechanism, distributed agent work, or feature branch is required.

Creation note (2026-10-20 UTC): authored the three-milestone plan from current code, local
ADRs and serial read-only PAT verification, with Intention ID allocated using `mina ci`.
Implementation and live authorship/write verification remain outstanding.

Implementation revision (2026-10-20 UTC): started from a clean working tree and recorded
verified runtime provenance; implementing the three milestones in order.

Milestones 1–2 revision (2026-10-20 UTC): implemented and validated comment display and
restricted-directory behavior; extended the existing offline HTTP fixture for mutation
ordering. `cabal build all`, focused comment tests, the full suite, and built help passed.

Milestone 3 implementation revision (2026-10-20 UTC): added explicit owner encoding and
PAT guidance, six deterministic owner cases and 33 end-to-end PAT fixture scenarios.
Corrected milestone timestamps to the observed current UTC time. Nix and live read
acceptance remain in progress; live writes are outside the available fixture authorization.

Completion revision (2026-10-20 UTC): recorded all automated, packaged-executable and live
read outcomes, completed ADR distillation, and explicitly left the optional live-write/UI
authorship gate unverified. No user workspace configuration or live content was changed.
