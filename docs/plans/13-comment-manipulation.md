---
id: 13
slug: comment-manipulation
title: "Add full comment manipulation to the comments command"
kind: exec-plan
created_at: 2026-03-31T04:21:14Z
intention: "intention_01kn10p0n9ee0s5yhkfpk7wxfr"
---


# Add full comment manipulation to the comments command

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can both read and create comments on Notion pages and blocks from the CLI. Notion has two kinds of page-related comments: **page comments** (top-level discussions that appear in the page's comment section) and **inline/block comments** (discussions attached to a specific content block within the page). Both use the same Notion API endpoints but differ in the `parent` field — a page comment uses `PageParent` while an inline comment uses `BlockParent`.

The `comment` command already has a `list` subcommand, but it only supports page-level comments. This plan enhances `list` to also support block-level comments and adds an `add` subcommand for creating both comment types and discussion replies. After implementation, users will be able to:

1. List page-level comments (existing behavior):

        notion-cli comment list <PAGE_ID_OR_ALIAS>

2. List comments on a specific block:

        notion-cli comment list <PAGE_ID_OR_ALIAS> --block <BLOCK_ID>

3. Add a page-level comment:

        notion-cli comment add <PAGE_ID_OR_ALIAS> "This is my comment"

4. Add an inline comment on a specific block:

        notion-cli comment add --block <BLOCK_ID> "Comment on this block"

5. Reply to an existing discussion thread:

        notion-cli comment add --discussion <DISCUSSION_ID> "My reply to this thread"

6. Pipe text from stdin:

        echo "Comment from pipe" | notion-cli comment add <PAGE_ID_OR_ALIAS> --stdin

Each successful creation prints a confirmation with the comment ID and a preview of the text, or with `--json`, the full comment object.


## Progress

**Milestone 1: Enhance `comment list` with block support**
- [x] Add `blockId` field to `CommentListOpts` in `src/NotionCli/Commands/Comment/Types.hs` (2026-03-30)
- [x] Add `--block` option to `commentListParser` in `src/NotionCli/Commands/Comment/Parser.hs` (2026-03-30)
- [x] Update `CommentList` handler to use block ID when provided in `src/NotionCli/Commands/Comment/Handler.hs` (2026-03-30)
- [x] Build and verify `comment list --block` works (2026-03-30)

**Milestone 2: Add `comment add` subcommand**
- [x] Add `CommentAdd` constructor and `CommentAddOpts` to `src/NotionCli/Commands/Comment/Types.hs` (2026-03-30)
- [x] Add `add` subcommand parser to `src/NotionCli/Commands/Comment/Parser.hs` (2026-03-30)
- [x] Add `mkPlainRichText` helper to `src/NotionCli/RichText.hs` (2026-03-30)
- [x] Add `printCreatedComment` and `printCreatedCommentJson` to `src/NotionCli/Commands/Comment/Print.hs` (2026-03-30)
- [x] Add `CommentAdd` handler case to `src/NotionCli/Commands/Comment/Handler.hs` (2026-03-30)
- [x] Build with `cabal build` (2026-03-30)
- [x] Format with `nix fmt` (2026-03-30)
- [x] Verify help output for `comment add` and `comment --help` (2026-03-30)
- [x] Test page-level comment creation against a real Notion page (2026-03-31)
- [x] Test block-level comment creation (2026-03-31)
- [x] Test discussion reply (2026-03-31)
- [x] Test `--json` output mode (2026-03-31)
- [x] Test `--stdin` input mode (2026-03-31)
- [x] Test error case: no text and no --stdin exits with error (2026-03-31)
- [x] Test `comment list --block` for reading block comments (2026-03-31)


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Use `add` as the subcommand name rather than `create`.
  Rationale: "Add a comment" is more natural English than "create a comment." The other commands in this CLI use `create` for full resource creation (e.g., `page create` creates a whole page), but comments are lighter-weight objects. `add` conveys the append-to-a-discussion semantic better. This is a naming preference and can be changed before implementation if desired.
  Date: 2026-03-30

- Decision: Support both page and block comments via mutually exclusive flags rather than separate subcommands.
  Rationale: The underlying API is the same — only the `parent` field differs. Splitting into `comment add-page` and `comment add-block` would duplicate logic. Instead, the default behavior targets a page (most common use case), and `--block <BLOCK_ID>` overrides the parent to `BlockParent`. The `--discussion <DISCUSSION_ID>` flag enables replying to an existing thread regardless of parent type.
  Date: 2026-03-30

- Decision: Accept comment text as a positional argument with `--stdin` as an alternative.
  Rationale: Inline positional text is fastest for short comments. `--stdin` supports piping longer text or output from other commands. This mirrors patterns in tools like `gh issue comment`.
  Date: 2026-03-30

- Decision: Require a page ID or alias as the first positional argument even for block and discussion comments, to enable FZF alias resolution. Block ID and discussion ID are separate named options.
  Rationale: The Notion API's `CreateComment` requires a `parent` field. For page comments, the resolved page ID becomes the parent. For block comments, the `--block` value is the parent. However, requiring a page reference as the positional argument keeps the UX consistent with `comment list` and enables FZF selection. When `--block` is provided, the positional page ID is not used as the parent — the block ID is. When `--discussion` is provided, the page ID serves as the parent and the discussion ID goes into the `discussionId` field.
  Date: 2026-03-30

- Decision: Enhance existing `comment list` with `--block` rather than creating a separate `comment list-block` subcommand.
  Rationale: The underlying API is the same — `listComments` takes a block ID parameter, and pages are blocks in Notion. A `--block` flag on the existing subcommand keeps the interface simple and mirrors how `comment add` uses `--block`. The page ID positional argument is still required for FZF alias resolution even when `--block` is provided.
  Date: 2026-03-30


## Outcomes & Retrospective

All acceptance criteria pass. Testing was performed against the `auto-alias-test-page` alias (page ID `33399d8a-8dd8-81c2-8c31-ec6da081b08c`).

**Results summary:**
- `comment list` — lists page comments, `--block` lists block comments, `--json` outputs JSON
- `comment add` — creates page comments, `--block` creates block comments, `--discussion` replies to threads, `--stdin` reads from pipe, `--json` outputs full comment object
- Error handling: missing text prints error and exits with code 1
- Build clean with no warnings, `nix fmt` produces no changes

Implementation was straightforward — no surprises. The `notion-client` library's `CreateComment` type mapped cleanly onto the CLI's needs.


## Context and Orientation

The CLI is a Haskell application built with `optparse-applicative` for command parsing and the `notion-client` library (version 0.6.x) for Notion API access.

**Command structure.** Every top-level command follows the same pattern: a sum type for subcommands (in `Types.hs`), a parser (in `Parser.hs`), a handler (in `Handler.hs`), and optional print helpers (in `Print.hs`). The umbrella module (e.g., `src/NotionCli/Commands/Comment.hs`) re-exports the public interface. The top-level CLI dispatcher lives in `src/NotionCli/Cli.hs` and already has a `Comment` case wired in — no changes are needed there.

**Existing Comment command.** The `comment` command currently has one subcommand, `list`, which lists all comments on a page. The types, parser, handler, and print modules exist at `src/NotionCli/Commands/Comment/`. The handler resolves an optional page ID or alias using `resolveWithFzf`, then fetches paginated comments via `fetchAll` and prints them. The current `list` subcommand always passes the page ID as the `block_id` parameter to the Notion API — it does not support listing comments on a specific block within the page. The Notion API's `listComments` endpoint accepts any block ID (pages are blocks in Notion), so adding a `--block` flag that overrides which ID is passed is straightforward.

**Notion API for comments.** The `notion-client` library's `Methods` record (defined in the `Notion.V1` module at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/src/Notion/V1.hs`) exposes:

    createComment :: Comments.CreateComment -> IO CommentObject
    listComments :: Maybe BlockID -> Maybe Text -> Maybe Natural -> IO (ListOf CommentObject)

The `CreateComment` type (defined in `Notion.V1.Comments`) has three fields:

    data CreateComment = CreateComment
      { parent :: Parent
      , richText :: Vector RichText
      , discussionId :: Maybe UUID
      }

The `Parent` type (from `Notion.V1.Common`) distinguishes comment targets:

- `PageParent {pageId :: UUID}` — page-level comment
- `BlockParent {blockId :: UUID}` — inline/block comment

When `discussionId` is `Nothing`, a new discussion thread is created. When it is `Just someId`, the comment is added as a reply to the existing discussion.

**RichText construction.** To create a comment with plain text, we build a `RichText` value with `type_ = "text"`, a `TextContentWrapper` containing a `TextContent`, and `defaultAnnotations`. The library provides `defaultAnnotations` in `Notion.V1.RichText` and the `TextContent`, `TextContentWrapper`, and `RichText` constructors. A helper `mkPlainRichText` will be added to `src/NotionCli/RichText.hs` since it is useful beyond just comments.

**UUID wrapper.** The Notion API uses `UUID` (a newtype over `Text` from `Notion.V1.Common`) for all IDs. When constructing a `Parent` or `discussionId`, raw text IDs must be wrapped in `UUID`.


## Plan of Work

The work is split into two milestones. Milestone 1 enhances the existing `comment list` to support block-level comments. Milestone 2 adds the `comment add` subcommand for creating both page and block comments.


### Milestone 1: Enhance `comment list` with block support

The existing `comment list` only lists page-level comments. This milestone adds a `--block <BLOCK_ID>` flag so users can list inline comments on a specific block. At the end, `notion-cli comment list <PAGE_ID> --block <BLOCK_ID>` lists all comments attached to that block.

**Types.** In `src/NotionCli/Commands/Comment/Types.hs`, add a `blockId :: !(Maybe Text)` field to the existing `CommentListOpts` record.

**Parser.** In `src/NotionCli/Commands/Comment/Parser.hs`, add a `--block BLOCK_ID` optional named option to `commentListParser`.

**Handler.** In `src/NotionCli/Commands/Comment/Handler.hs`, update the `CommentList` case. When `blockId` is `Just bid`, pass `UUID bid` instead of the resolved page UUID to `listComments`. When `blockId` is `Nothing`, behavior is unchanged — the page ID is used (pages are blocks in Notion).

After this milestone, `comment list <PAGE_ID> --block <BLOCK_ID>` shows inline comments on a block and `comment list <PAGE_ID>` continues to show page-level comments as before.


### Milestone 2: Add `comment add` subcommand

This milestone adds the `add` subcommand to the existing `comment` command. At the end, `notion-cli comment add <PAGE_ID> "text"` creates a page-level comment, `--block <BLOCK_ID>` creates an inline comment, `--discussion <DISCUSSION_ID>` replies to a thread, and `--stdin` reads text from standard input. The `--json` flag outputs the raw comment object.

**Types.** In `src/NotionCli/Commands/Comment/Types.hs`, add a new constructor `CommentAdd !CommentAddOpts` to the `CommentCommand` sum type. The `CommentAddOpts` record has these fields:

    data CommentAddOpts = CommentAddOpts
        { pageId     :: !(Maybe Text)   -- positional PAGE_ID_OR_ALIAS, optional for FZF
        , blockId    :: !(Maybe Text)   -- --block BLOCK_ID
        , discussionId :: !(Maybe Text) -- --discussion DISCUSSION_ID
        , commentText  :: !(Maybe Text) -- positional text argument
        , useStdin   :: !Bool           -- --stdin flag
        , jsonOutput :: !Bool           -- --json flag
        }

**Parser.** In `src/NotionCli/Commands/Comment/Parser.hs`, add a `commentAddParser` function and wire it into `commentCommandParser` under the `"add"` subcommand string. The parser accepts:

- An optional positional argument `PAGE_ID_OR_ALIAS` (same as `comment list`)
- `--block BLOCK_ID` as an optional named option
- `--discussion DISCUSSION_ID` as an optional named option
- An optional positional argument for the comment text
- `--stdin` as a switch
- `--json` as a switch

The two positional arguments (page ID and comment text) are both optional `Text` values parsed in order. The page ID comes first, then the comment text.

**RichText helper.** In `src/NotionCli/RichText.hs`, add `mkPlainRichText :: Text -> RichText` that constructs a single `RichText` value with type `"text"`, `defaultAnnotations`, no href, and a `TextContentWrapper` containing the text.

**Print helpers.** In `src/NotionCli/Commands/Comment/Print.hs`, add `printCreatedComment :: CommentObject -> IO ()` which prints a confirmation line like `Created comment <ID>: <text preview>`, and `printCreatedCommentJson :: CommentObject -> IO ()` which outputs the full comment as pretty-printed JSON.

**Handler.** In `src/NotionCli/Commands/Comment/Handler.hs`, add a `CommentAdd` case to the existing pattern match. The handler logic:

1. Resolve the page ID using `resolveWithFzf` (same as `CommentList`).
2. Read the comment body: if `useStdin` is true, read from `Data.Text.IO.getContents`; otherwise, require `commentText` and exit with an error if neither is provided.
3. Construct the `Parent`: if `blockId` is `Just bid`, use `BlockParent (UUID bid)`; otherwise use `PageParent (UUID resolvedPageId)`.
4. Construct the `CreateComment` payload with `parent`, `richText = Vector.singleton (mkPlainRichText body)`, and `discussionId = fmap UUID mDiscussionId`.
5. Call `createComment methods payload`.
6. Print the result using `printCreatedComment` or `printCreatedCommentJson` depending on the `jsonOutput` flag.

**Build and format.** Run `cabal build` and `nix fmt` to verify compilation and formatting.


## Concrete Steps

All commands are run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

**Milestone 1 steps:**

**Step 1a — Edit Types.hs.** Add `blockId :: !(Maybe Text)` to the `CommentListOpts` record.

**Step 1b — Edit Parser.hs.** Add a `--block BLOCK_ID` option to `commentListParser` using `optional (Text.pack <$> strOption (long "block" <> metavar "BLOCK_ID" <> help "List comments on a specific block"))`.

**Step 1c — Edit Handler.hs.** In the `CommentList` case, extract the `blockId` field. When it is `Just bid`, use `UUID bid` as the ID passed to `listComments` instead of the resolved page UUID. When `Nothing`, keep existing behavior.

**Step 1d — Build and verify.**

    cabal build
    cabal run notion-cli -- comment list --help

Expected: `--block BLOCK_ID` appears in help output.

**Milestone 2 steps:**

**Step 2a — Edit Types.hs.** Add the `CommentAdd` constructor and `CommentAddOpts` record. After editing, the file should export `CommentAddOpts (..)` alongside the existing exports.

**Step 2b — Edit Parser.hs.** Add the `commentAddParser` and register it with `commentCommandParser`. The parser structure mirrors `commentListParser` but with additional options.

**Step 2c — Edit RichText.hs.** Add `mkPlainRichText` to the export list and define it. This requires importing `Notion.V1.RichText` types (`RichText(..)`, `RichTextContent(..)`, `TextContent(..)`, `Annotations`, `defaultAnnotations`).

**Step 2d — Edit Print.hs.** Add `printCreatedComment` and `printCreatedCommentJson` to the export list and define them. They use the existing `extractCommentText` and `commentToJson` helpers.

**Step 2e — Edit Handler.hs.** Add the `CommentAdd` case. This requires importing `mkPlainRichText` from `NotionCli.RichText`, `Data.Text.IO` for stdin, `Data.Vector` for `singleton`, `Notion.V1.Comments (CreateComment(..))`, and `Notion.V1.Common (Parent(..))`.

**Step 2f — Build.**

    cabal build

Expected: successful compilation with no errors. Warnings about unused imports are acceptable during development but should be resolved.

**Step 2g — Format.**

    nix fmt

Expected: no formatting changes, or automatic reformatting applied.

**Step 2h — Verify help.**

    cabal run notion-cli -- comment --help

Expected output includes both `list` and `add` subcommands:

    Available commands:
      list                     List comments on a page or block
      add                      Add a comment to a page or block

    cabal run notion-cli -- comment add --help

Expected output shows the positional arguments and all flags.

**Step 2i — Test page-level comment.**

    cabal run notion-cli -- comment add <SOME_PAGE_ID> "Test comment from CLI"

Expected: prints `Created comment <UUID>: Test comment from CLI`

**Step 2j — Test with `--json`.**

    cabal run notion-cli -- comment add <SOME_PAGE_ID> "JSON test" --json

Expected: prints the full JSON comment object with `id`, `discussion_id`, `created_time`, etc.


## Validation and Acceptance

The feature is complete when all of the following hold:

**Reading comments (Milestone 1):**

1. `notion-cli comment list <PAGE_ID>` lists page-level comments (unchanged behavior).

2. `notion-cli comment list <PAGE_ID> --block <BLOCK_ID>` lists inline comments on the specified block. If no comments exist on that block, prints "No comments found."

3. `notion-cli comment list <PAGE_ID> --block <BLOCK_ID> --json` outputs block comments as JSON.

**Creating comments (Milestone 2):**

4. `notion-cli comment add <PAGE_ID> "text"` creates a page-level comment and prints a confirmation. Verifiable by running `notion-cli comment list <PAGE_ID>` afterwards and seeing the new comment.

5. `notion-cli comment add --block <BLOCK_ID> "text"` creates an inline comment on the specified block. The positional page ID argument is still required for consistency but the block ID determines the parent.

6. `notion-cli comment add --discussion <DISCUSSION_ID> <PAGE_ID> "reply text"` replies to an existing discussion thread. The discussion ID can be obtained from `notion-cli comment list <PAGE_ID> --json`.

7. `echo "piped text" | notion-cli comment add <PAGE_ID> --stdin` reads comment text from standard input.

8. The `--json` flag outputs the full `CommentObject` as pretty-printed JSON for all creation modes.

9. Running `notion-cli comment add` with no text and no `--stdin` flag prints an error message and exits with a non-zero status.

10. `cabal build` succeeds with no errors. `nix fmt` produces no changes.


## Idempotence and Recovery

All steps are idempotent from an editing perspective — re-running file edits produces the same result. Comment creation via the Notion API is _not_ idempotent (each call creates a new comment), so test invocations will leave comments on the target page. This is expected and comments can be deleted from the Notion UI if needed.

If the build fails after partial edits, the error messages from GHC will indicate which module has issues. Each file can be re-edited independently.


## Interfaces and Dependencies

**External library: `notion-client` (>=0.6.0.0 && <0.7).** Already declared in `notion-cli.cabal`. No version change needed.

**Modules used from `notion-client`:**

- `Notion.V1` — `Methods(..)` record with `createComment` field
- `Notion.V1.Comments` — `CreateComment(..)`, `CommentObject(..)`
- `Notion.V1.Common` — `UUID(..)`, `Parent(..)`
- `Notion.V1.RichText` — `RichText(..)`, `RichTextContent(..)`, `TextContent(..)`, `defaultAnnotations`

**New function in `src/NotionCli/RichText.hs`:**

    mkPlainRichText :: Text -> RichText

Constructs a `RichText` value representing unformatted text, suitable for use in comment creation payloads.

**New types in `src/NotionCli/Commands/Comment/Types.hs`:**

    data CommentAddOpts = CommentAddOpts
        { pageId       :: !(Maybe Text)
        , blockId      :: !(Maybe Text)
        , discussionId :: !(Maybe Text)
        , commentText  :: !(Maybe Text)
        , useStdin     :: !Bool
        , jsonOutput   :: !Bool
        }

**New functions in `src/NotionCli/Commands/Comment/Print.hs`:**

    printCreatedComment :: CommentObject -> IO ()
    printCreatedCommentJson :: CommentObject -> IO ()

**Modified types:**

- `CommentListOpts` in `src/NotionCli/Commands/Comment/Types.hs` — gains `blockId :: !(Maybe Text)` field

**Modified functions:**

- `commentListParser` in `src/NotionCli/Commands/Comment/Parser.hs` — gains `--block` option
- `commentCommandParser` in `src/NotionCli/Commands/Comment/Parser.hs` — gains an `"add"` subcommand
- `handleCommentCommand` in `src/NotionCli/Commands/Comment/Handler.hs` — `CommentList` case updated to use block ID when provided; gains a `CommentAdd` case
