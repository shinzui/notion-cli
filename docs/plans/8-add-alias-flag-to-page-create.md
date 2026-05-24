---
id: 8
slug: add-alias-flag-to-page-create
title: "Add --alias flag to page create command"
kind: exec-plan
created_at: 2026-03-30T15:48:13Z
intention: "intention_01kmznzynxe6q8w1nad2bdadbq"
---


# Add --alias flag to page create command

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can pass `--alias KEY` (and optionally `--alias-description DESC`)
when creating a page to automatically register an alias for the newly created page in a
single command. Today, creating a page and aliasing it requires two separate invocations:

```bash
notion-cli page create --database mydb --title "Sprint 42"
# copy the page ID from output…
notion-cli alias set sprint-42 --page <page-id>
```

After this change:

```bash
notion-cli page create --database mydb --title "Sprint 42" --alias sprint-42
```

If `--alias` is provided without an explicit key, the title is automatically slugified
(e.g. "Sprint 42" → `sprint-42`). This mirrors the existing slug-generation behavior
in `notion-cli alias set --search`.


## Progress

- [x] Add `aliasKey` and `autoAlias` fields to `PageCreateOpts` in `src/NotionCli/Commands/Page/Types.hs` (2026-03-30)
- [x] Add `--alias` and `--auto-alias` option parsers to `pageCreateParser` in `src/NotionCli/Commands/Page/Parser.hs` (2026-03-30)
- [x] Extend the `PageCreate` handler in `src/NotionCli/Commands/Page/Handler.hs` to create an alias after successful page creation (2026-03-30)
- [x] Add new imports (`NotionCli.Alias`, `NotionCli.Alias.Slug`, `NotionCli.Pretty`, `Data.Foldable`) to the handler module (2026-03-30)
- [x] Verify the project builds with `cabal build` (2026-03-30)
- [x] Manually test: create a page with `--alias`, confirm alias is usable (2026-03-30)
- [x] Manually test: create a page with `--auto-alias`, confirm slug-derived alias (2026-03-30)
- [x] Manually test: create a page without `--alias`, confirm existing behavior unchanged (2026-03-30)
- [x] Manually test: both `--alias` and `--auto-alias` together, confirm `--alias` takes precedence (2026-03-30)


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Use `--alias` as an optional flag that accepts an optional key argument, rather than a boolean `--with-alias` flag.
  Rationale: This gives users control over the alias key while still allowing auto-slugification when no key is given. Matches the flexibility of `alias set` which also supports both explicit keys and auto-derived keys.
  Date: 2026-03-30

- Decision: Use `optional` wrapping for the alias flag rather than making it a `Maybe (Maybe Text)` with a separate boolean.
  Rationale: optparse-applicative's `optional` combinator cleanly represents "flag not given" (Nothing) vs. "flag given with value" (Just key). For the case of "flag given without value" (auto-derive from title), we use an explicit empty-string sentinel or a separate `--alias` switch. After review, the cleanest approach is: `--alias [KEY]` where KEY defaults to the slugified title if omitted. However, optparse-applicative doesn't natively support truly optional option arguments. Instead, we use two flags: `--alias KEY` (explicit key) and `--auto-alias` (derive from title). *Update:* After further consideration, the simplest approach is a single `--alias` option that takes `Maybe Text`. When the flag is absent, no alias is created. When present with a value, that value is used as the key. To support auto-derivation, we allow `--alias ""` or simply provide `--alias` with the title-derived slug as default. The cleanest implementation: `--alias` takes an optional string argument; if absent entirely → no alias; if present without argument → derive from title; if present with argument → use as key. We implement this using `optional (strOption ...)` for the explicit-key path, plus a `--auto-alias` switch for the derive-from-title path.
  Date: 2026-03-30

- Decision: Final flag design — a single `--alias` option taking `Maybe Text` where `Nothing` means no alias, `Just key` means use that key. Separately, a `--auto-alias` switch that derives the key from the title using `toSlug`. If both are given, `--alias` takes precedence.
  Rationale: Keeps the interface simple and composable. Users who want a specific key use `--alias my-key`. Users who want auto-naming use `--auto-alias`. This avoids the complexity of optional option arguments which optparse-applicative doesn't support well.
  Date: 2026-03-30


## Outcomes & Retrospective

All acceptance criteria met. Four live tests passed against the Notion API:

1. `--alias test-alias-flag` → alias created, verified via `alias get` and `page get`
2. `--auto-alias` with title "Auto Alias Test Page" → slug `auto-alias-test-page` created
3. No flags → no alias line in output, backward compatible
4. Both `--alias custom-key --auto-alias` → `custom-key` used (explicit wins)

Implementation required no new dependencies — reused existing `NotionCli.Alias`, `NotionCli.Alias.Slug`, and `NotionCli.Pretty` modules. Added `Data.Foldable (for_)` import since the handler didn't use the custom Prelude.


## Context and Orientation

### Project overview

This is a Haskell CLI tool (`notion-cli`) for interacting with the Notion API. It uses
GHC2024, `optparse-applicative` for CLI parsing, and follows a consistent command pattern:
Types → Parser → Handler, with a thin re-export module per command.

### Key files for this change

- **`src/NotionCli/Commands/Page/Types.hs`** — Defines `PageCreateOpts` (the options record
  for `page create`) and `ParentRef`. This is where we add new fields.

- **`src/NotionCli/Commands/Page/Parser.hs`** — Defines `pageCreateParser :: Parser PageCreateOpts`
  which builds the optparse-applicative parser. This is where we add new `--alias` and
  `--auto-alias` flags.

- **`src/NotionCli/Commands/Page/Handler.hs`** — Defines `handlePageCommand` which contains
  the `PageCreate` case (lines 43–72). After calling `createPage methods request` and
  receiving the `PageObject` with its `id` and `url`, this is where we add alias creation
  logic.

- **`src/NotionCli/Alias/Db.hs`** — Provides `withAliasDb` and `setAlias` for persisting
  aliases to the SQLite database. `setAlias :: Connection -> Text -> Text -> ResourceType -> Text -> Maybe Text -> IO ()`
  takes (connection, workspace, key, resourceType, resourceId, description).

- **`src/NotionCli/Alias/Slug.hs`** — Provides `toSlug :: Text -> Text` which converts a
  title to a URL-friendly slug (lowercase, hyphens, no special chars).

- **`src/NotionCli/Alias/Types.hs`** — Defines `ResourceType` with `PageResource` constructor.

- **`src/NotionCli/Pretty.hs`** — Provides `bold :: Text -> Text` for terminal formatting.

### Existing page create flow

1. User runs: `notion-cli page create --database mydb --title "My Page"`
2. Parser produces `PageCreateOpts{parentRef = DatabaseRef "mydb", title = "My Page", markdownFile = Nothing}`
3. Handler resolves parent alias → UUID, builds title property, optionally reads markdown
4. Calls `createPage methods request` → receives `PageObject{id, url}`
5. Prints URL and page ID

### Alias creation pattern

The alias system stores `(key, workspace, resource_type, resource_id, description)` in
SQLite. To create a page alias programmatically:

```haskell
withAliasDb dir $ \conn ->
    setAlias conn workspaceName aliasKey PageResource pageIdText (Just description)
```

The `toSlug` function converts titles like "Sprint 42 Planning" → `"sprint-42-planning"`.


## Plan of Work

### Milestone 1: Add flag parsing and handler logic

This milestone adds the `--alias` and `--auto-alias` flags to `page create` and wires
alias creation into the handler. At the end, `cabal build` succeeds and the new flags
appear in `--help` output.

#### Step 1: Extend `PageCreateOpts` with alias fields

In `src/NotionCli/Commands/Page/Types.hs`, add two fields to `PageCreateOpts`:

```haskell
data PageCreateOpts = PageCreateOpts
    { parentRef :: !ParentRef
    , title :: !Text
    , markdownFile :: !(Maybe FilePath)
    , aliasKey :: !(Maybe Text)       -- NEW: explicit alias key via --alias
    , autoAlias :: !Bool              -- NEW: derive alias from title via --auto-alias
    }
```

#### Step 2: Add option parsers

In `src/NotionCli/Commands/Page/Parser.hs`, extend `pageCreateParser`:

```haskell
pageCreateParser :: Parser PageCreateOpts
pageCreateParser =
    PageCreateOpts
        <$> parentRefParser
        <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "The title for the new page"))
        <*> optional (strOption (long "markdown" <> metavar "FILE" <> help "Path to a markdown file for the page body"))
        <*> optional (Text.pack <$> strOption (long "alias" <> metavar "KEY" <> help "Create an alias for the new page with this key"))
        <*> switch (long "auto-alias" <> help "Automatically create an alias derived from the page title")
```

#### Step 3: Add alias creation to the handler

In `src/NotionCli/Commands/Page/Handler.hs`, after the existing print statements (lines 70–72),
add logic to create the alias:

```haskell
-- After: Text.putStrLn $ "Page ID: " <> pageIdText
let mAliasKey = case (aliasKey, autoAlias) of
        (Just k, _)     -> Just k          -- explicit --alias KEY wins
        (Nothing, True) -> Just (toSlug title) -- --auto-alias derives from title
        (Nothing, False) -> Nothing        -- no alias requested
forM_ mAliasKey $ \k -> do
    withAliasDb dir $ \conn ->
        setAlias conn (workspaceName config) k PageResource pageIdText Nothing
    Text.putStrLn $ "Alias " <> bold ("'" <> k <> "'") <> " created."
```

Add the necessary imports at the top of the handler module:

```haskell
import NotionCli.Alias (withAliasDb, setAlias)
import NotionCli.Alias.Types (ResourceType (..))  -- already imported
import NotionCli.Alias.Slug (toSlug)
import NotionCli.Pretty (bold)
```

Note: `ResourceType(..)` is already imported via `NotionCli.Alias.Types`. The handler
already imports `NotionCli.Alias.Resolve` and `NotionCli.Alias.Types`, so we only need
to add `NotionCli.Alias` (for `withAliasDb`, `setAlias`), `NotionCli.Alias.Slug` (for
`toSlug`), and `NotionCli.Pretty` (for `bold`).


## Concrete Steps

All commands run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`

### 1. Edit Types

File: `src/NotionCli/Commands/Page/Types.hs`

Add `aliasKey` and `autoAlias` fields to `PageCreateOpts`.

### 2. Edit Parser

File: `src/NotionCli/Commands/Page/Parser.hs`

Add `--alias KEY` and `--auto-alias` flags to `pageCreateParser`.

### 3. Edit Handler

File: `src/NotionCli/Commands/Page/Handler.hs`

- Add imports for `NotionCli.Alias`, `NotionCli.Alias.Slug`, `NotionCli.Pretty`
- Destructure the new fields from `PageCreateOpts`
- After page creation output, conditionally create alias and print confirmation

### 4. Build

```bash
cabal build
```

Expected: compilation succeeds with no errors.

### 5. Verify help output

```bash
cabal run notion-cli -- page create --help
```

Expected output includes:

```
  --alias KEY              Create an alias for the new page with this key
  --auto-alias             Automatically create an alias derived from the page title
```


## Validation and Acceptance

### Test 1: Page create with explicit alias

```bash
notion-cli page create --database <db-id-or-alias> --title "Test Page" --alias test-page
```

Expected output:
```
Created page: https://www.notion.so/...
Page ID: <uuid>
Alias 'test-page' created.
```

Verify alias works:
```bash
notion-cli page get test-page
```

### Test 2: Page create with auto-alias

```bash
notion-cli page create --database <db-id-or-alias> --title "My Important Document" --auto-alias
```

Expected output:
```
Created page: https://www.notion.so/...
Page ID: <uuid>
Alias 'my-important-document' created.
```

Verify:
```bash
notion-cli alias get my-important-document
```

### Test 3: Page create without alias (regression)

```bash
notion-cli page create --database <db-id-or-alias> --title "No Alias Page"
```

Expected output (unchanged from current behavior):
```
Created page: https://www.notion.so/...
Page ID: <uuid>
```

No alias should be created.

### Test 4: Both flags (--alias wins)

```bash
notion-cli page create --database <db-id-or-alias> --title "Both Flags" --alias custom-key --auto-alias
```

Expected: alias is created with key `custom-key`, not `both-flags`.


## Idempotence and Recovery

- All edits are additive (new fields, new parser combinators, new handler logic). No
  existing behavior is removed or altered.
- If a page is created but the alias step fails (e.g., SQLite error), the page still
  exists in Notion. The user can manually create the alias afterward with
  `notion-cli alias set KEY --page PAGE_ID`.
- `setAlias` uses `INSERT OR REPLACE`, so re-running with the same alias key overwrites
  safely — no unique constraint violations.
- The build step (`cabal build`) is fully idempotent.


## Interfaces and Dependencies

### Existing interfaces used (no new dependencies)

From `src/NotionCli/Alias/Db.hs`:

```haskell
withAliasDb :: FilePath -> (Connection -> IO a) -> IO a
setAlias :: Connection -> Text -> Text -> ResourceType -> Text -> Maybe Text -> IO ()
```

From `src/NotionCli/Alias/Slug.hs`:

```haskell
toSlug :: Text -> Text
```

From `src/NotionCli/Pretty.hs`:

```haskell
bold :: Text -> Text
```

From `src/NotionCli/Alias/Types.hs` (already imported in handler):

```haskell
data ResourceType = PageResource | DatabaseResource | DataSourceResource
```

### Modified interfaces

In `src/NotionCli/Commands/Page/Types.hs`:

```haskell
data PageCreateOpts = PageCreateOpts
    { parentRef :: !ParentRef
    , title :: !Text
    , markdownFile :: !(Maybe FilePath)
    , aliasKey :: !(Maybe Text)
    , autoAlias :: !Bool
    }
    deriving stock (Show, Generic)
```

No new library dependencies are introduced. All required modules (`NotionCli.Alias`,
`NotionCli.Alias.Slug`, `NotionCli.Pretty`) are already part of the project.
