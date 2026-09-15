---
id: 23
slug: agent-assist-command
title: "Add Agent Assist Command"
kind: exec-plan
created_at: 2026-04-01T13:59:16Z
intention: "intention_01kn3pvqnbeczrz8szmhwxdgav"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Marked the direct Claude launcher work as superseded by ExecPlan 45."
---


# Add Agent Assist Command

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, a user can run `ntn agent assist` to launch a Claude Code session
pre-loaded with full context about their Notion workspace — resolved workspace config,
available notion-cli commands, help topic summaries, and alias state. The AI assistant will
understand the user's notion-cli installation and can immediately help them accomplish tasks
against their Notion workspace without needing to be told about the tool's capabilities.

Running `ntn agent assist --debug` prints the assembled system prompt to stdout for
inspection and iteration.


## Progress

- [x] Create `src/NotionCli/Commands/Agent/Types.hs` with `AgentCommand` type (2026-04-01)
- [x] Create `src/NotionCli/Commands/Agent/prompts/assist.md` prompt template (2026-04-01)
- [x] Create `src/NotionCli/Commands/Agent/Handler.hs` with context assembly and process spawning (2026-04-01)
- [x] Create `src/NotionCli/Commands/Agent/Parser.hs` with optparse-applicative parser (2026-04-01)
- [x] Create `src/NotionCli/Commands/Agent.hs` re-export module (2026-04-01)
- [x] Wire `Agent` command into `NotionCli.Cli` (Command type, parser, dispatch) (2026-04-01)
- [x] Add `"agent"` to `builtinCommands` in `NotionCli.CommandAlias` (2026-04-01)
- [x] Register new modules in `notion-cli.cabal` exposed-modules (2026-04-01)
- [x] Build and verify compilation with `nix build` (2026-04-01)
- [x] Test `ntn agent assist --debug` to verify prompt output (2026-04-01)
- [-] Test the original direct Claude Code launcher. {disposition=superseded-by, by=docs/plans/45-migrate-ntn-agent-assist-to-baikai-interactive-launcher.md}


## Surprises & Discoveries

- Nix flakes only sees git-tracked files. New source files must be `git add`-ed before `nix build` will find them, even with uncommitted changes. The error message ("can't find source for NotionCli/Commands/Agent") was the clue.


## Decision Log

- Decision: Agent command does not require a Notion API client — it only needs `ResolvedConfig`
  Rationale: The assist command assembles context from local config and static knowledge of commands, then spawns Claude Code. It does not call the Notion API itself. This places it in the same dispatch category as `alias` in `Cli.hs` (needs config but not `Methods`).
  Date: 2026-03-31

- Decision: Use file-embed for the prompt template rather than inline Haskell strings
  Rationale: The guide recommends file-embed for prompts > 50 lines. The assist prompt will be substantial. `file-embed` is already a dependency used by `Help.Handler`. This keeps the prompt readable and editable as a standalone `.md` file.
  Date: 2026-03-31

- Decision: Use simple `Text.replace` substitution for template variables (not a template engine)
  Rationale: Per the guide, `{{variable}}` + `Text.replace` is deliberately simple and sufficient for prompt templates. No conditionals or loops are needed — sections that should be omitted return `""`.
  Date: 2026-03-31

- Decision: Start with the `assist` subcommand only, not `bootstrap` or `context`
  Rationale: The guide describes multiple variants (assist, bootstrap, context). Starting with `assist` delivers the core value. The subcommand structure (`agent assist`, `agent bootstrap`) is set up from the start so future variants can be added without restructuring.
  Date: 2026-03-31

- Decision: Spawn `claude` binary found via `findExecutable`, similar to fzf detection pattern
  Rationale: The existing `Fzf.hs` module demonstrates the exact pattern: detect binary, build args, create process with `delegate_ctlc = True`. We follow the same approach for spawning Claude Code.
  Date: 2026-03-31


## Outcomes & Retrospective

Both milestones implemented in a single pass — the handler includes both `--debug` prompt printing and `launchClaude` subprocess spawning. All validation criteria met except live Claude launch (requires manual testing by the user).

- 5 new files created, 3 existing files modified
- No new cabal dependencies — `file-embed`, `process`, and `directory` were already present
- The prompt template rendered correctly with workspace-specific values from `ResolvedConfig`
- The subcommand structure (`agent assist`) is ready for future variants (`agent bootstrap`, etc.)

Refresh outcome (2026-09-15): EP-45 replaced the direct `System.Process` launcher with Baikai's
Claude/Codex interactive launchers, so the remaining smoke for this original implementation is no
longer runnable or useful. This plan is complete as historical delivery; current launcher behavior
is owned by [EP-45](docs/plans/45-migrate-ntn-agent-assist-to-baikai-interactive-launcher.md).


## Context and Orientation

### Project Overview

`notion-cli` is a Haskell CLI tool for interacting with the Notion API. It is built with
`optparse-applicative` for argument parsing, uses KDL config files, and has a modular
command structure under `src/NotionCli/Commands/`.

### Key Files

- **`src/NotionCli/Cli.hs`** — Main CLI entry point. Defines the `Command` sum type (line 33),
  `commandsParser` (line 67), and `runCli` (line 100) which dispatches commands. Commands that
  don't need a Notion API client are dispatched before `withNotionClient` (lines 112–116).

- **`src/NotionCli/CommandAlias.hs`** — Defines `builtinCommands` (line 12), the list of
  command names that cannot be shadowed by user-defined command aliases.

- **`src/NotionCli/Fzf.hs`** — The only existing subprocess-spawning module. Uses
  `System.Process.createProcess` with `delegate_ctlc = True` (line 179). This is the
  pattern to follow for spawning Claude Code.

- **`src/NotionCli/Commands/Help/Handler.hs`** — Demonstrates the `file-embed` pattern:
  `$(embedStringFile "help/config.md")` (line 16). Template Haskell splice paths are relative
  to the package root.

- **`src/NotionCli/Config/Types.hs`** — Defines `ResolvedConfig` (line 43) with fields
  `workspaceName`, `token`, `baseUrl`, `dataDir`, etc.

- **`src/NotionCli/Config/Resolve.hs`** — Exports `resolveConfig :: Maybe Text -> IO ResolvedConfig`.

- **`notion-cli.cabal`** — Package definition. New modules must be added to `exposed-modules`
  (line 33). `file-embed` is already in `build-depends` (line 119). `process` is already in
  `build-depends` (line 127).

### Command Module Pattern

Every command group follows this structure:

```text
src/NotionCli/Commands/<Name>/
├── Types.hs    — Data types for the command (sum type of subcommands)
├── Parser.hs   — optparse-applicative parser
├── Handler.hs  — Implementation (IO actions)
└── ...         — Optional extras (Print.hs, etc.)

src/NotionCli/Commands/<Name>.hs  — Re-export module
```

The re-export module exports `(<Name>Command, <name>CommandParser, handle<Name>Command)`.

### Terms

- **`ResolvedConfig`** — The fully-resolved configuration for a workspace, combining user
  config, project config, CLI flags, and environment variables.
- **`FzfConfig`** — Runtime capability detection for the fzf binary.
- **`file-embed`** — A Haskell library that uses Template Haskell to embed file contents
  as string literals at compile time.
- **`delegate_ctlc`** — A `CreateProcess` option that forwards Ctrl-C to the child process
  instead of the parent catching it.
- **`--append-system-prompt`** — Claude Code CLI flag that adds context to the AI's system
  prompt without replacing its base instructions.


## Plan of Work

### Milestone 1: Command types, parser, and prompt template

**Scope:** Create the Agent command module skeleton — types, parser, prompt template file,
and handler that assembles the prompt from resolved config and embedded template. Wire
everything into `Cli.hs`. At the end, `ntn agent assist --debug` prints the
assembled prompt.

**Files to create:**

1. **`src/NotionCli/Commands/Agent/Types.hs`** — Define `AgentCommand` as a sum type with
   one constructor `AgentAssist !AssistOpts`. Define `AssistOpts` with a `debug :: !Bool`
   field. This mirrors the pattern in `Commands/Config/Types.hs`.

2. **`src/NotionCli/Commands/Agent/prompts/assist.md`** — The prompt template with
   `{{variable}}` placeholders. Contains sections: Project Identity (workspace name, base URL,
   data dir), Available Commands (full command reference), Help Topics (summary list),
   and Usage Guidance (how the AI should use notion-cli to help the user).

3. **`src/NotionCli/Commands/Agent/Handler.hs`** — Uses `{-# LANGUAGE TemplateHaskell #-}`
   to embed `prompts/assist.md` via `embedStringFile`. Defines `handleAgentCommand` that:
   - Takes `ResolvedConfig` and `AgentCommand`
   - Builds substitution variables from config
   - Renders the template via `foldl' Text.replace`
   - In debug mode: prints the prompt to stdout
   - In normal mode: finds the `claude` binary, builds args, spawns the process

4. **`src/NotionCli/Commands/Agent/Parser.hs`** — Defines `agentCommandParser :: Parser AgentCommand`
   using `subparser` with a `command "assist"` entry. The assist parser has a `--debug` switch.

5. **`src/NotionCli/Commands/Agent.hs`** — Re-export module following the standard pattern.

**Files to modify:**

6. **`src/NotionCli/Cli.hs`** — Add `Agent !AgentCommand` constructor to `Command` (line 44).
   Add import for `NotionCli.Commands.Agent`. Add `command "agent"` to `commandsParser`
   (after the `help` entry). Add dispatch case in `runCli` alongside `Alias` (needs
   `resolveConfig` but not `withNotionClient`). Add unreachable case in `handleCommand`.

7. **`src/NotionCli/CommandAlias.hs`** — Add `"agent"` to the `builtinCommands` list (line 12).

8. **`notion-cli.cabal`** — Add the four new modules to `exposed-modules`.

**Acceptance:** `nix build` succeeds. `ntn agent assist --debug` prints a
well-formed system prompt containing the active workspace name and available commands.

### Milestone 2: Claude Code subprocess launch

**Scope:** Implement the process-spawning path so `ntn agent assist` (without `--debug`)
launches Claude Code with the assembled prompt. At the end, running the command opens an
interactive Claude Code session with full notion-cli context.

**Files to modify:**

1. **`src/NotionCli/Commands/Agent/Handler.hs`** — Add `launchClaude` function that:
   - Uses `findExecutable "claude"` to locate the binary (error if not found)
   - Builds args: `["--permission-mode", "plan", "--append-system-prompt", prompt]`
     plus an `--allowedTools` list scoped to notion-cli operations
   - Creates the process with `delegate_ctlc = True`, all std streams set to `Inherit`
   - Waits for the process and propagates its exit code via `exitWith`

**Acceptance:** `ntn agent assist` launches an interactive Claude Code session.
The Claude session understands the notion-cli commands and can assist with workspace tasks.


## Concrete Steps

All commands run from the project root: `/Users/shinzui/Keikaku/bokuno/notion-cli`

### Milestone 1

**Step 1:** Create the directory for prompt templates:

```bash
mkdir -p src/NotionCli/Commands/Agent/prompts
```

**Step 2:** Create the four Haskell source files and the prompt template (details in
Plan of Work above).

**Step 3:** Update `Cli.hs`, `CommandAlias.hs`, and `notion-cli.cabal`.

**Step 4:** Build:

```bash
nix build
```

Expected: successful build with no errors.

**Step 5:** Test debug mode:

```bash
nix run .#notion-cli-exe -- agent assist --debug
```

Expected output: a multi-section markdown prompt starting with `# Notion CLI Assistant`
and containing workspace-specific values.

### Milestone 2

**Step 6:** Implement `launchClaude` in Handler.hs.

**Step 7:** Build:

```bash
nix build
```

**Step 8:** Test launch:

```bash
nix run .#notion-cli-exe -- agent assist
```

Expected: Claude Code launches with the notion-cli context visible in its system prompt.
The session understands commands like `ntn page get`, `ntn search`, etc.


## Validation and Acceptance

1. **Compilation:** `nix build` completes without errors.

2. **Debug output:** `ntn agent assist --debug` prints:
   - A `# Notion CLI Assistant` header
   - A `## Workspace` section with the resolved workspace name
   - A `## Available Commands` section listing all notion-cli subcommands
   - A `## Help Topics` section listing available help topics

3. **Claude launch:** `ntn agent assist` spawns a Claude Code session. Within the
   session, asking "What commands does notion-cli have?" produces an accurate answer based
   on the injected context.

4. **Signal forwarding:** Pressing Ctrl-C during the Claude session terminates it cleanly
   (no orphan process).

5. **Missing claude binary:** Running `ntn agent assist` when `claude` is not on PATH
   prints a clear error message and exits with a non-zero code.

6. **Help integration:** `ntn agent --help` shows the `assist` subcommand with
   a description.


## Idempotence and Recovery

All steps are idempotent — files can be rewritten and the build re-run safely. If compilation
fails, fix the error and re-run `nix build`. No database migrations, no irreversible state
changes.

If the prompt template needs iteration, edit `src/NotionCli/Commands/Agent/prompts/assist.md`
and rebuild. Use `--debug` to inspect changes without launching a session.


## Interfaces and Dependencies

### Existing dependencies (no new additions needed)

- **`file-embed`** (`Data.FileEmbed.embedStringFile`) — compile-time file embedding
- **`process`** (`System.Process.createProcess`, `proc`, `waitForProcess`) — subprocess spawning
- **`optparse-applicative`** (`Options.Applicative`) — CLI argument parsing
- **`directory`** (`System.Directory.findExecutable`) — binary detection
- **`text`** (`Data.Text`, `Data.Text.IO`) — text manipulation

### New modules and their signatures

In `src/NotionCli/Commands/Agent/Types.hs`:

```haskell
data AssistOpts = AssistOpts { debug :: !Bool }
data AgentCommand = AgentAssist !AssistOpts
```

In `src/NotionCli/Commands/Agent/Parser.hs`:

```haskell
agentCommandParser :: Parser AgentCommand
```

In `src/NotionCli/Commands/Agent/Handler.hs`:

```haskell
handleAgentCommand :: ResolvedConfig -> AgentCommand -> IO ()
```

In `src/NotionCli/Commands/Agent.hs`:

```haskell
-- Re-exports: AgentCommand, agentCommandParser, handleAgentCommand
```


Revision note (2026-09-15): Closed the obsolete direct-launch smoke as superseded by EP-45 and
updated the retrospective to point at the current Baikai-owned implementation.
