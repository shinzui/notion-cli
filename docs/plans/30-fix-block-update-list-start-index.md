---
id: 30
slug: fix-block-update-list-start-index
title: "Fix ntn block update failing on numbered list items with list_start_index"
kind: exec-plan
created_at: 2026-04-09T23:57:20Z
---


# Fix `ntn block update` failing on numbered list items with `list_start_index`

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

`ntn block update` fails with a 400 validation error when updating a `numbered_list_item`
block that has a non-default `list_start_index` (i.e., numbered lists that don't start at 1).

The Notion API rejects `list_start_index` on PATCH requests because it is a read-only field
— it can be read from GET responses but must not be included in update payloads.

The root cause spans two layers:
1. **notion-client library**: `blockContentFields` serializes `list_start_index` unconditionally,
   and `BlockUpdate` reuses the same serialization path as block creation.
2. **notion-cli handler**: `Handler.hs` preserves `listStartIndex` when reconstructing the
   `NumberedListItemBlock` for update, passing it through to `BlockUpdate`.

**Error observed:**

```
$ ntn block update 33d01cd0-1a49-80dd-80fe-c7714c8904b5 "new text"
ntn: NotionError {
  status = 400,
  code = "validation_error",
  message = "body failed validation: body.numbered_list_item.list_start_index should be not present, instead was `2`."
}
```

**Expected behavior:** `ntn block update` should succeed on any numbered list item,
regardless of its `list_start_index` value. The update should only send writable fields
(`rich_text`, `color`, `children`) in the PATCH payload.


## Progress

### Milestone 0: Validate the bug
- [x] Confirm `list_start_index` is rejected on PATCH (2026-04-09: confirmed, 400 error)
- [x] Test whether `list_format` is also rejected on PATCH (2026-04-09: confirmed, also 400)
- [x] Confirm both fields are rejected on POST/create too (2026-04-09: confirmed, fully read-only)
- [x] Baseline update without read-only fields succeeds (2026-04-09: confirmed via CLI and raw API)
- [x] Determine full set of read-only fields: `list_start_index` AND `list_format`

### Milestone 1: Fix `BlockUpdate` serialization in notion-client
- [x] Add `stripReadOnlyFields` to `BlockContent.hs`, clear `listStartIndex` and `listFormat` (2026-04-09)
- [x] Update `ToJSON BlockUpdate` to call `stripReadOnlyFields` before serializing (2026-04-09)
- [x] Fix handler to set `listStartIndex = Nothing` and `listFormat = Nothing` in update (2026-04-09)
- [x] Format (`nix fmt` / `fourmolu`) (2026-04-09)
- [x] Build succeeds (`cabal build`, both repos) (2026-04-09)

### Milestone 2: Verify
- [x] GHCi test: `BlockUpdate` with `listStartIndex = Just 3, listFormat = Just Numbers` serializes without either field (2026-04-09)
- [x] CLI baseline: `ntn block update` succeeds on plain numbered list item (2026-04-09)
- [x] Manual verification: updated block with `list_format=roman` (33d99d8a-8dd8-8026), format preserved server-side (2026-04-09)
- [x] Regression: paragraph block update succeeds (2026-04-09)
- [x] Regression: quote block update succeeds (2026-04-09)
- [x] Regression: numbered list item (plain) update succeeds (2026-04-09)


## Surprises & Discoveries

### Code-level validation (2026-04-09)

Traced the full round-trip through code and confirmed the bug mechanism:

1. **Parsing**: `BlockContent.hs:808-814` — `FromJSON` parses `list_start_index` and `list_format`
   from GET responses into `NumberedListItemBlock{listStartIndex, listFormat}`.

2. **Handler passthrough**: `Handler.hs:206-208` — The update handler pattern-matches on
   `NumberedListItemBlock{color, listFormat, listStartIndex, children}` and reconstructs the
   block with all fields preserved, including `listStartIndex`.

3. **Serialization**: `BlockContent.hs:650-656` — `blockContentFields` emits both
   `list_start_index` and `list_format` when present via `maybe [] ...`.

4. **BlockUpdate**: `BlockContent.hs:965-968` — `ToJSON BlockUpdate` delegates directly to
   `blockContentFields` with no filtering.

**Resolved:** `list_format` follows the exact same code path as `list_start_index` and is
equally rejected by the API. Both fields are fully read-only — rejected on both PATCH (update)
and POST (create/append children). They exist only in GET responses.

### API validation results (2026-04-09)

Tested against the live Notion API:

| Test | Result | Error |
|------|--------|-------|
| PATCH with `list_start_index: 3` | 400 | `list_start_index should be not present, instead was \`3\`` |
| PATCH with `list_format: "letters"` | 400 | `list_format should be not present, instead was \`"letters"\`` |
| POST (append children) with `list_start_index: 5` | 400 | `list_start_index should be not present, instead was \`5\`` |
| POST (append children) with `list_format: "letters"` | 400 | `list_format should be not present, instead was \`"letters"\`` |
| PATCH with only `rich_text` + `color` | 200 | Success |
| `ntn block update` on plain numbered list | Success | N/A |

**Conclusion:** `stripReadOnlyFields` must clear both `listStartIndex` and `listFormat`.
Since both are also rejected on create, `blockContentFields` should never include them —
but the safer fix is still in `BlockUpdate` to avoid breaking the parse round-trip.


## Decision Log

- Decision: Add Milestone 0 (validation) before implementing the fix.
  Rationale: The plan assumes `list_start_index` is the only problematic field, but `list_format`
  follows the same serialization path and could be equally affected. Testing both fields
  before coding prevents a half-fix that misses `list_format`.
  Date: 2026-04-09

- Decision: `stripReadOnlyFields` must clear both `listStartIndex` AND `listFormat`.
  Rationale: Live API testing confirmed both fields are fully read-only — rejected on PATCH
  and POST. Both must be stripped in `BlockUpdate` serialization. Additionally, since both
  are rejected on create too, `blockContentFields` is also wrong to include them, but the
  safest fix is in `BlockUpdate` to preserve `blockContentFields` as a faithful serializer
  of the data type.
  Date: 2026-04-09


## Outcomes & Retrospective

**Outcome:** Fix complete and verified. `ntn block update` now succeeds on numbered list
items regardless of `list_start_index` or `list_format` values. Both read-only fields are
stripped at two levels: the notion-client `BlockUpdate` serializer and the CLI handler.

**Key finding:** The original plan only identified `list_start_index` as problematic.
Milestone 0 validation revealed `list_format` is equally read-only — without this step,
the fix would have been incomplete and blocks with non-default formats (letters, roman)
would have continued to fail.

**Lesson:** Both fields are also rejected on POST (create), not just PATCH. The
`blockContentFields` function includes them unconditionally, which means block creation
via the library would also fail if these fields were ever set. The current fix only
addresses `BlockUpdate`; a future cleanup could remove them from `blockContentFields`
entirely (they're only meaningful in parse/read direction).


## Context and Orientation

**The bug:** The Notion API's PATCH endpoint for blocks does not accept `list_start_index`.
This field is present in GET responses for numbered list items that don't start at 1 (e.g.,
a continuation list that starts at item 2). When `ntn block update` reads the existing block
and reconstructs a `NumberedListItemBlock` with the same `listStartIndex`, the `BlockUpdate`
serializer includes it in the JSON payload, causing the API to reject the request.

Blocks without `list_start_index` (or with it set to `Nothing`) update successfully because
the serializer's `maybe [] ...` produces no key-value pair.

**Key files:**

| File | Role |
|------|------|
| `src/NotionCli/Commands/Block/Handler.hs` (line 206-208) | CLI handler — reconstructs `NumberedListItemBlock` with `listStartIndex` preserved |
| `notion-client: src/Notion/V1/BlockContent.hs` (line 650-657) | `blockContentFields` — serializes `list_start_index` for numbered list items |
| `notion-client: src/Notion/V1/BlockContent.hs` (line 962-968) | `BlockUpdate` newtype — wraps `BlockContent` and delegates to `blockContentFields` |
| `notion-client: src/Notion/V1/BlockContent.hs` (line 434-441) | `NumberedListItemBlock` data constructor with `listStartIndex :: Maybe Natural` field |

**Reproduction:**

Any `numbered_list_item` block where `list_start_index` is set (non-default) will trigger
the error:

```bash
# This block has list_start_index: 2
ntn block get 33d01cd0-1a49-80dd-80fe-c7714c8904b5 --json | jq '.numbered_list_item.list_start_index'
# Returns: 2

ntn block update 33d01cd0-1a49-80dd-80fe-c7714c8904b5 "any new text"
# Fails with validation_error
```


## Plan of Work

### Milestone 0: Validate the bug and determine full scope

Before implementing any fix, confirm the exact set of fields that the Notion API rejects
on PATCH for `numbered_list_item` blocks. Two fields are serialized by `blockContentFields`
beyond the standard `rich_text`/`color`/`children`: `list_start_index` and `list_format`.

**Tests to run:**

1. Find (or create) a numbered list block with `list_start_index > 1`. Attempt
   `ntn block update <id> "test"` and confirm the 400 error with the exact message.

2. Find (or create) a numbered list block with a non-default `list_format` (e.g., `letters`
   or `roman`). Attempt `ntn block update <id> "test"` and check whether it also fails.

3. For completeness, attempt updating a numbered list block that has *neither*
   `list_start_index` nor `list_format` set — this should succeed (baseline).

The results determine whether `stripReadOnlyFields` needs to clear `listFormat` in addition
to `listStartIndex`.

### Approach: Strip read-only fields in `BlockUpdate` serialization

The cleanest fix is in the notion-client library's `BlockUpdate` `ToJSON` instance. Instead
of blindly delegating to `blockContentFields`, the `BlockUpdate` serializer should strip
fields that the Notion API considers read-only on updates.

This keeps `blockContentFields` accurate for block creation (where `list_start_index` may
be valid) while ensuring updates omit it.

The exact set of fields to strip will be determined by Milestone 0 validation.

### Milestone 1: Fix `BlockUpdate` serialization in notion-client

**File:** `notion-client: src/Notion/V1/BlockContent.hs`

**Option A (preferred):** Add a `blockUpdateFields` function that delegates to
`blockContentFields` but strips `list_start_index` from the inner object for
`NumberedListItemBlock`. Or, modify `BlockUpdate`'s `ToJSON` to clear `listStartIndex`
before serializing:

```haskell
instance ToJSON BlockUpdate where
  toJSON (BlockUpdate bc) =
    let bc' = stripReadOnlyFields bc
        (typeName, inner) = blockContentFields bc'
     in object [Key.fromText typeName .= inner]

-- | Clear fields that the Notion API rejects on PATCH /blocks/:id
stripReadOnlyFields :: BlockContent -> BlockContent
stripReadOnlyFields bc = case bc of
  NumberedListItemBlock {..} -> bc {listStartIndex = Nothing, listFormat = Nothing}
  _ -> bc
```

**Option B:** Fix only the CLI handler to set `listStartIndex = Nothing` when building
the update payload (line 208 of `Handler.hs`). Simpler but leaves the library unaware
of the API constraint.

### Milestone 2: Update CLI handler (if Option A is chosen, this becomes optional)

**File:** `src/NotionCli/Commands/Block/Handler.hs` (line 206-208)

As a belt-and-suspenders fix, also clear `listStartIndex` in the handler:

```haskell
NumberedListItemBlock{color, listFormat, children, ..} -> do
    rt <- requireNewRichText mBody
    Right $ NumberedListItemBlock{richText = rt, color, listFormat, listStartIndex = Nothing, children}
```


## Concrete Steps

All commands run from the respective repository roots.

### Milestone 0: Validation (in notion-cli: `/Users/shinzui/Keikaku/bokuno/notion-cli`)

0a. Find a numbered list block with `list_start_index > 1`:
    ```
    ntn block get <BLOCK_ID> --json | jq '.numbered_list_item.list_start_index'
    ```
    If no known block, create one in Notion by starting a numbered list at a non-1 index.

0b. Confirm the update fails:
    ```
    ntn block update <BLOCK_ID> "validation test"
    ```
    Expected: 400 error mentioning `list_start_index should be not present`.

0c. Find or create a block with non-default `list_format` (letters/roman):
    ```
    ntn block get <BLOCK_ID_WITH_FORMAT> --json | jq '.numbered_list_item.list_format'
    ```

0d. Test whether `list_format` is also rejected:
    ```
    ntn block update <BLOCK_ID_WITH_FORMAT> "format validation test"
    ```
    Record the result — success or failure with exact error message.

0e. Baseline: update a plain numbered list block (no `list_start_index`, no `list_format`):
    ```
    ntn block update <PLAIN_BLOCK_ID> "baseline test"
    ```
    Expected: succeeds.

### Milestone 1: Fix (in notion-client: `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`)

1. Edit `src/Notion/V1/BlockContent.hs`:
   - Add `stripReadOnlyFields` helper (scope determined by Milestone 0 results)
   - Update `ToJSON BlockUpdate` instance to use it

2. Format and build:
   ```
   nix fmt && nix build
   ```

### Milestone 1 continued (in notion-cli: `/Users/shinzui/Keikaku/bokuno/notion-cli`)

3. Edit `src/NotionCli/Commands/Block/Handler.hs`:
   - Set `listStartIndex = Nothing` in the `NumberedListItemBlock` update case (line 208)
   - If `list_format` is also read-only, set `listFormat = Nothing` as well

4. Format and build:
   ```
   nix fmt && nix build
   ```

### Milestone 2: Verify (in notion-cli)

5. Re-run the validation tests from Milestone 0:
   ```
   ntn block update <BLOCK_WITH_LIST_START_INDEX> "fixed test"
   ntn block update <BLOCK_WITH_FORMAT> "fixed format test"
   ntn block update <PLAIN_BLOCK_ID> "regression test"
   ```
   Expected: all succeed without validation errors.


## Validation and Acceptance

1. **Build succeeds:** `nix build` completes without errors in both repos.
2. **Update works (list_start_index):** `ntn block update` succeeds on a numbered list
   block with `list_start_index > 1`.
3. **Update works (list_format):** `ntn block update` succeeds on a numbered list block
   with a non-default `list_format` (if Milestone 0 confirms this is also rejected).
4. **No regression:** `ntn block update` still works on numbered list blocks without
   `list_start_index` or `list_format`, and on other block types (paragraphs, bulleted
   lists, to-dos, etc.).
5. **Read-only fields preserved:** After updating the text, `ntn block get --json` still
   shows the original `list_start_index` and `list_format` values (the API preserves them
   server-side; only the writable fields change).


## Idempotence and Recovery

All steps are idempotent. Edits can be reverted with `git checkout`. Building is always
safe to re-run.


## Interfaces and Dependencies

- `BlockContent` type (from `Notion.V1.BlockContent`) — add `stripReadOnlyFields` function
- `BlockUpdate` `ToJSON` instance — modify to use `stripReadOnlyFields`
- Exact scope of `stripReadOnlyFields` (which fields to clear) depends on Milestone 0 results
- No new dependencies required


## Revision History

- **2026-04-09:** Added Milestone 0 (bug validation) before the fix milestones. Code-level
  trace confirmed the bug mechanism across three layers. Identified `list_format` as a
  potentially affected field following the same serialization path — needs live API testing
  before the fix scope is finalized. Expanded Concrete Steps, Validation, and Progress
  sections accordingly.
