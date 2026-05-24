---
id: 26
slug: add-kit-command
title: "Add Kit Command for Distributable Skills and Subagents"
kind: exec-plan
created_at: 2026-04-04T04:30:35Z
intention: "intention_01kn9xz1e6evh8f7yx5a7fp972"
---


# Add Kit Command for Distributable Skills and Subagents

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change a user can run `ntn kit install <name>` to install a Claude Code skill or subagent from a remote GitHub repository (`notion-kit`), making it available in subsequent `ntn agent assist` sessions. The kit command provides a full lifecycle: list available content, install to user or project scope, update, uninstall, and inspect status. Skills installed via `ntn kit` appear as slash commands inside Claude Code sessions launched by `ntn agent assist`, and subagents become available for the Agent tool. This decouples skill distribution from binary releases, so new skills can be shipped by pushing to the `notion-kit` repository without cutting a new CLI release.


## Progress

- [x] Milestone 1: Create the `notion-kit` GitHub repository with manifest and README (2026-04-03)
- [x] Milestone 2: Add Kit command types, parser, and handler to notion-cli (2026-04-03)
- [x] Milestone 3: Register Kit modules in cabal file and wire into CLI dispatch (2026-04-03)
- [x] Milestone 4: Integrate kit directories into agent session launch (2026-04-03)
- [x] Milestone 5: Add help topic and verify end-to-end flow (2026-04-03)


## Surprises & Discoveries

- The `Data.List (foldl')` import in `Agent/Handler.hs` produces a redundant-import warning under GHC2024 because `foldl'` is now in Prelude. This is pre-existing and not introduced by this plan.
- The `Control.Monad (when)` re-export from `NotionCli.Prelude` made the explicit import in Kit.hs redundant. Caught during first build.


## Decision Log

- Decision: Use `ntn` as the project slug in all paths (`~/.cache/ntn/kit/`, `~/.config/ntn/agents/`, `.ntn/agents/`).
  Rationale: The executable was renamed from `notion-cli` to `ntn` in plan 24. The user config already lives at `~/.config/ntn/config.kdl`. Using `ntn` keeps all filesystem paths consistent with the executable name and the existing XDG layout.
  Date: 2026-04-03

- Decision: Keep all types, parser, and handler in a single module `NotionCli.Commands.Kit` rather than splitting into Types/Parser/Handler submodules.
  Rationale: The mori reference implementation is a single ~490-line module. The kit command is self-contained with no cross-cutting concerns, so a single file keeps it simple and easy to navigate. This differs from the multi-module pattern used by other commands (Page, Block, etc.) which have richer type hierarchies and print modules.
  Date: 2026-04-03

- Decision: Kit command dispatches without requiring a Notion API client or resolved config.
  Rationale: Kit operations are purely filesystem and git operations. Wiring it into the early dispatch in `runCli` (alongside Completions, Config, Help) avoids forcing the user to have a valid Notion token configured just to manage skills.
  Date: 2026-04-03

- Decision: Use `https://github.com/shinzui/notion-kit.git` as the kit repository URL.
  Rationale: Follows the `<project>-kit` naming convention from the pattern document. The repo does not exist yet and will be created in Milestone 1.
  Date: 2026-04-03


## Outcomes & Retrospective

All five milestones delivered. The `ntn kit` command is fully functional with list, install, update, uninstall, and status subcommands. The notion-kit GitHub repository is live at https://github.com/shinzui/notion-kit with an empty manifest ready for skills and agents to be added. The agent session integration passes `--add-dir` flags for kit directories when they exist on disk. A help topic is available via `ntn help kit`. The implementation closely follows the mori reference at ~340 lines in a single module. No new library dependencies were needed.


## Context and Orientation

This section describes the current state of the codebase relevant to the kit feature.

**Project identity.** The project is `notion-cli`, a Haskell CLI for interacting with Notion workspaces. The executable is named `ntn`. It is built with Nix and Cabal, using GHC 9.12.2 (language edition GHC2024). The cabal file is at `notion-cli.cabal` and the Nix flake is at `flake.nix`.

**CLI dispatch architecture.** The main CLI module is `src/NotionCli/Cli.hs`. It defines a `Command` sum type with one constructor per top-level command (Page, Block, Agent, etc.) and a `FullCommand` that pairs global options (currently just `--workspace`) with a command. Parsing uses `optparse-applicative`. The dispatch function `runCli` handles some commands early (without creating a Notion client) — specifically `Completions`, `Config`, `Help`, `Alias`, and `Agent` — and the rest go through `handleCommand` which requires a `Methods` value from the notion-client library.

**Command module pattern.** Most commands follow a three-module pattern: `Commands/Foo/Types.hs` (data types), `Commands/Foo/Parser.hs` (optparse-applicative parsers), `Commands/Foo/Handler.hs` (command execution), re-exported through `Commands/Foo.hs`. However, commands that are self-contained can be a single module. The Kit command will be a single module because all its types, parsers, and handlers are cohesive and not shared with other modules.

**Agent command.** The agent command (`src/NotionCli/Commands/Agent/Handler.hs`) currently launches `claude` with `--permission-mode plan`, a set of `--allowedTools`, and an `--append-system-prompt` built from an embedded template. It does not currently pass `--add-dir` flags. After this plan, the agent handler will discover kit installation directories and pass them via `--add-dir` so that Claude Code can find installed skills and subagents.

**Existing dependencies.** The cabal file already depends on `aeson` (JSON parsing), `directory` (filesystem operations), `filepath` (path manipulation), `process` (spawning git), `optparse-applicative` (CLI parsing), and `text`. No new library dependencies are needed for the kit command.

**XDG conventions.** User config lives at `~/.config/ntn/config.kdl` (resolved via `XDG_CONFIG_HOME`). The data directory defaults to `~/.local/share/ntn/`. The kit command will use `~/.cache/ntn/kit/` for the git cache and `~/.config/ntn/agents/` for user-scope installations, following XDG conventions.

**Prelude.** The project uses a custom prelude at `src/NotionCli/Prelude.hs` that re-exports `Control.Monad` helpers (`forM_`, `unless`, `void`, `when`), `Data.Aeson` (`FromJSON`, `ToJSON`, `Value`), `Data.Maybe` helpers, `Data.Text` (`Text`), and `GHC.Generics` (`Generic`).

**Reference implementation.** The mori-cli project at `/Users/shinzui/Keikaku/bokuno/mori-project/mori/mori-cli/src/Mori/Command/Kit.hs` contains a complete 493-line implementation of the kit pattern. The notion-cli implementation will adapt this, replacing `mori` with `ntn` in all paths and adjusting module naming to match the `NotionCli.Commands.Kit` convention.

**Kit repository.** The `notion-kit` GitHub repository does not yet exist. It will be created in Milestone 1 with an empty manifest and a README.

**Help system.** Help topics are embedded markdown files in `help/` (e.g., `help/aliases.md`), compiled into the binary via `embedStringFile` in `src/NotionCli/Commands/Help/Handler.hs`. Each topic is a `HelpTopic` record with `topicName`, `topicDescription`, and `topicContent`. The handler maintains a `helpTopics :: [HelpTopic]` list. A new `help/kit.md` file will be added.


## Plan of Work

The work is divided into five milestones. Each milestone produces a working, compilable codebase.


### Milestone 1: Create the notion-kit GitHub Repository

This milestone creates the external `notion-kit` repository on GitHub with the expected structure. At the end, `https://github.com/shinzui/notion-kit` will exist as a public repository containing a `kit.json` manifest (with empty skills and agents arrays), a README, and the directory skeleton (`skills/`, `agents/`).

Create the repository locally, populate it, and push to GitHub using the `gh` CLI. The manifest format is a JSON file with three fields: `version` (integer, set to 1), `skills` (array of skill entries), and `agents` (array of agent entries). For now both arrays are empty since no skills have been authored yet.

Acceptance: `git clone https://github.com/shinzui/notion-kit.git` succeeds and the clone contains `kit.json` with `{"version": 1, "skills": [], "agents": []}`.


### Milestone 2: Add Kit Command Module

This milestone adds the Kit command implementation to notion-cli as a single Haskell module at `src/NotionCli/Commands/Kit.hs`. The module contains all types, parsers, and handler logic.

The module structure follows the mori reference implementation closely. The key types are:

`KitCommand` — a sum type with five constructors: `KitList`, `KitInstall`, `KitUpdate`, `KitUninstall`, `KitStatus`. Each constructor that takes options wraps a record type.

`KitManifest`, `SkillEntry`, `AgentEntry` — data types that mirror the JSON structure of `kit.json`, deriving `FromJSON` via `Generic` with field names matching JSON keys exactly.

`KitScope` — `UserScope | ProjectScope` to distinguish between user-global and project-local installation.

`KitItem` — `KitSkillItem !SkillEntry | KitAgentItem !AgentEntry` as a resolved lookup result.

The parser uses `hsubparser` from `Options.Applicative` with five subcommands (`list`, `install`, `update`, `uninstall`, `status`), defaulting to `list` when no subcommand is given.

The handler functions implement:

`listAvailable` — clones or pulls the kit repo, loads the manifest, and prints skills and agents in aligned columns.

`installItem` — looks up the named item in the manifest, copies files from the cache to the appropriate scope directory. Skills go to `<target>/.claude/skills/<name>/` and agents go to `<target>/.claude/agents/<name>.md`.

`updateKit` — pulls latest, then re-installs all currently-installed items (or a specific one if named).

`uninstallItem` — removes the skill directory or agent file from the specified scope.

`kitStatus` — scans both scope directories for installed items and prints a table with NAME, TYPE, and SCOPE columns.

The git operations use `System.Process.readProcessWithExitCode` to shell out to `git`. The clone uses `--depth 1` for efficiency. Pull failures degrade gracefully — if the cache has a valid `kit.json`, operations continue with a warning to stderr.

Directory paths:

- Cache: `~/.cache/ntn/kit/` (shallow clone of notion-kit repo)
- User scope: `~/.config/ntn/agents/` (skills and agents available across all projects)
- Project scope: `.ntn/agents/` (skills and agents scoped to the current project, can be version-controlled)

Within each scope directory, Claude Code's `--add-dir` discovery expects `.claude/skills/<name>/SKILL.md` for skills and `.claude/agents/<name>.md` for agents. So the full installed path for a user-scope skill named `foo` is `~/.config/ntn/agents/.claude/skills/foo/SKILL.md`.

Because `DuplicateRecordFields` is enabled project-wide, the module defines explicit accessor functions (`skillName`, `agentNameOf`, etc.) to avoid ambiguity when accessing fields shared across `SkillEntry` and `AgentEntry`.

Acceptance: The module compiles. Running `cabal build` succeeds with no errors or warnings from the Kit module.


### Milestone 3: Register in Cabal and Wire into CLI Dispatch

This milestone makes the kit command accessible via `ntn kit`.

In `notion-cli.cabal`, add `NotionCli.Commands.Kit` to the `exposed-modules` list in the library section.

In `src/NotionCli/Cli.hs`, make three changes:

First, add an import for the Kit module:

    import NotionCli.Commands.Kit (KitCommand, kitCommandParser, handleKitCommand)

Second, add a `Kit !KitCommand` constructor to the `Command` sum type.

Third, add a `"kit"` entry to `commandsParser` alongside the existing commands:

    command "kit" (info (Kit <$> kitCommandParser <**> helper) (progDesc "Manage Claude Code skills and subagents"))

Fourth, add a dispatch case in `runCli` for `Kit` in the early-dispatch section (before the Notion client is created), since kit operations need no API token:

    Kit kitCmd -> handleKitCommand kitCmd

Fifth, add an unreachable case in `handleCommand`:

    Kit _ -> error "unreachable: kit commands handled before client creation"

Acceptance: `ntn kit --help` prints the kit subcommand help. `ntn kit list` attempts to clone the notion-kit repo and shows an empty listing. `ntn --help` shows `kit` in the command list.


### Milestone 4: Integrate Kit Directories into Agent Session

This milestone wires installed kit skills and subagents into the `ntn agent assist` session so that Claude Code discovers them.

In `src/NotionCli/Commands/Agent/Handler.hs`, add a function `agentDirsForSession` that resolves both the user-scope and project-scope agent directories, filtering to only those that exist on disk:

    agentDirsForSession :: IO [FilePath]

This function checks for `~/.config/ntn/agents/` and `.ntn/agents/` (relative to the current directory), returning only the paths that exist.

Then modify `launchClaude` to accept a list of add-dir paths and include them in the claude arguments as `--add-dir <path>` flags. The `handleAgentCommand` function calls `agentDirsForSession` and passes the results to `launchClaude`.

When Claude Code receives these `--add-dir` flags, it automatically scans each directory for `.claude/skills/` and `.claude/agents/` subdirectories, making any installed kit content available in the session.

Acceptance: After running `ntn kit install <some-skill>`, running `ntn agent assist --debug` prints arguments that include `--add-dir` with the path to the scope directory where the skill was installed.


### Milestone 5: Add Help Topic and End-to-End Verification

This milestone adds a help topic for the kit command and verifies the complete end-to-end flow.

Create `help/kit.md` with documentation covering all five subcommands, installation scopes, cache management, and how installed content integrates with `ntn agent assist`.

In `src/NotionCli/Commands/Help/Handler.hs`, add the new topic to the `helpTopics` list using `embedStringFile "help/kit.md"`.

To verify the end-to-end flow:

1. `ntn kit list` — should show "No items available" (the kit repo has no skills yet).
2. `ntn kit status` — should show "No kit items installed."
3. `ntn help kit` — should display the help topic.
4. `ntn --help` — should list `kit` among the commands.
5. `ntn kit --help` — should list all five subcommands.

Acceptance: All five verification commands produce the expected output. The project builds cleanly with `cabal build` and passes formatting with `nix fmt`.


## Concrete Steps

All commands assume the working directory is `/Users/shinzui/Keikaku/bokuno/notion-cli` unless otherwise noted.

**Milestone 1** — Create the notion-kit repository. Run from a temporary directory:

    cd /tmp
    mkdir notion-kit && cd notion-kit
    git init

Create `kit.json`:

    {
      "version": 1,
      "skills": [],
      "agents": []
    }

Create `README.md`, create `skills/` and `agents/` directories (with `.gitkeep` files to track empty dirs), then:

    gh repo create shinzui/notion-kit --public --source=. --push

Expected: the repo is live at `https://github.com/shinzui/notion-kit`.

**Milestones 2–5** — All edits are in the notion-cli repository. After each milestone:

    cabal build

Expected: clean build with no warnings from new code.

Before committing:

    nix fmt

After all milestones, verify:

    cabal run ntn -- kit list
    cabal run ntn -- kit status
    cabal run ntn -- help kit
    cabal run ntn -- kit --help
    cabal run ntn -- agent assist --debug


## Validation and Acceptance

The feature is complete when:

1. `ntn kit list` clones the notion-kit repository on first run and displays available items (currently empty).
2. `ntn kit status` reports no items installed when nothing has been installed.
3. `ntn kit install <name>` copies files from the cached repository to the appropriate scope directory.
4. `ntn kit uninstall <name>` removes the installed files.
5. `ntn kit update` pulls the latest changes and re-installs currently installed items.
6. `ntn agent assist --debug` output includes `--add-dir` flags pointing to kit agent directories (when those directories exist).
7. `ntn help kit` displays the kit help topic.
8. The project builds cleanly with `cabal build` and formats cleanly with `nix fmt`.

For items 3–5, verification requires at least one skill or agent in the notion-kit repository. These can be added in a follow-up plan, or a temporary test skill can be pushed to notion-kit during verification and removed afterward.


## Idempotence and Recovery

All kit operations are idempotent:

- `kit install` overwrites existing files with the latest cached version. Re-running is safe.
- `kit uninstall` on a non-installed item prints a message and exits cleanly (no error code).
- `kit update` is a pull + re-copy. Running it multiple times just refreshes.
- The cache at `~/.cache/ntn/kit/` is disposable. Deleting it causes a re-clone on next use.

If `git clone` fails on first use and no cache exists, the command prints an error and exits with failure. If `git pull` fails but the cache has a valid `kit.json`, the command continues with a warning — this enables offline operation after the initial clone.


## Interfaces and Dependencies

No new library dependencies. All required packages are already in `notion-cli.cabal`:

- `aeson` — parsing `kit.json`
- `directory` — `createDirectoryIfMissing`, `copyFile`, `doesDirectoryExist`, `doesFileExist`, `getHomeDirectory`, `getCurrentDirectory`, `listDirectory`, `removeDirectoryRecursive`, `removeFile`
- `filepath` — `</>`, `takeFileName`
- `process` — `readProcessWithExitCode` for git operations
- `text` — text manipulation
- `optparse-applicative` — command parsing

The new module and its exports:

In `src/NotionCli/Commands/Kit.hs`, define and export:

    KitCommand — sum type for kit subcommands
    kitCommandParser :: Parser KitCommand — optparse-applicative parser
    handleKitCommand :: KitCommand -> IO () — command dispatcher

In `src/NotionCli/Commands/Agent/Handler.hs`, add and export:

    agentDirsForSession :: IO [FilePath] — resolve kit directories for --add-dir

The `launchClaude` function signature changes from `Text -> IO ()` to `[FilePath] -> Text -> IO ()` to accept add-dir paths.
