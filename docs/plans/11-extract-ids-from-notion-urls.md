---
id: 11
slug: extract-ids-from-notion-urls
title: "Extract IDs from Notion Share URLs"
kind: exec-plan
created_at: 2026-03-30T20:53:33Z
intention: "intention_01kn06bg14eq28tcfvsv8jpm7g"
---


# Extract IDs from Notion Share URLs

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Every command that accepts a `PAGE_ID`, `DATABASE_ID`, or `DATA_SOURCE_ID` should also accept
a Notion share URL. Instead of manually extracting the 32-character hex ID from a URL like:

```
https://www.notion.so/topagentnetwork/Notification-hub-channel-evolution-33301cd01a4981ddbdbbf0d845218d78?source=copy_link
```

the user can paste the URL directly:

```
notion-cli page get 'https://www.notion.so/topagentnetwork/Notification-hub-channel-evolution-33301cd01a4981ddbdbbf0d845218d78?source=copy_link'
notion-cli database get 'https://www.notion.so/ws/abc123def456789012345678abcdef01?v=xyz'
notion-cli alias set my-page --page 'https://www.notion.so/...'
```

The CLI transparently extracts the ID and uses it. This works for every command and flag
that currently accepts an ID or alias.


## Progress

- [x] Create `NotionCli.Url` module with URL-to-ID extraction logic. (2026-03-30)
- [x] Add `NotionCli.Url` to `notion-cli.cabal` exposed-modules. (2026-03-30)
- [x] Set up test infrastructure (hspec, test suite stanza, test directory). (2026-03-30)
- [x] Write comprehensive tests covering all Notion URL types (39 tests). (2026-03-30)
- [x] Integrate URL extraction into `resolveIdOrAlias` in `NotionCli.Alias.Resolve`. (2026-03-30)
- [x] Update help text in all parsers to mention URL support. (2026-03-30)
- [x] Run `nix fmt`, build, and verify all 39 tests pass. (2026-03-30)
- [ ] Manual validation with real Notion URLs.


## Surprises & Discoveries

- Pre-existing build failure in `src/NotionCli/Commands/Page/Print.hs` — type mismatch
  between `Value` and `Notion.V1.BlockContent.BlockContent`. This affects the full library
  build but is unrelated to this plan. Worked around by compiling the test suite directly
  against `src/` rather than depending on the `notion-cli` library.


## Decision Log

- Decision: Place URL extraction in `resolveIdOrAlias` rather than in each parser.
  Rationale: `resolveIdOrAlias` is the single resolution choke-point used by every command.
  Modifying it once covers all commands (page get, database get, comment list, alias set, etc.)
  and both positional arguments and `--page`/`--database`/`--data-source` flags. Parsers remain
  simple text acceptors.
  Date: 2026-03-30

- Decision: Use plain `Data.Text` operations for URL parsing — no new library dependency.
  Rationale: Notion URLs follow a predictable pattern. The extraction logic is: detect the
  `notion.so` host, strip query parameters, extract the last 32 hex characters from the path.
  This is straightforward text manipulation. Adding `network-uri` or similar would increase
  dependency surface for minimal benefit.
  Date: 2026-03-30

- Decision: Export `extractIdFromUrl` and `looksLikeNotionUrl` from the new module for
  potential future use (e.g., plan 9's link extraction) while keeping `looksLikeUUID` internal
  to `Resolve.hs`.
  Rationale: URL detection is a generally useful capability; UUID heuristics are specific to
  the alias resolution pipeline.
  Date: 2026-03-30


## Outcomes & Retrospective

Implementation complete. All code changes are in place:
- `NotionCli.Url` provides `looksLikeNotionUrl` and `extractIdFromUrl`
- `resolveIdOrAlias` now detects Notion URLs before falling back to alias lookup
- All 6 parser files updated with help text mentioning URL support
- 39 hspec tests covering pages, databases, database views, block links, notion.site,
  mixed case, query params, fragments, and failure cases — all passing
- Test infrastructure (hspec, test suite stanza) established for the project


## Context and Orientation

### Current resolution pipeline

When a user provides a string to any command (e.g. `notion-cli page get <INPUT>`):

1. **Parser** (`NotionCli.Commands.Page.Parser`) captures `<INPUT>` as `Maybe Text`.
2. **Handler** (`NotionCli.Commands.Page.Handler`) calls `resolveWithFzf` from
   `src/NotionCli/Fzf/AliasSelector.hs`.
3. `resolveWithFzf` delegates to `resolveIdOrAlias` in `src/NotionCli/Alias/Resolve.hs` when
   a value is present.
4. `resolveIdOrAlias` applies `looksLikeUUID`: if the input is 32 hex chars (or 36 with
   hyphens), it's returned as-is. Otherwise it's looked up in the alias database.
5. The resolved `Text` is wrapped as `UUID resolvedId` and passed to `notion-client` API
   methods.

All ID-accepting commands flow through this same pipeline.

### Key files

| File | Role |
|------|------|
| `src/NotionCli/Alias/Resolve.hs` | `resolveIdOrAlias`, `looksLikeUUID` — the single resolution choke-point |
| `src/NotionCli/Fzf/AliasSelector.hs` | `resolveWithFzf` — wraps `resolveIdOrAlias` with FZF fallback |
| `src/NotionCli/Commands/Page/Parser.hs` | Example parser: `PAGE_ID_OR_ALIAS` positional arg |
| `src/NotionCli/Commands/Page/Handler.hs` | Example handler: calls `resolveWithFzf` then API |
| `src/NotionCli/Commands/Database/Parser.hs` | `DATABASE_ID_OR_ALIAS` positional arg |
| `src/NotionCli/Commands/Alias/Parser.hs` | `--page`/`--database`/`--data-source` flags (raw IDs) |
| `notion-cli.cabal` | Module registration and dependencies |

### Notion URL formats

Notion share/copy-link URLs follow these patterns:

```
https://www.notion.so/<workspace-slug>/<title-slug>-<32-hex-id>?query=params
https://www.notion.so/<workspace-slug>/<32-hex-id>?v=<view-id>
https://notion.so/<workspace-slug>/<slug>-<32-hex-id>
https://www.notion.so/<32-hex-id>
```

The invariant is: the last path segment contains a 32-character hex ID as its suffix (possibly
preceded by a human-readable slug joined with hyphens). Query parameters are irrelevant for
ID extraction.

### Terms

- **Share URL**: The URL generated by Notion's "Copy link" action. Always hosted on `notion.so`.
- **32-hex-id**: A Notion object identifier — 32 hexadecimal characters, no hyphens. Example:
  `33301cd01a4981ddbdbbf0d845218d78`.
- **Alias**: A user-defined short name that maps to a resource ID in the local SQLite database.


## Plan of Work

### Milestone 1: URL extraction module

Create `src/NotionCli/Url.hs` with two public functions:

```haskell
looksLikeNotionUrl :: Text -> Bool
extractIdFromUrl :: Text -> Maybe Text
```

**`looksLikeNotionUrl`** returns `True` when the text starts with `https://www.notion.so/` or
`https://notion.so/`.

**`extractIdFromUrl`** performs:
1. Strip the query string (everything from `?` onward).
2. Strip any trailing `/`.
3. Take the last path segment (after the final `/`).
4. Take the last 32 characters of that segment.
5. Verify all 32 characters are hexadecimal.
6. Return `Just id` on success, `Nothing` on failure.

Register the module in `notion-cli.cabal` under `exposed-modules` in alphabetical order
(between `NotionCli.RichText` and `NotionCli.Version`).

### Milestone 2: Integrate into resolution pipeline

Modify `resolveIdOrAlias` in `src/NotionCli/Alias/Resolve.hs` to add a URL check between the
UUID check and the alias lookup:

```haskell
resolveIdOrAlias dir workspace expectedType keyOrId
    | looksLikeUUID keyOrId = pure keyOrId
    | looksLikeNotionUrl keyOrId =
        case extractIdFromUrl keyOrId of
            Just extractedId -> pure extractedId
            Nothing -> do
                hPutStrLn stderr $ "Error: Could not extract an ID from URL: " <> Text.unpack keyOrId
                exitFailure
    | otherwise = ... -- existing alias lookup
```

Add `import NotionCli.Url (extractIdFromUrl, looksLikeNotionUrl)` to the import block.

### Milestone 3: Update help text

Update the `help` strings in the parsers to indicate that URLs are accepted. Change
descriptions like `"The Notion page ID or alias"` to
`"A Notion page ID, alias, or share URL"`. Apply to:

- `src/NotionCli/Commands/Page/Parser.hs` — positional and `--page` flag
- `src/NotionCli/Commands/Database/Parser.hs` — positional and `--database` flag (if flag exists)
- `src/NotionCli/Commands/Comment/Parser.hs` — positional
- `src/NotionCli/Commands/DataSource/Parser.hs` — positional and flags
- `src/NotionCli/Commands/Alias/Parser.hs` — `--page`, `--database`, `--data-source` flags

### Milestone 4: Format, build, validate

Run `nix fmt`, then `cabal build`. Manually test with a real Notion URL.


## Concrete Steps

All commands assume working directory `/Users/shinzui/Keikaku/bokuno/notion-cli`.

### Step 1 — Create `src/NotionCli/Url.hs`

Write the new module (see Plan of Work, Milestone 1 for the logic).

### Step 2 — Register in cabal

In `notion-cli.cabal`, add `NotionCli.Url` to `exposed-modules` between `NotionCli.RichText`
and `NotionCli.Version`.

### Step 3 — Modify `src/NotionCli/Alias/Resolve.hs`

Add the `looksLikeNotionUrl` / `extractIdFromUrl` import and the new guard clause in
`resolveIdOrAlias`.

### Step 4 — Update help text in parsers

Edit each parser file listed in Milestone 3.

### Step 5 — Format and build

```
nix fmt
cabal build
```

Expected: clean build, no warnings related to the new module.

### Step 6 — Manual validation

```
notion-cli page get 'https://www.notion.so/topagentnetwork/Notification-hub-channel-evolution-33301cd01a4981ddbdbbf0d845218d78?source=copy_link'
```

Expected: retrieves the same page as `notion-cli page get 33301cd01a4981ddbdbbf0d845218d78`.


## Validation and Acceptance

1. **Build succeeds**: `cabal build` completes with no errors.
2. **URL input works**: Running a command with a full Notion share URL retrieves the correct
   resource, identical to passing the raw 32-hex ID.
3. **Raw IDs still work**: Existing usage with bare UUIDs (32 or 36 chars) is unaffected.
4. **Aliases still work**: Alias lookup still functions when input is neither a UUID nor a URL.
5. **Invalid URL handling**: A malformed `notion.so` URL (e.g., truncated) produces a clear
   error message and exits non-zero.
6. **All entry points covered**: The URL works whether passed as a positional argument
   (`page get <URL>`) or a flag (`--page <URL>`, `--database <URL>`, `--data-source <URL>`).


## Idempotence and Recovery

All steps are idempotent. The module creation and cabal edit can be re-run safely. The
`resolveIdOrAlias` change adds a pure guard clause with no side effects beyond the error path.
If the build breaks, delete `src/NotionCli/Url.hs`, revert changes to `Resolve.hs` and
`notion-cli.cabal`, and retry.


## Interfaces and Dependencies

No new library dependencies. Uses only `Data.Text` (already in scope via `NotionCli.Prelude`).

In `src/NotionCli/Url.hs`, define:

```haskell
module NotionCli.Url (
    looksLikeNotionUrl,
    extractIdFromUrl,
) where

looksLikeNotionUrl :: Text -> Bool
extractIdFromUrl :: Text -> Maybe Text
```

In `src/NotionCli/Alias/Resolve.hs`, the existing signature is unchanged:

```haskell
resolveIdOrAlias :: FilePath -> Text -> Maybe ResourceType -> Text -> IO Text
```

The `looksLikeUUID` and `isHexChar` helpers remain internal to `Resolve.hs`.
