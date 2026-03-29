# Add help guide support

Intention: intention_01kmx3adk8e9ztwpw312cb4m1d

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users of notion-cli can run `notion-cli help` to see a list of built-in guide topics, and `notion-cli help <topic>` to read a specific guide directly in their terminal. The initial topics will cover configuration (workspace setup, layered config resolution, environment variables) and pages (fetching, creating, parent references). This gives users a self-contained reference without leaving the terminal, and provides a framework for adding new topics as the CLI grows.

Running `notion-cli help` will print an index of all available topics with short descriptions. Running `notion-cli help config` will print the full config guide directly to stdout.


## Progress

- [x] Add `file-embed` dependency to `notion-cli.cabal` (2026-03-29)
- [x] Create `help/` directory with initial topic files (`config.md`, `pages.md`) (2026-03-29)
- [x] Create `src/NotionCli/Commands/Help/Types.hs` with `HelpTopic` and `HelpCommand` types (2026-03-29)
- [x] Create `src/NotionCli/Commands/Help/Parser.hs` with `helpCommandParser` (2026-03-29)
- [x] Create `src/NotionCli/Commands/Help/Handler.hs` with topic registry and handler (2026-03-29)
- [x] Create `src/NotionCli/Commands/Help.hs` re-export module (2026-03-29)
- [x] Register new modules in `notion-cli.cabal` exposed-modules (2026-03-29)
- [x] Wire `help` subcommand into `NotionCli.Cli` command parser and dispatcher (2026-03-29)
- [x] Build and verify `notion-cli help` lists topics (2026-03-29)
- [x] Verify `notion-cli help config` prints the config guide (2026-03-29)
- [x] Verify `notion-cli help unknown-topic` prints an error with available topics (2026-03-29)


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: Use `file-embed` for compile-time embedding of topic files rather than runtime file reading.
  Rationale: Follows the established pattern from the haskell-jitsurei reference. Embeds content into the binary so there are no runtime file-path dependencies. Topics are guaranteed to be present and consistent with the build.
  Date: 2026-03-29

- Decision: Start with two topics (config, pages) rather than covering all commands.
  Rationale: These are the most complex areas of the CLI. Comments are straightforward (`comment list PAGE_ID`). More topics can be added later following the documented pattern.
  Date: 2026-03-29

- Decision: Skip FZF interactive selection for now.
  Rationale: The codebase has no existing FZF integration module. With only two initial topics, a plain listing is sufficient. FZF support can be added later as the topic list grows.
  Date: 2026-03-29

- Decision: The `help` command does not require a Notion API client.
  Rationale: Help topics are static embedded text. The command should be dispatched before client creation in `runCli`, similar to how `Config` commands are handled today.
  Date: 2026-03-29


## Outcomes & Retrospective

Implementation completed in a single pass. Both milestones were delivered together since the changes were small and self-contained. All validation checks pass: topic listing, individual topic display, case-insensitive lookup, unknown topic error, and top-level `--help` integration. The `file-embed` dependency resolved cleanly with no version conflicts. The four-module command pattern (Types, Parser, Handler, re-export) fit naturally — adding a new topic requires only editing `Handler.hs` and adding a file to `help/`.


## Context and Orientation

notion-cli is a Haskell CLI application built with optparse-applicative (a library for declarative command-line option parsing) and Cabal (the Haskell build system). The project uses GHC 9.12 with the GHC2024 language edition.

The CLI currently has three top-level subcommands: `page`, `comment`, and `config`. Each command follows a four-module pattern under `src/NotionCli/Commands/<Name>/`:

- `Types.hs` — data types for the command and its options
- `Parser.hs` — optparse-applicative parser that turns command-line arguments into those types
- `Handler.hs` — IO actions that execute the command logic
- A re-export module at `src/NotionCli/Commands/<Name>.hs` that re-exports the public API (command type, parser, handler)

The main CLI dispatcher lives at `src/NotionCli/Cli.hs`. It defines a `Command` sum type with one constructor per subcommand, a `commandsParser` that combines all subcommand parsers via `subparser`, and a `runCli` function that dispatches. Commands that do not need a Notion API client (currently only `Config`) are handled before client creation; others go through `handleCommand` which receives a `Methods` value (the Notion API client interface).

The `NotionCli.Prelude` module re-exports common imports used across the codebase. The `NotionCli.Pretty` module provides ANSI terminal formatting helpers: `bold`, `dim`, `sectionHeader`, and `putDim`.

The configuration system uses KDL files with a layered resolution strategy: CLI `--workspace` flag overrides project config (`.notion-cli.kdl` found by walking up the directory tree), which overrides the user config default workspace (`~/.config/notion-cli/config.kdl`).

Key files for this plan:

- `notion-cli.cabal` — package manifest, dependency list, exposed module list
- `src/NotionCli/Cli.hs` — main CLI dispatcher (Command type, parsers, runCli)
- `src/NotionCli/Prelude.hs` — shared imports
- `src/NotionCli/Pretty.hs` — ANSI formatting helpers


## Plan of Work

This plan adds a `help` subcommand following the existing command module pattern, using the `file-embed` library to bake topic content into the binary at compile time.

file-embed is a Haskell library that provides Template Haskell splices (compile-time code generation) to embed file contents as string literals in the compiled binary. The key function is `embedStringFile :: FilePath -> Q (TExp a)` which, given a path relative to the package root, reads the file at compile time and produces a string literal. The result satisfies `IsString a => a`, so it works directly as `Text` with `OverloadedStrings`.


### Milestone 1: Infrastructure — dependency, types, and topic files

This milestone adds the file-embed dependency, creates the help topic content files, and defines the Haskell types. At the end of this milestone, the new modules compile but are not yet wired into the CLI.

**Scope:** Add `file-embed` to the cabal file, create the `help/` directory with two topic files, and create the four Help command modules (Types, Parser, Handler, re-export).

**What will exist:** The `help/` directory with `config.md` and `pages.md` topic files. Four new Haskell modules under `src/NotionCli/Commands/Help/`. The cabal file updated with the new dependency and modules.

**Acceptance:** `cabal build` succeeds with no errors. The new modules are compiled.

In `notion-cli.cabal`, add `file-embed` to the library `build-depends` section with version bounds `>=0.0.15 && <0.1`. This is the current stable version range on Hackage. Also add the four new modules to the `exposed-modules` list: `NotionCli.Commands.Help`, `NotionCli.Commands.Help.Types`, `NotionCli.Commands.Help.Parser`, and `NotionCli.Commands.Help.Handler`.

Create the directory `help/` at the repository root (next to `src/` and `app/`). This is where topic content files live. file-embed resolves paths relative to the package root (where the `.cabal` file is), so `embedStringFile "help/config.md"` will find `help/config.md` in the repository root.

Create `help/config.md` with a plain-text guide covering: configuration file locations, workspace definitions, layered resolution order, environment variable fallback (`NOTION_TOKEN`), and the `config show` command. Use ALL-CAPS section headers and 2-space indentation for content, following the topic file format from the reference pattern. This is not rendered Markdown — it is printed directly to the terminal.

Create `help/pages.md` with a plain-text guide covering: fetching a page (`page get`), creating a page (`page create`), parent references (database vs data-source), and JSON output mode.

Create `src/NotionCli/Commands/Help/Types.hs` defining:

    module NotionCli.Commands.Help.Types (HelpTopic (..), HelpCommand (..)) where

    data HelpTopic — a record with three strict Text fields: topicName, topicDescription, topicContent

    data HelpCommand — a sum type with two constructors: ListTopics (no arguments) and ShowTopic taking a strict Text (the topic name)

Both types should derive `Show` via `deriving stock`.

Create `src/NotionCli/Commands/Help/Parser.hs` defining:

    module NotionCli.Commands.Help.Parser (helpCommandParser) where

    helpCommandParser :: Parser HelpCommand

The parser should try `showTopicParser` first, falling back to `pure ListTopics` via `<|>`. The `showTopicParser` uses `strArgument` with metavar "TOPIC" and a help string that lists the available topic names (imported from the handler module's `helpTopics` list). The topic names are joined with commas in the help text so they appear in `--help` output.

Create `src/NotionCli/Commands/Help/Handler.hs` defining:

    module NotionCli.Commands.Help.Handler (handleHelpCommand, helpTopics) where

This module uses `TemplateHaskell` (enabled via a `{-# LANGUAGE TemplateHaskell #-}` pragma) to call `embedStringFile`. Define two content bindings:

    configTopicContent :: Text
    configTopicContent = $(embedStringFile "help/config.md")

    pagesTopicContent :: Text
    pagesTopicContent = $(embedStringFile "help/pages.md")

Define the topic registry:

    helpTopics :: [HelpTopic]
    helpTopics =
      [ HelpTopic "config" "Configuration reference" configTopicContent
      , HelpTopic "pages"  "Working with Notion pages" pagesTopicContent
      ]

Define the handler:

    handleHelpCommand :: HelpCommand -> IO ()

For `ListTopics`, print a header "HELP TOPICS" followed by each topic formatted as two-space indent, topic name padded to 12 characters, then the description. End with a blank line and the hint "Use 'notion-cli help <topic>' for details."

For `ShowTopic name`, do a case-insensitive lookup (using `Data.Text.toLower`) in `helpTopics`. If found, print the topic content. If not found, print "Unknown topic: <name>" and "Available: <comma-separated topic names>".

Create `src/NotionCli/Commands/Help.hs` as the re-export module:

    module NotionCli.Commands.Help (HelpCommand, helpCommandParser, handleHelpCommand) where

    import NotionCli.Commands.Help.Handler (handleHelpCommand)
    import NotionCli.Commands.Help.Parser (helpCommandParser)
    import NotionCli.Commands.Help.Types (HelpCommand)

Note on import cycle: The Parser imports `helpTopics` from Handler to build the help text listing topic names. The Handler does not import from Parser. This is a one-way dependency, not a cycle, and is the same pattern used in the reference implementation.


### Milestone 2: Wire into the CLI and validate

This milestone connects the help command to the main CLI dispatcher. At the end, `notion-cli help`, `notion-cli help config`, and `notion-cli help pages` all work as described.

**Scope:** Edit `src/NotionCli/Cli.hs` to add the Help command variant, parser, and dispatcher case.

**What will exist:** A fully functional `help` subcommand accessible from the CLI.

**Acceptance:** Running `notion-cli help` prints the topic index. Running `notion-cli help config` prints the configuration guide. Running `notion-cli help pages` prints the pages guide. Running `notion-cli help nonexistent` prints an error listing available topics. Running `notion-cli --help` lists `help` as an available subcommand.

In `src/NotionCli/Cli.hs`, make these changes:

Add an import for the Help command module:

    import NotionCli.Commands.Help (HelpCommand, helpCommandParser, handleHelpCommand)

Add a `Help` constructor to the `Command` type:

    data Command
        = Page !PageCommand
        | Comment !CommentCommand
        | Config !ConfigCommand
        | Help !HelpCommand

Add the help subcommand to `commandsParser` inside the `subparser` block:

    <> command "help" (info (Help <$> helpCommandParser <**> helper) (progDesc "Show help for commands and topics"))

In `runCli`, the `help` command must be dispatched without creating a Notion API client (help topics are static text). Add a case for `Help` alongside the existing `Config` case:

    case cmd of
        Config configCmd -> handleConfigCommand mWorkspace configCmd
        Help helpCmd -> handleHelpCommand helpCmd
        _ -> do
            config <- resolveConfig mWorkspace
            withNotionClient config $ \methods ->
                handleCommand methods cmd

In `handleCommand`, add a case for `Help` that mirrors the `Config` unreachable case:

    Help _ -> error "unreachable: help commands handled before client creation"

Build with `cabal build` from the repository root. Then run the validation commands described in the Validation and Acceptance section.


## Concrete Steps

All commands are run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

After completing Milestone 1, run:

    cabal build

Expected output should end with a line like:

    Building executable 'notion-cli' for notion-cli-0.1.0.0..

No errors should appear. Warnings are acceptable as long as they do not relate to the new modules.

After completing Milestone 2, run:

    cabal run notion-cli -- help

Expected output (approximately):

    HELP TOPICS

      config      Configuration reference
      pages       Working with Notion pages

    Use 'notion-cli help <topic>' for details.

Then:

    cabal run notion-cli -- help config

Expected output: the full configuration guide text from `help/config.md`.

Then:

    cabal run notion-cli -- help nonexistent

Expected output:

    Unknown topic: nonexistent
    Available: config, pages


## Validation and Acceptance

Run each of the following commands from the repository root and verify the output matches the expected behavior.

`cabal run notion-cli -- help` — prints the topic index with two entries (config, pages), each with a short description, and a usage hint at the bottom.

`cabal run notion-cli -- help config` — prints the full text of `help/config.md` to stdout. Verify it covers configuration file locations, workspace definitions, resolution order, and environment variable fallback.

`cabal run notion-cli -- help pages` — prints the full text of `help/pages.md` to stdout. Verify it covers page get, page create, parent references, and JSON output.

`cabal run notion-cli -- help CONFIG` — prints the config guide (case-insensitive lookup works).

`cabal run notion-cli -- help nonexistent` — prints "Unknown topic: nonexistent" followed by "Available: config, pages".

`cabal run notion-cli -- --help` — the top-level help output lists `help` alongside `page`, `comment`, and `config` as available subcommands.

`cabal run notion-cli -- help --help` — prints the help subcommand's own help text, showing TOPIC as the argument metavar with the available topic names.


## Idempotence and Recovery

All steps are additive. The plan creates new files and adds new entries to existing files; it does not remove or modify existing functionality. Running the build multiple times is safe. If a step fails partway through (for example, a syntax error in a new module), fix the error and rebuild — Cabal will recompile only the affected modules.

The one caveat with file-embed is that Cabal does not track embedded files as build dependencies. If you edit a topic file (`help/*.md`) without touching the corresponding Haskell source, Cabal may skip recompilation. To force a rebuild after editing topic content:

    touch src/NotionCli/Commands/Help/Handler.hs
    cabal build


## Interfaces and Dependencies

**New dependency:** `file-embed` (version >=0.0.15 && <0.1) from Hackage. Provides `Data.FileEmbed.embedStringFile :: FilePath -> Q (TExp a)` for compile-time file embedding. Requires the `TemplateHaskell` language extension in the module that calls it.

**New modules and their public interfaces:**

In `src/NotionCli/Commands/Help/Types.hs`:

    data HelpTopic = HelpTopic
        { topicName        :: !Text
        , topicDescription :: !Text
        , topicContent     :: !Text
        }

    data HelpCommand
        = ListTopics
        | ShowTopic !Text

In `src/NotionCli/Commands/Help/Parser.hs`:

    helpCommandParser :: Parser HelpCommand

In `src/NotionCli/Commands/Help/Handler.hs`:

    helpTopics :: [HelpTopic]
    handleHelpCommand :: HelpCommand -> IO ()

In `src/NotionCli/Commands/Help.hs` (re-exports):

    HelpCommand (type only, constructors not re-exported)
    helpCommandParser :: Parser HelpCommand
    handleHelpCommand :: HelpCommand -> IO ()

**Modified modules:**

`src/NotionCli/Cli.hs` — adds `Help` constructor to `Command`, imports from `NotionCli.Commands.Help`, adds help subcommand to `commandsParser`, dispatches `Help` in `runCli` before client creation.

**Adding a new topic later:** Create `help/my-topic.md`, add an `embedStringFile` binding and a `HelpTopic` entry in Handler.hs, and rebuild. No cabal changes needed beyond the initial setup.
