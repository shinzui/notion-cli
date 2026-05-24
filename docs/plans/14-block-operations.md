---
id: 14
slug: block-operations
title: "Add Block Operations"
kind: exec-plan
created_at: 2026-03-31T14:24:09Z
intention: "intention_01kn22117eev9vhjn4phd0jpmp"
---


# Add Block Operations

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, a user can manage individual blocks inside Notion pages and other blocks directly from the command line. They will be able to retrieve a block and see its content, list the children of any block or page, add new blocks of various types (paragraphs, headings, lists, code, and more), update an existing block's text, delete blocks, and move blocks from one parent to another. These operations correspond to the five Notion API block endpoints: retrieve, list children, append children, update, and delete.


## Progress

- [x] Create `src/NotionCli/Commands/Block/Types.hs` with `BlockCommand` sum type and option records for each subcommand. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Block/Parser.hs` with `blockCommandParser` using `Options.Applicative`. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Block/Print.hs` with human-readable and JSON output functions for blocks. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Block/Handler.hs` implementing each subcommand against the Notion API. (2026-03-31)
- [x] Create `src/NotionCli/Commands/Block.hs` re-exporting the public interface. (2026-03-31)
- [x] Register the `block` command in `src/NotionCli/Cli.hs`. (2026-03-31)
- [x] Add new modules to `notion-cli.cabal` exposed-modules list. (2026-03-31)
- [x] Run `nix fmt` to format the code. (2026-03-31)
- [x] Build the project with `nix build` and verify it compiles. (2026-03-31)
- [x] Manually test each subcommand against a live Notion workspace: get, children, add, update, delete, move. (2026-03-31)
- [x] Record test results in Outcomes & Retrospective. (2026-03-31)


## Surprises & Discoveries

- The `Cli.hs` file had a `Search` command added since the plan was written (not in the original snapshot). The Block command was added alongside it without issues.
- The `BlockUpdate` name from `Notion.V1.Blocks` (API type) conflicts with the `BlockUpdate` constructor in `BlockCommand` (CLI command variant). Resolved by qualifying the API import as `Blocks.BlockUpdate`.
- The Nix build does not see untracked git files, so new source files must be staged (`git add`) before `nix build` will find them.
- The `appendBlockChildren` API endpoint returns all sibling blocks in the response, not just the newly created block. This means the `printCreatedBlocks` output lists all existing siblings as "Created" when using `--after` or `--start` positioning. This is a cosmetic issue — the block is correctly created and positioned.


## Decision Log

- Decision: Name subcommands `get`, `children`, `add`, `update`, `delete`, `move`.
  Rationale: These verbs match user intent clearly. `add` is more natural than `append` for CLI users, even though the Notion API endpoint is "append block children." `children` is used as a noun-subcommand to list a block's children, matching the API concept directly.
  Date: 2026-03-31

- Decision: Support a focused set of block types for `add` and `update`: `paragraph` (default), `heading1`, `heading2`, `heading3`, `bulleted_list_item`, `numbered_list_item`, `to_do`, `toggle`, `quote`, `callout`, `code`, `divider`, `bookmark`, and `equation`.
  Rationale: These are the block types that can be meaningfully created from a CLI with text input. Media blocks (image, video, audio, file, pdf) require file upload or external URLs and are better addressed in a follow-up. Similarly, structural blocks like columns, tables, and synced blocks have complex construction that does not map well to simple CLI arguments.
  Date: 2026-03-31

- Decision: Implement `move` as a compound operation: retrieve the source block, append a copy to the target parent, then delete the original.
  Rationale: The Notion API has no native move-block endpoint. This three-step approach is the only way to relocate a block. The user should be warned that the moved block will receive a new ID.
  Date: 2026-03-31

- Decision: Accept block IDs as positional arguments (not via `--block` flag) since block ID is the primary operand for every subcommand.
  Rationale: Consistency with how `page get <PAGE_ID>` works. The block ID is always required (except `add`, which takes a parent ID), so a positional argument reduces typing.
  Date: 2026-03-31

- Decision: Do not add a `BlockResource` variant to `ResourceType` / alias system in this plan.
  Rationale: Blocks are ephemeral and numerous; aliasing individual blocks is unlikely to be useful. Users will work with block IDs obtained from `block children` output. This can be revisited if needed.
  Date: 2026-03-31


## Outcomes & Retrospective

All 6 subcommands tested successfully against a live Notion workspace on 2026-03-31:

1. **children** — correctly lists all child blocks of a page, with both human-readable and JSON output.
2. **add** — creates paragraph, heading2, to_do (checked), code (via stdin with language), and divider blocks. All appeared correctly in Notion.
3. **add --after** — inserts a block at the correct position after a specified block.
4. **add --start** — inserts a block at the beginning of the parent.
5. **get** — retrieves a single block with type, content, metadata. JSON output is valid.
6. **update** — changes paragraph text and to-do checked state (both --checked and --no-checked). Preserves block type and other attributes.
7. **delete** — removes blocks successfully.
8. **move** — compound operation works: creates copy at destination, deletes original. New block ID is printed, user is notified about the ID change.

Known cosmetic issue: when using `--after` or `--start` positioning with `add`, the Notion API returns all sibling blocks in the response, so the output lists existing blocks as "Created". The block is correctly created and positioned regardless.


## Context and Orientation

This project is a Haskell CLI tool (`notion-cli`) that interacts with the Notion API. It lives at the repository root. The entry point is `app/Main.hs`, which calls `runCli` from `src/NotionCli/Cli.hs`. Each command group (page, comment, database, etc.) follows a consistent four-module pattern under `src/NotionCli/Commands/<Name>/`:

- `Types.hs` defines a sum type for the command group's subcommands and option records for each subcommand.
- `Parser.hs` defines an `Options.Applicative` parser for the command group.
- `Handler.hs` implements the business logic, calling API methods from the `Notion.V1.Methods` record and delegating output to print functions.
- `Print.hs` contains human-readable and JSON output functions.
- A top-level `<Name>.hs` module re-exports the public interface.

The CLI dispatcher in `Cli.hs` has a `Command` sum type where each variant wraps a command group's command type. The `commandsParser` function registers subparsers, and `handleCommand` pattern-matches to dispatch. Commands that call the Notion API receive a `Methods` record (from the `notion-client` library) that contains typed functions for each API endpoint.

The `notion-client` library (a sibling project at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`) provides all the Notion API types and client functions. For blocks, the relevant types and functions are:

- `Notion.V1.Blocks` exports `BlockObject`, `BlockUpdate`, `AppendBlockChildren`, `Position`, and all of `Notion.V1.BlockContent`.
- `Notion.V1.BlockContent` exports the `BlockContent` sum type with constructors for every block type, plus smart constructors like `textBlock`, `paragraphBlock`, `headingBlock`, `bulletedListItemBlock`, `toDoBlock`, `codeBlock`, `dividerBlock`, `bookmarkBlock`, `equationBlock`, `mkRichText`, and `withChildren`.
- `Notion.V1.Common` exports `UUID(..)`, `Parent(..)`, and type alias `type BlockID = UUID`.
- The `Methods` record (in `Notion.V1`) provides: `retrieveBlock :: BlockID -> IO BlockObject`, `updateBlock :: BlockID -> BlockUpdate -> IO BlockObject`, `listBlockChildren :: ParentID -> Maybe Natural -> Maybe Text -> IO (ListOf BlockObject)`, `appendBlockChildren :: ParentID -> AppendBlockChildren -> IO (ListOf BlockObject)`, `deleteBlock :: BlockID -> IO BlockObject`.

The existing `page get` command already fetches and renders blocks via `listBlockChildren` and `renderBlock` in `src/NotionCli/Commands/Page/Print.hs`. The block rendering logic there handles paragraphs, headings, lists, to-dos, code, quotes, callouts, dividers, and images. The new `block` command will reuse the `renderBlock` function from that module for human-readable output, and delegate to `Aeson.toJSON` for JSON output.

Helper modules used across commands:
- `src/NotionCli/Prelude.hs` re-exports common imports (Control.Monad, Data.Aeson, Data.Text, etc.).
- `src/NotionCli/Pretty.hs` provides `bold`, `dim`, `sectionHeader`, and `putDim` for terminal formatting.
- `src/NotionCli/RichText.hs` provides `extractPlainText`, `extractTitle`, and `mkPlainRichText`.
- `src/NotionCli/Pagination.hs` provides `fetchAll` for paginated API results.
- `src/NotionCli/Url.hs` provides `looksLikeNotionUrl` and `extractIdFromUrl` for handling Notion share URLs.

The build system uses Nix with a Cabal file (`notion-cli.cabal`). New modules must be added to the `exposed-modules` list in the `library` section. Formatting is done with `nix fmt`.


## Plan of Work

The work proceeds in three milestones: first define the types and parser, then implement the handler and print logic, and finally wire everything into the CLI dispatcher and build.


### Milestone 1: Types and Parser

This milestone creates the data types and CLI argument parser for the block command group. At the end, the types and parser modules will compile but will not yet be connected to the CLI.

The `BlockCommand` sum type will have six variants: `BlockGet`, `BlockChildren`, `BlockAdd`, `BlockUpdate`, `BlockDelete`, and `BlockMove`. Each wraps an options record.

Create `src/NotionCli/Commands/Block/Types.hs` with the following types:

    module NotionCli.Commands.Block.Types

    data BlockCommand
        = BlockGet !BlockGetOpts
        | BlockChildren !BlockChildrenOpts
        | BlockAdd !BlockAddOpts
        | BlockUpdate !BlockUpdateOpts
        | BlockDelete !BlockDeleteOpts
        | BlockMove !BlockMoveOpts

    data BlockGetOpts = BlockGetOpts
        { blockId :: !Text
        , jsonOutput :: !Bool
        }

    data BlockChildrenOpts = BlockChildrenOpts
        { parentId :: !Text
        , jsonOutput :: !Bool
        }

    data BlockAddOpts = BlockAddOpts
        { parentId :: !Text
        , blockType :: !Text
        , contentText :: !(Maybe Text)
        , useStdin :: !Bool
        , afterBlockId :: !(Maybe Text)
        , position :: !(Maybe Text)
        , checked :: !Bool
        , language :: !(Maybe Text)
        , jsonOutput :: !Bool
        }

    data BlockUpdateOpts = BlockUpdateOpts
        { blockId :: !Text
        , contentText :: !(Maybe Text)
        , useStdin :: !Bool
        , checked :: !(Maybe Bool)
        , jsonOutput :: !Bool
        }

    data BlockDeleteOpts = BlockDeleteOpts
        { blockId :: !Text
        , jsonOutput :: !Bool
        }

    data BlockMoveOpts = BlockMoveOpts
        { blockId :: !Text
        , toParentId :: !Text
        , afterBlockId :: !(Maybe Text)
        , jsonOutput :: !Bool
        }

All types derive `Show` and `Generic` via `deriving stock`, following the pattern in `Comment/Types.hs`.

Create `src/NotionCli/Commands/Block/Parser.hs` with the parser. The top-level parser `blockCommandParser :: Parser BlockCommand` uses `subparser` to register six subcommands. The `add` subcommand takes a positional `PARENT_ID`, an optional `--type` flag (defaulting to `"paragraph"`), an optional positional `TEXT` argument, a `--stdin` flag, an optional `--after BLOCK_ID` flag for positioning, a `--start` flag for inserting at the beginning, a `--checked` flag for to-do blocks, an optional `--language` flag for code blocks, and a `--json` flag. The `update` subcommand takes a positional `BLOCK_ID`, optional positional `TEXT`, `--stdin`, optional `--checked`/`--no-checked` for to-dos, and `--json`. All other subcommands take a positional ID and `--json`.

Acceptance criteria for milestone 1: the two modules compile when added to the cabal file and built.


### Milestone 2: Print and Handler

This milestone implements the output formatting and business logic. At the end, all five block modules will exist and compile.

Create `src/NotionCli/Commands/Block/Print.hs`. This module needs functions for each subcommand's output:

- `printBlock :: BlockObject -> IO ()` prints a single block in human-readable format, showing its ID, type, content (using `renderBlock` from `Page.Print`), parent info, timestamps, and whether it has children.
- `printBlockJson :: BlockObject -> IO ()` prints a single block as pretty-printed JSON using `Aeson.toJSON`.
- `printBlockChildren :: Vector BlockObject -> IO ()` prints a list of children in human-readable format: each block's ID, type, and a short content summary on one line.
- `printBlockChildrenJson :: Vector BlockObject -> IO ()` prints children as a JSON array.
- `printCreatedBlocks :: Vector BlockObject -> IO ()` prints confirmation after adding blocks.
- `printCreatedBlocksJson :: Vector BlockObject -> IO ()` prints created blocks as JSON.
- `printDeletedBlock :: BlockObject -> IO ()` prints confirmation after deletion.
- `printDeletedBlockJson :: BlockObject -> IO ()` prints deleted block as JSON.

The human-readable rendering will reuse the `renderBlock` function from `src/NotionCli/Commands/Page/Print.hs`. To make it accessible, the `Block/Print.hs` module will import `Notion.V1.Blocks` and `Notion.V1.BlockContent` directly and implement its own rendering helpers — this avoids coupling to the Page module and allows block-specific formatting (like showing the block ID and type alongside content).

Create `src/NotionCli/Commands/Block/Handler.hs` with `handleBlockCommand :: FzfConfig -> ResolvedConfig -> Methods -> BlockCommand -> IO ()`. The handler pattern-matches on each subcommand variant:

For `BlockGet`: call `retrieveBlock methods (UUID blockId)` and print.

For `BlockChildren`: call `fetchAll (\cursor -> listBlockChildren methods (UUID parentId) Nothing cursor)` and print. The parent ID could be a page ID or block ID; the API accepts both.

For `BlockAdd`: parse the `--type` flag into a `BlockContent` value using a helper function `parseBlockType :: Text -> Maybe Text -> Maybe Text -> Bool -> Either Text BlockContent`. This function maps type names like `"paragraph"`, `"heading1"`, `"bulleted_list_item"`, `"code"`, `"divider"`, etc. to their corresponding smart constructors from `Notion.V1.BlockContent`. For text-bearing types, the content text is required (read from the positional argument or stdin). For `"code"` blocks, the `--language` flag is parsed into a `CodeLanguage` value. For `"to_do"` blocks, the `--checked` flag is consulted. Build an `AppendBlockChildren` value with a singleton vector containing the block and an optional `Position` (derived from `--after` or `--start`). Call `appendBlockChildren methods (UUID parentId) request`.

For `BlockUpdate`: call `retrieveBlock methods (UUID blockId)` to get the current block, then construct a `BlockUpdate` from the current block's type with updated content. The user provides new text content; the handler replaces the `richText` field of the block's content while preserving its type. If `--checked` is provided and the block is a to-do, update the checked state. Call `updateBlock methods (UUID blockId) (BlockUpdate updatedContent)`.

For `BlockDelete`: call `deleteBlock methods (UUID blockId)` and print confirmation.

For `BlockMove`: call `retrieveBlock methods (UUID blockId)` to get the block's content, then call `appendBlockChildren methods (UUID toParentId) (AppendBlockChildren (Vector.singleton content) position)` to create it at the destination, then call `deleteBlock methods (UUID blockId)` to remove the original. Print both the new block(s) and a note that the original was deleted. If the block has children, warn the user that children will also be moved (Notion handles this automatically when appending content that includes children).

Create `src/NotionCli/Commands/Block.hs` as the re-export module:

    module NotionCli.Commands.Block
        ( BlockCommand
        , blockCommandParser
        , handleBlockCommand
        ) where

    import NotionCli.Commands.Block.Handler (handleBlockCommand)
    import NotionCli.Commands.Block.Parser (blockCommandParser)
    import NotionCli.Commands.Block.Types (BlockCommand)

Acceptance criteria for milestone 2: all five Block modules compile when added to the cabal file.


### Milestone 3: CLI Wiring and Build

This milestone wires the block command into the CLI dispatcher, updates the cabal file, formats the code, and builds.

In `src/NotionCli/Cli.hs`, make four changes:

1. Add an import for `NotionCli.Commands.Block`.
2. Add a `Block !BlockCommand` variant to the `Command` sum type.
3. Add a `command "block"` entry to `commandsParser` with description "Manage Notion blocks".
4. Add a `Block blockCmd -> handleBlockCommand fzfConfig config methods blockCmd` case to `handleCommand`.

In `notion-cli.cabal`, add the five new modules to the `exposed-modules` list in alphabetical order within the existing command modules:

    NotionCli.Commands.Block
    NotionCli.Commands.Block.Handler
    NotionCli.Commands.Block.Parser
    NotionCli.Commands.Block.Print
    NotionCli.Commands.Block.Types

Run `nix fmt` from the repository root to format all files. Then run `nix build` to verify the project compiles.

Acceptance criteria for milestone 3: `nix build` succeeds, and running `notion-cli block --help` displays the subcommand list with descriptions for get, children, add, update, delete, and move.


## Concrete Steps

All commands are run from the repository root (`/Users/shinzui/Keikaku/bokuno/notion-cli`).

After creating or editing all source files in milestones 1-3, format and build:

    nix fmt

Expected: no output (success).

    nix build

Expected: no output (success). The result binary is at `./result/bin/notion-cli`.

Verify the help output:

    ./result/bin/notion-cli block --help

Expected output (approximately):

    Usage: notion-cli block COMMAND

      Manage Notion blocks

    Available commands:
      get                      Retrieve a block
      children                 List child blocks
      add                      Add a block to a page or block
      update                   Update a block's content
      delete                   Delete a block
      move                     Move a block to a different parent

Verify subcommand help:

    ./result/bin/notion-cli block add --help

Expected output (approximately):

    Usage: notion-cli block add PARENT_ID [TEXT] [--type TYPE] [--stdin]
                                [--after BLOCK_ID] [--start] [--checked]
                                [--language LANG] [--json]

      Add a block to a page or block

    Available options:
      PARENT_ID                Page or block ID to add the block to
      TEXT                     Block content text
      --type TYPE              Block type (default: paragraph)
      --stdin                  Read content text from standard input
      --after BLOCK_ID         Insert after this block
      --start                  Insert at the beginning
      --checked                Mark to-do as checked
      --language LANG          Programming language for code blocks
      --json                   Output raw JSON instead of formatted text
      -h,--help                Show this help text


## Validation and Acceptance

The feature is validated by running each subcommand against a live Notion workspace. The tester needs a Notion API token configured in the CLI and a test page to work with.

1. List blocks on a page: `notion-cli block children <PAGE_ID>`. Observe block IDs and types printed. Run again with `--json` and observe valid JSON output.

2. Add a paragraph: `notion-cli block add <PAGE_ID> "Hello from the CLI"`. Observe confirmation with the new block's ID. Verify in Notion that the paragraph appears at the end of the page.

3. Add a heading: `notion-cli block add <PAGE_ID> "Section Title" --type heading2`. Observe confirmation. Verify in Notion.

4. Add a to-do: `notion-cli block add <PAGE_ID> "Buy milk" --type to_do --checked`. Observe confirmation. Verify the to-do is checked in Notion.

5. Add a code block: `echo "console.log('hello')" | notion-cli block add <PAGE_ID> --type code --language javascript --stdin`. Observe confirmation. Verify in Notion.

6. Add a divider: `notion-cli block add <PAGE_ID> --type divider`. Observe confirmation.

7. Add with positioning: `notion-cli block add <PAGE_ID> "Inserted after" --after <BLOCK_ID>`. Observe the block appears after the specified block.

8. Retrieve a block: `notion-cli block get <BLOCK_ID>`. Observe the block's type, content, ID, and metadata printed. Run with `--json` and observe valid JSON.

9. Update a block: `notion-cli block update <BLOCK_ID> "Updated text"`. Observe confirmation. Verify in Notion that the block's content changed.

10. Delete a block: `notion-cli block delete <BLOCK_ID>`. Observe confirmation with the deleted block's ID. Verify in Notion that the block is gone.

11. Move a block: `notion-cli block move <BLOCK_ID> --to <TARGET_PAGE_ID>`. Observe confirmation showing the new block and deletion of the original. Verify in Notion.


## Idempotence and Recovery

Creating, updating, and deleting blocks are not inherently idempotent operations, but each step can be run independently. If a build fails, fix the issue and re-run `nix build`. If a live test fails, check the error message — the Notion API returns descriptive errors for invalid block IDs, permission issues, and type mismatches. The `move` operation is the most sensitive: if the append succeeds but the delete fails, the block will exist in both locations. The handler should print the new block's ID before attempting deletion so the user can recover manually. No destructive operations are performed on the codebase beyond normal file creation and editing.


## Interfaces and Dependencies

All block-related types come from the `notion-client` library, which is already a dependency. No new external dependencies are needed.

In `src/NotionCli/Commands/Block/Types.hs`, define:

    data BlockCommand
        = BlockGet !BlockGetOpts
        | BlockChildren !BlockChildrenOpts
        | BlockAdd !BlockAddOpts
        | BlockUpdate !BlockUpdateOpts
        | BlockDelete !BlockDeleteOpts
        | BlockMove !BlockMoveOpts

In `src/NotionCli/Commands/Block/Parser.hs`, define:

    blockCommandParser :: Parser BlockCommand

In `src/NotionCli/Commands/Block/Handler.hs`, define:

    handleBlockCommand :: FzfConfig -> ResolvedConfig -> Methods -> BlockCommand -> IO ()

In `src/NotionCli/Commands/Block/Print.hs`, define:

    printBlock :: BlockObject -> IO ()
    printBlockJson :: BlockObject -> IO ()
    printBlockChildren :: Vector BlockObject -> IO ()
    printBlockChildrenJson :: Vector BlockObject -> IO ()
    printCreatedBlocks :: Vector BlockObject -> IO ()
    printCreatedBlocksJson :: Vector BlockObject -> IO ()
    printDeletedBlock :: BlockObject -> IO ()
    printDeletedBlockJson :: BlockObject -> IO ()

In `src/NotionCli/Commands/Block.hs`, re-export:

    BlockCommand, blockCommandParser, handleBlockCommand

In `src/NotionCli/Cli.hs`, the `Command` type gains a `Block !BlockCommand` variant, and `handleCommand` gains a corresponding dispatch case.
