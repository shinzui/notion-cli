---
id: 3
slug: add-shell-completions
title: "Add Shell Completion Generation (Bash, Zsh, Fish)"
kind: exec-plan
created_at: 2026-03-30T02:52:23Z
intention: "intention_01kmya3p2be67btn2315gp023r"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:35:49Z
      mode: "update"
      note: "Refreshed completion status against the current ntn command and completion protocol."
---


# Add Shell Completion Generation (Bash, Zsh, Fish)

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can generate shell completion scripts for Bash, Zsh, and Fish by running a single command. Pressing Tab in any of these shells will auto-complete notion-cli's commands, subcommands, and flags — all derived automatically from the existing optparse-applicative parser definitions. No manual command registry is needed, and adding a new command to the parser is all that is required for it to appear in completions.

To see it working, a user runs:

    ntn completions bash   # outputs a Bash completion script
    ntn completions zsh    # outputs a Zsh completion script
    ntn completions fish   # outputs a Fish completion script

They pipe the output to the appropriate shell-specific location (or eval it) and completions are immediately available.


## Progress

- [x] Create `notion-cli-exe/src/NotionCli/Commands/Completions/Types.hs` with the `CompletionsCommand` type. (2026-03-29)
- [x] Create `notion-cli-exe/src/NotionCli/Commands/Completions/Parser.hs` with the subcommand parser. (2026-03-29)
- [x] Create `notion-cli-exe/src/NotionCli/Commands/Completions/Handler.hs` with shell script generators and handler. (2026-03-29)
- [x] Create `notion-cli-exe/src/NotionCli/Commands/Completions.hs` re-export module. (2026-03-29)
- [x] Wire the `completions` command into `notion-cli-exe/src/NotionCli/Cli.hs` (add to `Command` type, `commandsParser`, and `runCli` dispatch). (2026-03-29)
- [x] Register new modules in `notion-cli-exe/notion-cli-exe.cabal`. (2026-03-29)
- [x] Build the project and verify it compiles cleanly. (2026-03-29)
- [x] Run `ntn completions bash`, `zsh`, and `fish` and verify each produces valid shell scripts. (2026-03-29)
- [x] Revalidate the renamed `ntn` completion protocol and generated Zsh wrapper against the current parser. (2026-09-15: `ntn completions zsh` emitted `#compdef ntn`, and a direct completion-protocol request returned every current top-level command.)


## Surprises & Discoveries

- Nix builds only see git-tracked files. New source files must be staged (`git add`) before `nix build` can find them. This is expected behavior for flake-based builds but worth noting for future reference.


## Decision Log

- Decision: Follow the existing `Commands.{Name}.{Types,Parser,Handler}` module convention rather than a flat `Completions/` directory at the top level.
  Rationale: The codebase already has five command groups (Page, Comment, Alias, Config, Help) all following this pattern. Consistency makes the new code immediately navigable.
  Date: 2026-03-29

- Decision: Use optparse-applicative's built-in completion protocol (delegating to the binary at runtime) rather than a static command registry.
  Rationale: The reference pattern demonstrates this approach. It requires zero maintenance — completions always match the actual parser. Adding a new command to the parser automatically makes it completable. The tradeoff is a runtime dependency on the binary, which is negligible in practice.
  Date: 2026-03-29

- Decision: Use the plain protocol for Bash and the enriched protocol for Zsh and Fish.
  Rationale: Bash has no native completion description display, so enriched output would be ignored. Zsh and Fish both support showing descriptions alongside completions (via `_describe` and tab format respectively).
  Date: 2026-03-29

- Decision: Handle the `Completions` command in the same code path as `Config` and `Help` (before Notion client creation), since it requires no API access.
  Rationale: Completion script generation is a pure operation that produces static text. It should not require a Notion API token or workspace configuration.
  Date: 2026-03-29


## Outcomes & Retrospective

All completion generators produce correct output. The `completions` subcommand appears in
`--help` alongside existing commands. After EP-24 renamed the executable, the generators were
updated to delegate to `ntn`. A 2026-09-15 refresh confirmed that the Zsh wrapper starts with
`#compdef ntn` and that the underlying optparse-applicative protocol returns the complete current
command set, including `kit`, `agent`, `group`, `view`, and `datasource`. `nix flake check -L`
also passed all 202 tests. No further work remains in this plan.


## Context and Orientation

notion-cli is a Haskell CLI tool (GHC2024, cabal build) for interacting with Notion workspaces. It uses optparse-applicative (version >=0.18) for argument parsing and has five existing commands: `page`, `comment`, `alias`, `config`, and `help`.

Refresh note (2026-09-15): this implementation predates the package split and executable rename.
The current executable is `ntn`; the modules now live under `notion-cli-exe/src/NotionCli/`, and
the package file is `notion-cli-exe/notion-cli-exe.cabal`. The older paths and command names below
describe the repository at implementation time.

The CLI entry point is `notion-cli-exe/src/NotionCli/Cli.hs`, which exports `runCli`. This function loads user config for command alias expansion, gets raw CLI arguments, expands aliases, then parses them with `execParserPure` against the `opts :: ParserInfo FullCommand` parser. After parsing, it dispatches to the appropriate handler. Commands that do not require a Notion API client (currently `Config` and `Help`) are dispatched before client creation; all others go through `withNotionClient`.

The main parser structure lives entirely in `src/NotionCli/Cli.hs`:

- `FullCommand` contains `GlobalOpts` (workspace selection) and a `Command` sum type.
- `commandsParser` uses `subparser` with five `command` entries.
- Each command's parser lives in `src/NotionCli/Commands/{Name}/Parser.hs`.

Every command group follows the same module structure:

- `src/NotionCli/Commands/{Name}.hs` — re-export module exposing the command type, parser, and handler.
- `src/NotionCli/Commands/{Name}/Types.hs` — data types for the command.
- `src/NotionCli/Commands/{Name}/Parser.hs` — optparse-applicative parser definition.
- `src/NotionCli/Commands/{Name}/Handler.hs` — IO handler that executes the command.
- Optionally `Print.hs` for output formatting.

The executable name is `ntn`, as declared in `notion-cli-exe/notion-cli-exe.cabal`. All command modules are listed in the library section of that file.

The custom prelude at `src/NotionCli/Prelude.hs` re-exports commonly used items including `Text`, `forM_`, `when`, `MonadIO`, etc. Modules in this project import `NotionCli.Prelude` and use qualified imports for everything else.

optparse-applicative provides a built-in completion protocol. When the user presses Tab, the shell invokes the binary with special flags (`--bash-completion-index N --bash-completion-word ...` for the plain protocol, or `--bash-completion-enriched` for the enriched protocol). optparse-applicative walks its parser tree and returns matching completions. This means the generated shell scripts contain no hardcoded command lists — they delegate all completion logic to the binary at runtime.


## Plan of Work

The work consists of a single milestone: creating the `Completions` command module and wiring it into the existing CLI.


### Milestone 1: Implement the `completions` command

At the end of this milestone, running `ntn completions bash`, `ntn completions zsh`, or `ntn completions fish` will output a shell completion script to stdout. The script, when sourced or installed, enables Tab completion for all of `ntn`'s commands, subcommands, and flags.

**Types module** (`src/NotionCli/Commands/Completions/Types.hs`): Define a `CompletionsCommand` sum type with three constructors — `CompletionsBash`, `CompletionsZsh`, and `CompletionsFish`. This mirrors the three supported shells.

**Parser module** (`src/NotionCli/Commands/Completions/Parser.hs`): Define `completionsCommandParser :: Parser CompletionsCommand` as a `subparser` with three `command` entries: `"bash"`, `"zsh"`, and `"fish"`. Each wraps its corresponding constructor with a `progDesc` explaining what it generates.

**Handler module** (`src/NotionCli/Commands/Completions/Handler.hs`): Define three pure `Text` values — `generateBashCompletion`, `generateZshCompletion`, and `generateFishCompletion` — each containing a shell script that delegates completion to the `notion-cli` binary using optparse-applicative's protocol. Define `handleCompletionsCommand :: CompletionsCommand -> IO ()` which pattern-matches and prints the appropriate script.

The Bash script uses the plain protocol (`--bash-completion-index`). It builds a `CMDLINE` array from `$COMP_CWORD` and `$COMP_WORDS`, passes them to `ntn`, and assigns the result to `COMPREPLY`. It registers with `complete -o filenames -F`.

The Zsh script uses the enriched protocol (`--bash-completion-enriched`). It builds a similar `CMDLINE` from `$CURRENT` and `$words`, parses the tab-separated output to extract word/description pairs, escapes colons in words (since Zsh uses `:` as the separator in `_describe`), and uses `_describe` to display completions with descriptions.

The Fish script also uses the enriched protocol. It disables default file completion with `complete -c ntn -f`, builds the completion query from `commandline` state, splits tab-separated output into word and description, and outputs them in Fish's native format.

**Re-export module** (`src/NotionCli/Commands/Completions.hs`): Export `CompletionsCommand`, `completionsCommandParser`, and `handleCompletionsCommand` from the sub-modules.

**CLI wiring** (`src/NotionCli/Cli.hs`): Add `Completions !CompletionsCommand` to the `Command` sum type. Add a `command "completions"` entry to `commandsParser`. In `runCli`, handle `Completions` in the same branch as `Config` and `Help` (before client creation). Add an unreachable case in `handleCommand`.

**Cabal registration** (`notion-cli.cabal`): Add the four new modules to `exposed-modules`.


## Concrete Steps

All commands are run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Create the four new source files:

    src/NotionCli/Commands/Completions/Types.hs
    src/NotionCli/Commands/Completions/Parser.hs
    src/NotionCli/Commands/Completions/Handler.hs
    src/NotionCli/Commands/Completions.hs

Edit `src/NotionCli/Cli.hs` to import and wire the new command.

Edit `notion-cli-exe/notion-cli-exe.cabal` to register the new modules.

Build the project:

    cabal build

Expected output should end with a line like:

    Building executable 'notion-cli' for notion-cli-0.1.0.0..

Run each completion generator and verify output:

    cabal run ntn -- completions bash
    cabal run ntn -- completions zsh
    cabal run ntn -- completions fish

Each should print a multi-line shell script to stdout. The Bash script should contain `_ntn_completions()` and `complete -o filenames -F`. The Zsh script should start with `#compdef ntn` and use `_describe`. The Fish script should contain `complete -c ntn -f` and a `__ntn_complete` function.

Test Zsh completion (since the user's shell is Zsh):

    eval "$(cabal run ntn -- completions zsh)"

Then type `ntn ` and press Tab. Expected behavior: the shell shows the registered top-level commands with descriptions.


## Validation and Acceptance

The feature is accepted when all of the following hold:

1. `cabal build` succeeds with no warnings related to the new modules.

2. `cabal run ntn -- completions bash` outputs a valid Bash completion script containing the function `_ntn_completions` and a `complete` registration line referencing `ntn`.

3. `cabal run ntn -- completions zsh` outputs a valid Zsh completion script starting with `#compdef ntn`, containing `--bash-completion-enriched`, and using `_describe`.

4. `cabal run ntn -- completions fish` outputs a valid Fish completion script containing `complete -c ntn -f` and a `__ntn_complete` function.

5. After sourcing the Zsh completions (`eval "$(cabal run ntn -- completions zsh)"`), pressing Tab after `ntn ` shows all top-level commands with their descriptions.

6. Tab completion also works for subcommands (e.g., `ntn page `) and flags (e.g., `ntn page get --`).

7. `ntn completions --help` shows help text listing the three shell subcommands.

8. The existing `ntn --help` output includes `completions` in the command list.


## Idempotence and Recovery

All steps are additive and idempotent. Creating files that already exist simply overwrites them. Building after any step leaves the codebase in a compilable state (the only exception is if modules are created but not yet registered in the cabal file, in which case they are simply unused). If a build fails, the error will indicate which module has issues; fix and rebuild.

The completion scripts themselves are idempotent — generating them multiple times produces identical output, and sourcing them multiple times has no harmful effect.


## Interfaces and Dependencies

This feature depends only on `optparse-applicative` (already a dependency, version >=0.18) and `text` (already a dependency). No new packages are needed.

The generated shell scripts depend on the `ntn` binary being available on `$PATH` at the time the user presses Tab. This is the standard tradeoff of the delegation-based completion approach: completions always match the actual parser, but the binary must be installed.

At the end of the milestone, the following types and functions must exist:

In `src/NotionCli/Commands/Completions/Types.hs`:

    data CompletionsCommand
      = CompletionsBash
      | CompletionsZsh
      | CompletionsFish

In `src/NotionCli/Commands/Completions/Parser.hs`:

    completionsCommandParser :: Parser CompletionsCommand

In `src/NotionCli/Commands/Completions/Handler.hs`:

    handleCompletionsCommand :: CompletionsCommand -> IO ()
    generateBashCompletion :: Text
    generateZshCompletion :: Text
    generateFishCompletion :: Text

In `src/NotionCli/Commands/Completions.hs`:

    -- re-exports CompletionsCommand, completionsCommandParser, handleCompletionsCommand

In `src/NotionCli/Cli.hs`, the `Command` type gains a new constructor:

    | Completions !CompletionsCommand


Revision note (2026-09-15): Re-audited the completed implementation after the `ntn` rename and
package split. Replaced the stale interactive-only progress item with current completion-protocol
evidence, updated the retrospective, and documented how historical paths map to the current tree.
