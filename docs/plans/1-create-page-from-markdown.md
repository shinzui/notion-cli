---
id: 1
slug: create-page-from-markdown
title: "Create a Notion page from a markdown file"
kind: exec-plan
created_at: 2026-03-29T23:52:47Z
intention: "intention_01kmxxrhdee15vc8nrjg9002x8"
---


# Create a Notion page from a markdown file

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, a user can run a command like `notion-cli page create --database my-db --title "My Page" --markdown notes.md` and have a new Notion page created whose body is populated from the contents of a local markdown file. Today `page create` only sets a title and creates an empty page. This feature closes the loop: users can author content locally in markdown and publish it to Notion in one step, leveraging the Notion API's native markdown ingestion (the `markdown` field on the `CreatePage` request body, available since API version `2026-03-11`).

The work is entirely within the `notion-cli` repository. The `notion-client` library at version 0.3.1.0 already supports the `markdown` field on `CreatePage` (it defaults to `Nothing` via `mkCreatePage`) and no changes are needed there.


## Progress

- [x] Step 1: Extend `PageCreateOpts` with an optional markdown file path. (2026-03-29)
- [x] Step 2: Update the parser to accept `--markdown FILE`. (2026-03-29)
- [x] Step 3: Update the handler to read the file and set the `markdown` field on the `CreatePage` request. (2026-03-29)
- [x] Step 4: Build and verify compilation. (2026-03-29)
- [x] Step 5: End-to-end validation against a real Notion workspace. (2026-03-29)


## Surprises & Discoveries

- The `CreatePage` and `PageMarkdown` types from `Notion.V1.Pages` both have a `markdown` field. With `DuplicateRecordFields` enabled, GHC cannot disambiguate a record update like `request{markdown = ...}` even with type annotations (the type-directed disambiguation is deprecated). The fix was to use `generic-lens` with `OverloadedLabels` (`& #markdown .~ mMarkdown`), which is already a project dependency and avoids the ambiguity entirely. The `PageMarkdown(..)` import was changed to not export field accessors, and the pattern match in the `PageGet` handler was updated to use the qualified `Pages.PageMarkdown{Pages.markdown = md}` pattern.


## Decision Log

- Decision: Use the `markdown` field on `CreatePage` rather than converting markdown to block children client-side.
  Rationale: The Notion API natively accepts a `markdown` field on `CreatePage` as of API version `2026-03-11`. Sending raw markdown is simpler, more maintainable, and leverages Notion's own parser which handles the full range of Notion-flavored markdown. The `notion-client` library already models this field (see `CreatePage.markdown` in `Notion.V1.Pages`). The API documentation states that the `markdown` field is an alternative to `children` — when `markdown` is provided, `children` must be absent (and vice versa). The smart constructor `mkCreatePage` sets both to `Nothing`, so setting only `markdown` is safe.
  Date: 2026-03-29

- Decision: Accept a file path (not stdin) for the `--markdown` flag.
  Rationale: A file path is the most common and explicit invocation pattern. Users who want to pipe from stdin can use process substitution (`--markdown <(some-command)`) or `/dev/stdin`. Starting with file-path-only keeps the implementation simple and avoids the ambiguity of detecting whether stdin is a terminal or a pipe.
  Date: 2026-03-29

- Decision: The `--markdown` flag is optional. When omitted, behavior is identical to today (title-only, empty page body).
  Rationale: Backward compatibility. Existing scripts and workflows that call `page create` without `--markdown` must continue to work unchanged.
  Date: 2026-03-29

- Decision: Read the title from the `--title` flag, not from the markdown document's front-matter or first heading.
  Rationale: Simplicity and predictability. The user explicitly provides the title via `--title`. Extracting titles from markdown would require parsing front-matter or heading conventions, introducing ambiguity. A future enhancement could add `--title-from-markdown` if users request it, but that is out of scope here.
  Date: 2026-03-29

- Decision: Add `--page` as a new parent reference option alongside `--database` and `--data-source`.
  Rationale: The Notion API supports creating child pages under a parent page via `PageParent`. This is a natural use case for markdown-based page creation (e.g., adding a sub-page to an existing page). The `Parent` type in `notion-client` already has a `PageParent` constructor. Adding it now rounds out the parent options and does not complicate the markdown feature.
  Date: 2026-03-29


## Outcomes & Retrospective

All milestones completed successfully on 2026-03-29. The feature works end-to-end.

Key outcomes:
- `notion-cli page create --database <id> --title "..." --markdown <file>` creates a page with full markdown body content. Headings, bold, inline code, code blocks with language annotations, lists, and blockquotes all render correctly in Notion.
- `--page` parent option works for creating child pages under existing pages.
- Backward compatibility preserved: omitting `--markdown` creates a title-only page as before.
- Missing file produces a clear `does not exist` IOError.
- Used `generic-lens` with `OverloadedLabels` to work around `DuplicateRecordFields` ambiguity when setting the `markdown` field on `CreatePage`.


## Context and Orientation

This section describes the repository structure and the key files involved in this change.

The `notion-cli` application is a Haskell CLI tool built with `optparse-applicative` for argument parsing and the `notion-client` library for Notion API calls. It lives at `/Users/shinzui/Keikaku/bokuno/notion-cli`. The build system is Cabal; the project file `cabal.project` points to the local `notion-client` library at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/notion-client.cabal`.

The CLI is organized by command. Each command has four modules following a consistent pattern:

- `Types.hs` — Data types for the command's options and sub-commands.
- `Parser.hs` — `optparse-applicative` parsers that produce the types from `Types.hs`.
- `Handler.hs` — IO actions that execute the command using the `Methods` record from `notion-client`.
- `Print.hs` — Output formatting (not all commands have this).

A facade module re-exports the key items. For example, `src/NotionCli/Commands/Page.hs` re-exports `PageCommand`, `pageCommandParser`, and `handlePageCommand`.

The files relevant to this plan are:

`src/NotionCli/Commands/Page/Types.hs` — Defines the `PageCommand` sum type with constructors `PageGet` and `PageCreate`. The `PageCreateOpts` record currently has two fields: `parentRef :: ParentRef` and `title :: Text`. The `ParentRef` type has two constructors: `DatabaseRef Text` and `DataSourceRef Text`.

`src/NotionCli/Commands/Page/Parser.hs` — Contains `pageCreateParser` which parses `--database`/`--data-source` for the parent and `--title` for the page title.

`src/NotionCli/Commands/Page/Handler.hs` — The `PageCreate` branch resolves the parent ID/alias, builds a `CreatePage` request via `mkCreatePage`, sets the title property, calls `createPage methods request`, and prints the resulting page URL and ID.

`src/NotionCli/Prelude.hs` — Re-exports common types. Does not include `IO`-related file operations; those are imported directly where needed.

The `notion-client` library's `CreatePage` type (defined in `src/Notion/V1/Pages.hs` at the library path) has a `markdown :: Maybe Text` field. The smart constructor `mkCreatePage` sets it to `Nothing`. To populate it, we update the record after construction: `request { markdown = Just markdownContent }`.

The `Parent` type (defined in `Notion.V1.Common`) has constructors `DatabaseParent`, `DataSourceParent`, `PageParent`, `BlockParent`, and `WorkspaceParent`. We currently only use `DatabaseParent` and `DataSourceParent` in the CLI; this plan adds `PageParent`.


## Plan of Work

The work is a single milestone with five steps. There is no need for multiple milestones because all changes are in one repository, touch four files, and can be validated together.


### Milestone 1: Add markdown file support to `page create`

At the end of this milestone, running `notion-cli page create --database my-db --title "My Page" --markdown notes.md` reads `notes.md` from disk and creates a Notion page with the markdown content as its body. Running `notion-cli page create --page <parent-page-id> --title "Child Page" --markdown doc.md` creates a child page under an existing page. The `--markdown` flag is optional; omitting it creates a title-only page as before.

**Step 1: Extend `PageCreateOpts` and `ParentRef` in Types.hs.**

In `src/NotionCli/Commands/Page/Types.hs`, add a `markdownFile :: Maybe FilePath` field to `PageCreateOpts` and a `PageRef Text` constructor to `ParentRef`.

The `PageCreateOpts` record becomes:

    data PageCreateOpts = PageCreateOpts
        { parentRef :: !ParentRef
        , title :: !Text
        , markdownFile :: !(Maybe FilePath)
        }

The `ParentRef` type becomes:

    data ParentRef
        = DatabaseRef !Text
        | DataSourceRef !Text
        | PageRef !Text

**Step 2: Update the parser in Parser.hs.**

In `src/NotionCli/Commands/Page/Parser.hs`, extend `pageCreateParser` to accept an optional `--markdown FILE` argument and extend `parentRefParser` to accept `--page`.

The `pageCreateParser` becomes:

    pageCreateParser :: Parser PageCreateOpts
    pageCreateParser =
        PageCreateOpts
            <$> parentRefParser
            <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "The title for the new page"))
            <*> optional (strOption (long "markdown" <> metavar "FILE" <> help "Path to a markdown file for the page body"))

The `parentRefParser` becomes:

    parentRefParser :: Parser ParentRef
    parentRefParser =
        (DatabaseRef . Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID_OR_ALIAS" <> help "The target Notion database ID or alias"))
            <|> (DataSourceRef . Text.pack <$> strOption (long "data-source" <> metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "The target Notion data source ID or alias"))
            <|> (PageRef . Text.pack <$> strOption (long "page" <> metavar "PAGE_ID_OR_ALIAS" <> help "The target Notion page ID or alias (creates a child page)"))

**Step 3: Update the handler in Handler.hs.**

In `src/NotionCli/Commands/Page/Handler.hs`, update the `PageCreate` branch to:

1. Handle the new `PageRef` constructor by resolving the alias and producing a `PageParent`.
2. When `markdownFile` is `Just path`, read the file contents as `Text` and set the `markdown` field on the `CreatePage` request.

The updated `PageCreate` branch:

    PageCreate PageCreateOpts{parentRef, title, markdownFile} -> do
        let ResolvedConfig{dataDir = dir} = config
        parent <- case parentRef of
            DatabaseRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) idOrAlias
                pure $ DatabaseParent{databaseId = UUID rid}
            DataSourceRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just DataSourceResource) idOrAlias
                pure $ DataSourceParent{dataSourceId = UUID rid}
            PageRef idOrAlias -> do
                rid <- resolveIdOrAlias dir (workspaceName config) (Just PageResource) idOrAlias
                pure $ PageParent{pageId = UUID rid}
        let titleRichText =
                Aeson.Array $
                    Vector.singleton $
                        Aeson.object [("text", Aeson.object [("content", Aeson.String title)])]
            props = Map.fromList [("title", PropertyValue{type_ = Title, value = Just titleRichText})]
            baseRequest = mkCreatePage parent props
        request <- case markdownFile of
            Nothing -> pure baseRequest
            Just path -> do
                mdContent <- Data.Text.IO.readFile path
                pure baseRequest{markdown = Just mdContent}
        PageObject{id = pageId, url} <- createPage methods request
        Text.putStrLn $ "Created page: " <> url
        let UUID pageIdText = pageId
        Text.putStrLn $ "Page ID: " <> pageIdText

The handler needs an additional import of `PageParent` from `Notion.V1.Common` (it is already imported via the `Parent(..)` pattern since `Parent` is imported from `Notion.V1.Common`). The `Parent` import in the handler currently imports specific constructors: `Parent(..)` is not used; instead, individual constructors `DatabaseParent` and `DataSourceParent` are imported from `Notion.V1.Common`. We need to also import `PageParent`. Looking at the current import: `import Notion.V1.Common (Parent (..), UUID (..))` — this imports all constructors of `Parent`, so `PageParent` is already available.

The `Data.Text.IO` module is already imported (`import Data.Text.IO qualified as Text`), so `Text.readFile` is available.

The `CreatePage` type's `markdown` field is accessible via record update syntax. The import of `Notion.V1.Pages` in the handler currently imports `mkCreatePage` but not `CreatePage` directly. We need the field name `markdown` to be in scope for the record update. Since `CreatePage` is imported via `mkCreatePage` (which returns `CreatePage`), we should add `CreatePage(..)` to the import to get the field accessors. Actually, with `OverloadedRecordDot` or plain record update syntax, we just need the type in scope. With GHC2024 and `DuplicateRecordFields`, the record update `baseRequest{markdown = Just mdContent}` requires the `markdown` field to be unambiguous or the type to be known. Since `baseRequest` is typed as `CreatePage` (from `mkCreatePage`), GHC can resolve it. But we should import `CreatePage(..)` to be safe.

**Step 4: Build and verify.**

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

Expected: compiles with no errors and no new warnings beyond any pre-existing ones.

**Step 5: End-to-end validation.**

Create a small test markdown file:

    echo '# Hello from CLI\n\nThis page was created from a markdown file.' > /tmp/test-page.md

Run the create command:

    cabal run notion-cli -- page create --database <db-id-or-alias> --title "Markdown Test" --markdown /tmp/test-page.md

Expected output:

    Created page: https://www.notion.so/...
    Page ID: <uuid>

Verify in Notion that the page contains the heading "Hello from CLI" and the paragraph "This page was created from a markdown file."

Also verify that the existing title-only flow still works:

    cabal run notion-cli -- page create --database <db-id-or-alias> --title "Title Only Test"

Expected: creates a page with just the title and no body content.


## Concrete Steps

All commands are run from the notion-cli directory (`/Users/shinzui/Keikaku/bokuno/notion-cli`) unless stated otherwise.

Step 1 — edit `src/NotionCli/Commands/Page/Types.hs`:

Add `markdownFile :: !(Maybe FilePath)` to `PageCreateOpts` and `PageRef !Text` to `ParentRef`. The full updated types:

    data PageCreateOpts = PageCreateOpts
        { parentRef :: !ParentRef
        , title :: !Text
        , markdownFile :: !(Maybe FilePath)
        }
        deriving stock (Show, Generic)

    data ParentRef
        = DatabaseRef !Text
        | DataSourceRef !Text
        | PageRef !Text
        deriving stock (Show)

Step 2 — edit `src/NotionCli/Commands/Page/Parser.hs`:

Add the `--markdown FILE` optional argument to `pageCreateParser` and `--page` to `parentRefParser`. The import of `PageCreateOpts` must remain unchanged since the constructor is used positionally.

Updated `pageCreateParser`:

    pageCreateParser :: Parser PageCreateOpts
    pageCreateParser =
        PageCreateOpts
            <$> parentRefParser
            <*> (Text.pack <$> strOption (long "title" <> metavar "TITLE" <> help "The title for the new page"))
            <*> optional (strOption (long "markdown" <> metavar "FILE" <> help "Path to a markdown file for the page body"))

Updated `parentRefParser`:

    parentRefParser :: Parser ParentRef
    parentRefParser =
        (DatabaseRef . Text.pack <$> strOption (long "database" <> metavar "DATABASE_ID_OR_ALIAS" <> help "The target Notion database ID or alias"))
            <|> (DataSourceRef . Text.pack <$> strOption (long "data-source" <> metavar "DATA_SOURCE_ID_OR_ALIAS" <> help "The target Notion data source ID or alias"))
            <|> (PageRef . Text.pack <$> strOption (long "page" <> metavar "PAGE_ID_OR_ALIAS" <> help "The target Notion page ID or alias (creates a child page)"))

Step 3 — edit `src/NotionCli/Commands/Page/Handler.hs`:

Update the imports to include `CreatePage(..)` from `Notion.V1.Pages` and `PageParent` is already available via `Parent(..)` from `Notion.V1.Common`. Update the `PageCreate` branch to handle `PageRef` and `markdownFile`.

Change the import line:

    import Notion.V1.Pages (PageMarkdown (..), PageObject (..), PropertyValue (..), PropertyValueType (..), mkCreatePage)

to:

    import Notion.V1.Pages (CreatePage (..), PageMarkdown (..), PageObject (..), PropertyValue (..), PropertyValueType (..), mkCreatePage)

Update the `PageCreate` handler body as described in the Plan of Work section above.

Step 4 — build:

    cabal build

Expected: successful compilation.

Step 5 — end-to-end test:

    echo '# Hello from CLI\n\nThis page was created from a markdown file.' > /tmp/test-page.md
    cabal run notion-cli -- page create --database <db-id-or-alias> --title "Markdown Test" --markdown /tmp/test-page.md

Expected: page created with markdown content visible in Notion.


## Validation and Acceptance

The change is accepted when all of the following hold:

1. `cabal build` succeeds in the notion-cli directory with no errors.

2. Running `notion-cli page create --database <id> --title "Test" --markdown <file>` creates a page whose body in Notion matches the markdown file's content (headings, paragraphs, lists, code blocks are rendered correctly).

3. Running `notion-cli page create --database <id> --title "Test"` (without `--markdown`) creates a title-only page with no body, exactly as before.

4. Running `notion-cli page create --page <id> --title "Child" --markdown <file>` creates a child page under the specified parent page with the markdown body.

5. When the specified markdown file does not exist, the CLI produces a clear file-not-found error (this is the default behavior of `Data.Text.IO.readFile` which throws an `IOError`).

6. The `--help` output for `page create` shows the new `--markdown FILE` and `--page` options alongside the existing ones.


## Idempotence and Recovery

All steps are safe to repeat. Editing source files and running `cabal build` is idempotent. If a build fails, read the error, fix the source, and rebuild. Pages created during testing can be trashed manually in Notion.

The Notion API's `CreatePage` endpoint is not idempotent — each call creates a new page. This is expected and not a concern for the implementation; it is only relevant during manual testing (duplicate test pages may accumulate).


## Interfaces and Dependencies

No new Haskell package dependencies are needed. The only dependency is `notion-client >= 0.3.1.0`, which is already declared in `notion-cli.cabal`.

The key types and functions involved:

In `Notion.V1.Pages` (from notion-client):

    data CreatePage = CreatePage
      { parent :: Parent
      , properties :: PageProperties
      , children :: Maybe (Vector Value)
      , markdown :: Maybe Text       -- THIS IS THE FIELD WE SET
      , icon :: Maybe Icon
      , cover :: Maybe Cover
      , template :: Maybe Template
      , position :: Maybe Position
      }

    mkCreatePage :: Parent -> PageProperties -> CreatePage
    -- Sets all optional fields to Nothing

In `Notion.V1.Common` (from notion-client):

    data Parent
      = DatabaseParent {databaseId :: UUID}
      | DataSourceParent {dataSourceId :: UUID}
      | PageParent {pageId :: UUID}          -- NEWLY USED BY THIS PLAN
      | BlockParent {blockId :: UUID}
      | WorkspaceParent {workspace :: Bool}

In `src/NotionCli/Commands/Page/Types.hs` (modified):

    data PageCreateOpts = PageCreateOpts
        { parentRef :: !ParentRef
        , title :: !Text
        , markdownFile :: !(Maybe FilePath)
        }

    data ParentRef
        = DatabaseRef !Text
        | DataSourceRef !Text
        | PageRef !Text
