---
id: 27
slug: resolve-comments-skill
title: "Add resolve-comments skill to notion-kit"
kind: exec-plan
created_at: 2026-04-06T23:59:11Z
intention: "intention_01knjjnswyepdbmymxcfpj4a7t"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Verified installation from the current notion-kit manifest and completed the outcomes."
---


# Add resolve-comments skill to notion-kit

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can invoke a `/resolve-comments` skill in a Claude Code session
to process unresolved conversations on a Notion page. The skill reads the full page for
context, fetches all comments (both page-level and inline/block-level), groups them into
conversation threads by `discussion_id`, and walks the user through each conversation
interactively. For each conversation it identifies the target block, explains what the
commenter is requesting, asks clarifying questions via `AskUserQuestion` when the intent
is ambiguous, proposes a concrete edit, confirms with the user before making any change,
and then applies the update via `ntn block update`. The goal is to turn a page's comment
backlog into resolved edits in a guided, safe workflow.


## Progress

- [x] Milestone 1: Enhance `ntn comment list --json` to include the `parent` field (2026-04-06)
  - [x] Update `commentToJson` in `src/NotionCli/Commands/Comment/Print.hs` (2026-04-06)
  - [x] Build and format pass (2026-04-06)
- [x] Milestone 2: Create the `resolve-comments` skill in notion-kit (`mori://shinzui/notion-kit`) (2026-04-06)
  - [x] Create `skills/resolve-comments/SKILL.md` (2026-04-06)
  - [x] Update `kit.json` to register the new skill (2026-04-06)
  - [x] Verify skill installs correctly with `ntn kit install resolve-comments --project` (2026-09-15: installed into an isolated temporary project).


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Use `ntn` CLI commands rather than MCP tools for Notion API access
  Rationale: Skills installed via `ntn kit install` run in Claude Code sessions
  launched by `ntn agent assist`, which restricts tools to `Read`, `Edit`, `Write`,
  `Bash(ntn *)`, `Bash(cat *)`, `Bash(echo *)`. MCP tools may not be available.
  The `ntn` CLI is always available and provides structured JSON output.
  Date: 2026-04-06

- Decision: Enhance `ntn comment list --json` to include the `parent` field before
  building the skill
  Rationale: The current `commentToJson` function in `Print.hs` omits the `parent`
  field. Without it, the skill cannot determine which block each comment thread belongs
  to. The `parent` field (with `type`, `page_id` or `block_id`) is available on every
  `CommentObject` and `Parent` already has a `ToJSON` instance.
  Date: 2026-04-06

- Decision: Skill is a pure SKILL.md (no helper scripts)
  Rationale: The workflow is entirely interactive — Claude reads data via `ntn` CLI,
  reasons about comments, and uses `AskUserQuestion` for confirmation. No batch
  processing or data transformation that would benefit from a script.
  Date: 2026-04-06


## Outcomes & Retrospective

Both repositories contain the intended delivery: `ntn comment list --json` includes the comment
parent, and the notion-kit manifest publishes `resolve-comments`. On 2026-09-15 the current `ntn`
successfully installed that skill into an isolated project, and the repository flake check passed
all 202 tests. The external repository is not yet registered in Mori; its intended project URI is
`mori://shinzui/notion-kit`, with artifact-level URI coverage pending. Until then, its relevant
project-relative files are `skills/resolve-comments/SKILL.md` and `kit.json`.


## Context and Orientation

### Repositories involved

- **notion-cli** (`/Users/shinzui/Keikaku/bokuno/notion-cli`): The Haskell CLI tool
  `ntn` that wraps the Notion API. This is where Milestone 1 (comment JSON enhancement)
  happens.
- **notion-kit** (`mori://shinzui/notion-kit`; registry entry pending): The distributable
  skills/agents kit. Milestone 2 lives in project-relative files
  `skills/resolve-comments/SKILL.md` and `kit.json`.

### Relevant CLI commands

| Command | Purpose |
|---------|---------|
| `ntn page get PAGE --markdown` | Retrieve full page content as markdown |
| `ntn page get PAGE --json` | Retrieve full page as JSON (properties + blocks) |
| `ntn block children PAGE --json` | List all child blocks with IDs and content |
| `ntn block get BLOCK_ID --json` | Retrieve a single block with metadata |
| `ntn block update BLOCK_ID "text"` | Update a text-bearing block's content |
| `ntn comment list PAGE --json` | List page-level comments as JSON |
| `ntn comment list PAGE --block BLOCK_ID --json` | List inline comments on a specific block |

### Comment data model

- **CommentObject** fields (from `notion-client`): `id`, `parent`, `discussionId`,
  `createdTime`, `lastEditedTime`, `createdBy`, `richText`, `attachments`,
  `displayName`, `object`.
- **Parent** is a sum type: `PageParent {pageId}` | `BlockParent {blockId}` | others.
- **`discussion_id`** groups comments into conversation threads. All replies in a thread
  share the same `discussion_id`.
- The current `commentToJson` in `src/NotionCli/Commands/Comment/Print.hs` serializes
  `id`, `discussion_id`, `created_time`, `created_by`, and `text` — but **omits
  `parent`**.

### Key source files (notion-cli)

- `src/NotionCli/Commands/Comment/Print.hs` — `commentToJson` function (line 48) that
  needs the `parent` field added.
- `src/NotionCli/Commands/Comment/Handler.hs` — Comment command dispatch.
- `src/NotionCli/Commands/Block/Handler.hs` — Block CRUD operations, including
  `updateBlockContent` (line 189).

### Key source files (`mori://shinzui/notion-kit`)

- `skills/zettelkasten-links/SKILL.md` — Example skill with frontmatter convention
  (`name`, `description`, `argument-hint`, `user-invocable`).
- `kit.json` — Skill manifest registry (version 1, skills array with `name`,
  `description`, `path`, `files`).

### Notion API behavior note

The Notion `listComments` endpoint, when called with a page ID, returns **page-level**
comments. Block-level (inline) comments require querying with the specific block ID via
`--block`. During implementation, verify whether calling with the page ID also returns
inline comments — the API documentation is ambiguous. If it does not, the skill will
need to iterate over blocks to discover inline comments.


## Plan of Work

### Milestone 1: Enhance comment JSON output

**Scope**: Add the `parent` field to the JSON output of `ntn comment list --json`.

**File**: `src/NotionCli/Commands/Comment/Print.hs`

In the `commentToJson` function (line 48), the `CommentObject` is destructured but
`parent` is not included in the output object. Add it:

```haskell
commentToJson :: CommentObject -> Value
commentToJson CommentObject{id = commentId, parent, createdTime, createdBy, richText, discussionId} =
    let UserReference{id = UUID userId} = createdBy
     in Aeson.object
            [ ("id", Aeson.toJSON commentId)
            , ("parent", Aeson.toJSON parent)
            , ("discussion_id", Aeson.toJSON discussionId)
            , ("created_time", String $ formatTimestamp createdTime)
            , ("created_by", String userId)
            , ("text", String $ extractCommentText richText)
            ]
```

The `Parent` type already has a `ToJSON` instance in `Notion.V1.Common` (line 87) that
serializes to `{"type": "block_id", "block_id": "..."}` or
`{"type": "page_id", "page_id": "..."}`.

**What exists at the end**: `ntn comment list PAGE --json` returns comment objects with a
`parent` field indicating `page_id` or `block_id`.

**Verification**: Run `ntn comment list <page-with-inline-comments> --json` and confirm
the output includes `"parent": {"type": "block_id", "block_id": "..."}` for inline
comments.

### Milestone 2: Create the resolve-comments skill

**Scope**: Create project-relative `skills/resolve-comments/SKILL.md` in `mori://shinzui/notion-kit`
and register it in `kit.json`.

The skill instructs Claude Code to follow this workflow:

1. **Read the full page** — Run `ntn page get PAGE --markdown` to understand the page's
   content, structure, and context.

2. **Fetch all blocks** — Run `ntn block children PAGE --json` to get block IDs and
   their content.

3. **Fetch page-level comments** — Run `ntn comment list PAGE --json` to get all
   page-level comment threads.

4. **Discover inline comments** — For each block from step 2, run
   `ntn comment list PAGE --block BLOCK_ID --json` to find block-level discussions.
   (If step 3 already returns inline comments, skip per-block queries — discover this
   during implementation.)

5. **Group into conversations** — Group comments by `discussion_id` to form threads.
   Associate each thread with its parent (page or specific block).

6. **Process each conversation** — For each conversation thread:
   a. Present the conversation context: the block content and the comment thread.
   b. Analyze what change is being requested.
   c. If the intent is unclear, use `AskUserQuestion` to ask the user for clarification.
   d. Propose a specific edit to the block.
   e. Use `AskUserQuestion` to confirm the proposed change before applying.
   f. If confirmed, run `ntn block update BLOCK_ID "new content"` to apply the edit.
   g. Report the result.

7. **Summary** — After processing all conversations, provide a summary of changes made
   and any conversations that were skipped.

**Files to create**:
- `skills/resolve-comments/SKILL.md` — Skill manifest and instructions.

**Files to update**:
- `kit.json` — Add the new skill entry to the `skills` array.


## Concrete Steps

### Milestone 1

Working directory: `/Users/shinzui/Keikaku/bokuno/notion-cli`

1. Edit `src/NotionCli/Commands/Comment/Print.hs`:
   - In `commentToJson` (line 48), add `parent` to the destructure pattern and include
     `("parent", Aeson.toJSON parent)` in the Aeson.object list.

2. Build and verify:
   ```bash
   nix build
   ```
   Expected: clean build, no errors.

3. Test the output:
   ```bash
   ntn comment list <page-id-with-comments> --json
   ```
   Expected: Each comment object in the JSON output now includes a `"parent"` field.

4. Format:
   ```bash
   nix fmt
   ```

5. Commit.

### Milestone 2

Working project: `mori://shinzui/notion-kit` (artifact-level registry coverage pending).

1. Create directory `skills/resolve-comments/`.

2. Write `skills/resolve-comments/SKILL.md` with:
   - Frontmatter: `name: resolve-comments`, `description`, `argument-hint: <page_id_or_alias>`,
     `user-invocable: true`.
   - Full instructions for Claude Code covering the workflow described in Plan of Work.

3. Update `kit.json`:
   - Add to the `skills` array:
     ```json
     {
       "name": "resolve-comments",
       "description": "Resolve page comment conversations by reviewing and updating blocks",
       "path": "skills/resolve-comments",
       "files": ["SKILL.md"]
     }
     ```

4. Verify installation:
   ```bash
   ntn kit install resolve-comments
   ```

5. Commit.


## Validation and Acceptance

### Milestone 1 acceptance

- `ntn comment list PAGE --json` output includes `"parent"` on every comment object.
- For a page-level comment: `"parent": {"type": "page_id", "page_id": "<uuid>"}`.
- For an inline comment on a block: `"parent": {"type": "block_id", "block_id": "<uuid>"}`.
- Build passes with `nix build`.
- Code is formatted with `nix fmt`.

### Milestone 2 acceptance

- `skills/resolve-comments/SKILL.md` exists with valid frontmatter and complete
  instructions.
- `kit.json` includes the `resolve-comments` entry.
- `ntn kit install resolve-comments` succeeds.
- In a Claude Code session, invoking `/resolve-comments <page-id>` triggers the skill
  and Claude follows the workflow: reads the page, fetches comments, processes each
  conversation, asks for confirmation via `AskUserQuestion`, and updates blocks only
  after explicit approval.


## Idempotence and Recovery

- **Milestone 1**: The edit to `commentToJson` is additive — adding a new field to the
  JSON object. It does not change existing fields. Safe to re-apply.
- **Milestone 2**: File creation is idempotent — writing the same SKILL.md again produces
  the same result. `kit.json` update is a single entry addition.
- **Block updates**: Each `ntn block update` replaces the block's entire text content.
  If the skill is interrupted mid-way, some blocks may be updated and others not. The
  user can re-run the skill — it will re-read all comments and only propose changes for
  blocks that still need updating. The `AskUserQuestion` confirmation step prevents
  accidental re-application.


## Interfaces and Dependencies

### notion-cli (Milestone 1)

In `src/NotionCli/Commands/Comment/Print.hs`, the existing function signature is unchanged:

    commentToJson :: CommentObject -> Value

The only change is to the returned `Value` — it gains a `"parent"` key.

Dependencies used: `Notion.V1.Comments (CommentObject(..))`, `Notion.V1.Common (Parent)`,
`Data.Aeson (toJSON)`. All already imported or easily added.

### `mori://shinzui/notion-kit` (Milestone 2)

No code dependencies. The skill is a SKILL.md document that instructs Claude Code.
It depends on:
- `ntn` CLI being available in `$PATH` (guaranteed in `ntn agent assist` sessions).
- `AskUserQuestion` tool being available in the Claude Code session.
- The `parent` field being present in `ntn comment list --json` output (Milestone 1).


Revision note (2026-09-15): Verified a real isolated project-scope installation, filled the
retrospective, and replaced durable absolute cross-repository references with the intended
`mori://shinzui/notion-kit` project URI plus project-relative paths while registry coverage is
pending.
