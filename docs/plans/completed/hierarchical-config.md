# Add Hierarchical Config System for Multi-Workspace Support

Intention: intention_01kmx1zjsgedpazst0wvdaz915

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, notion-cli reads a single Notion API token from the `NOTION_TOKEN` environment variable. Users who work across multiple Notion workspaces (personal, work, open-source) must manually switch tokens each time, typically by editing `.envrc` or exporting a different value. There is no way to name workspaces, no project-level defaults, and no foundation for future conveniences like command aliases or context switching.

After this change, a user can define named workspaces in a config file, set a default, and override it per-directory or per-invocation. A user working on a project that uses their "work" Notion workspace drops a one-line `.notion-cli.kdl` file in that project directory and never thinks about tokens again. The `NOTION_TOKEN` environment variable continues to work as a fallback for single-workspace users who do not want a config file.

The config system is designed from the start to accommodate future layers: command aliases (like mori's alias system), display preferences, and context management. This plan implements only the workspace layer, but the types, discovery, and resolution architecture are built to grow.


## Progress

- [x] Add kdl-hs dependency to cabal file (2026-03-29)
- [x] Create `NotionCli.Config.Types` with config data types (2026-03-29)
- [x] Create `NotionCli.Config.UserConfig` with discovery and loading (2026-03-29)
- [x] Create `NotionCli.Config.ProjectConfig` with discovery and loading (2026-03-29)
- [x] Create `NotionCli.Config.Resolve` with resolution logic (2026-03-29)
- [x] Refactor `NotionCli.Config` to use the new config subsystem (2026-03-29)
- [x] Add `--workspace` global CLI option (2026-03-29)
- [x] Add `config show` subcommand (2026-03-29)
- [x] Update cabal exposed-modules list (2026-03-29)
- [x] Validate end-to-end: multi-workspace config, project override, CLI flag override, env-var fallback (2026-03-29)
- [x] Verify backwards compatibility: existing `NOTION_TOKEN` usage still works with no config file (2026-03-29)


## Surprises & Discoveries

- `DuplicateRecordFields` causes ambiguous field access when `token` and `baseUrl` appear in both `WorkspaceConfig` and `ResolvedConfig`. Resolved by using record pattern matching (`WorkspaceConfig{token = wsToken, baseUrl = wsBaseUrl}`) instead of field accessor functions.
- The `FullCommand` record field `command` clashed with `Options.Applicative.command` function. Renamed to `cmd`.
- `KDL.many` must be qualified — the `many` from `Prelude` (via `Control.Applicative`) is not in scope for the `DecodeArrow` type.


## Decision Log

- Decision: Use KDL (via kdl-hs) rather than YAML for the config format.
  Rationale: KDL is purpose-built for configuration. The kdl-hs library (BSD-3, version 1.0.1 on Hackage) provides type-safe decoding via `DecodeNode`/`DecodeValue` type classes, analogous to aeson's `FromJSON`. The config structure for notion-cli is simple enough that KDL's node-based syntax is clean and readable. YAML was considered but rejected due to well-known footguns (implicit type coercion, the "Norway problem"), GPL licensing concerns with HsYAML, and the fact that KDL's node syntax maps naturally to workspace definitions. The user also specifically mentioned kdl-hs as a preferred option.
  Date: 2026-03-29

- Decision: Two config layers only (user + project), no automation layer.
  Rationale: The hierarchical config reference pattern from mori uses three layers (user, project, automation). notion-cli's current needs are much simpler: workspace definitions (user-level) and workspace overrides (project-level). Adding an automation layer now would be speculative. The architecture supports adding layers later without restructuring.
  Date: 2026-03-29

- Decision: No merging between layers; project config only overrides workspace selection.
  Rationale: Following the reference pattern's principle that layers are orthogonal concerns. The user config owns workspace definitions (tokens, URLs). The project config only declares which workspace to use. This keeps each file focused and avoids confusing merge semantics.
  Date: 2026-03-29

- Decision: Backwards-compatible with `NOTION_TOKEN` environment variable.
  Rationale: Existing users who have `NOTION_TOKEN` set should not be forced to create a config file. The resolution logic treats `NOTION_TOKEN` as an implicit "default" workspace when no config file is present, preserving the current behavior exactly.
  Date: 2026-03-29

- Decision: Config file uses `~/.config/notion-cli/config.kdl` (XDG) as the primary location.
  Rationale: Follows the XDG Base Directory specification. An environment variable `NOTION_CLI_CONFIG` allows overriding for testing and non-standard setups. No legacy dotfile location is needed since this is a new feature.
  Date: 2026-03-29


## Outcomes & Retrospective

All four milestones completed in a single pass. The hierarchical config system is fully operational:

- User config at `~/.config/notion-cli/config.kdl` with named workspaces and default selection
- Project config at `.notion-cli.kdl` with directory-walking discovery
- `--workspace` / `-w` CLI flag for per-invocation override
- `config show` diagnostic subcommand
- Full backwards compatibility with `NOTION_TOKEN` env var
- KDL decoders using kdl-hs type-safe decoding API

The implementation is extensible for future aliases and context management.


## Context and Orientation

The notion-cli project is a Haskell CLI application that interacts with the Notion API. It is built with GHC 9.12 using the GHC2024 language edition. The project uses `cabal` as its build system and `nix` (via flakes) for the development environment.

The project has this structure:

    app/Main.hs                              Entry point; calls NotionCli.Cli.runCli
    src/NotionCli/Cli.hs                     CLI command routing via optparse-applicative
    src/NotionCli/Config.hs                  Current config: loads NOTION_TOKEN from env
    src/NotionCli/Prelude.hs                 Custom prelude re-exports
    src/NotionCli/Pretty.hs                  ANSI terminal formatting
    src/NotionCli/Pagination.hs              Pagination helper for Notion API
    src/NotionCli/Commands/Page/             Page get/create commands
    src/NotionCli/Commands/Comment/          Comment list command

The current config module (`src/NotionCli/Config.hs`) defines an `AppConfig` record with two fields: `notionToken` (Text) and `notionBaseUrl` (Text, hardcoded to `https://api.notion.com/v1`). The `loadConfig` function reads `NOTION_TOKEN` from the environment and exits with an error if it is not set. The `withNotionClient` function creates a `Methods` record (from the `notion-client` library) using the token and base URL.

The CLI module (`src/NotionCli/Cli.hs`) defines a `Command` sum type with two constructors: `Page` and `Comment`. The `runCli` function parses the command, loads config, creates a Notion client, and dispatches to the appropriate handler. There are currently no global options (like `--workspace`).

The `notion-client` library (version 0.1.0.1 from Hackage) provides the `Methods` record of IO actions for interacting with the Notion API. The two functions we use from it are `getClientEnv :: Text -> IO ClientEnv` (creates an HTTP client environment from a base URL) and `makeMethods :: ClientEnv -> Text -> Methods` (creates the methods record from a client environment and an API token).

The cabal file (`notion-cli.cabal`) lists all exposed modules and dependencies. Key dependencies include `optparse-applicative` for CLI parsing, `aeson` for JSON, `text`, `containers`, `lens`, and `generic-lens`.

KDL (pronounced "cuddle") is a document language designed for configuration files. A KDL document consists of nodes. Each node has a name, zero or more positional arguments, zero or more named properties, and optional child nodes enclosed in braces. The kdl-hs library (version 1.0.1 on Hackage, BSD-3 license) provides parsing (`KDL.parse`, `KDL.decodeFileWith`) and type-safe decoding via `DecodeNode` and `DecodeValue` type classes.


## Plan of Work

The work proceeds in four milestones: (1) add the dependency and define types, (2) implement config discovery and loading, (3) wire into the CLI with resolution logic, and (4) add a diagnostic `config show` subcommand.


### Milestone 1: Types and Dependency

This milestone adds the kdl-hs dependency and defines the config data types that the rest of the system will use. At the end of this milestone, the project compiles with the new types and the kdl-hs dependency resolves successfully. No behavior changes yet.

The new module `src/NotionCli/Config/Types.hs` will contain all config-related types. The user-level config file declares named workspaces and a default workspace. The project-level config file declares which workspace to use.

In `notion-cli.cabal`, add `kdl-hs >= 1.0 && < 1.1` and `directory >= 1.3 && < 1.5` and `filepath >= 1.4 && < 1.6` to the library's `build-depends`. The `directory` package provides `doesFileExist`, `getHomeDirectory`, and `getXdgDirectory`. The `filepath` package provides `</>` and `takeDirectory` for path construction. Add the new modules to `exposed-modules`.

Define these types in `NotionCli.Config.Types`:

    data UserConfig = UserConfig
        { defaultWorkspace :: !(Maybe Text)
        , workspaces :: !(Map Text WorkspaceConfig)
        }

    data WorkspaceConfig = WorkspaceConfig
        { token :: !Text
        , baseUrl :: !Text
        }

    data ProjectConfig = ProjectConfig
        { workspace :: !Text
        }

    data ResolvedConfig = ResolvedConfig
        { workspaceName :: !Text
        , token :: !Text
        , baseUrl :: !Text
        }

    data ConfigSource
        = ConfigFromEnv
        | ConfigFromXDG
        deriving stock (Eq, Show)

    defaultBaseUrl :: Text
    defaultBaseUrl = "https://api.notion.com/v1"

    defaultUserConfig :: UserConfig
    defaultUserConfig = UserConfig Nothing Map.empty

Write `DecodeNode` instances for `WorkspaceConfig` and a `DocumentDecoder` for `UserConfig`. The KDL config file format is:

    // ~/.config/notion-cli/config.kdl
    default-workspace "personal"

    workspace "personal" {
        token "ntn_xxx"
    }

    workspace "work" {
        token "ntn_yyy"
        base-url "https://api.notion.com/v1"
    }

The decoder for `UserConfig` uses `KDL.document` to build a monadic decoder: it reads an optional `default-workspace` node (single positional argument), then reads all `workspace` nodes. Each `workspace` node has a positional argument (the workspace name) and child nodes `token` (required) and `base-url` (optional, defaults to `defaultBaseUrl`).

The project config format is simpler:

    // .notion-cli.kdl
    workspace "work"

The decoder reads a single `workspace` node with one positional argument.

Verify the milestone by running `cabal build` and confirming it compiles.


### Milestone 2: Config Discovery and Loading

This milestone implements the logic to find and load config files from disk. At the end, the config modules can locate and parse both user and project config files, but they are not yet wired into the CLI.

Create `src/NotionCli/Config/UserConfig.hs` with these functions:

    findConfigFile :: IO (Maybe (FilePath, ConfigSource))

This function checks two locations in order: (1) the path in the `NOTION_CLI_CONFIG` environment variable, if set and the file exists; (2) the XDG config directory (`~/.config/notion-cli/config.kdl`), obtained via `getXdgDirectory XdgConfig "notion-cli"` from the `directory` package. The first existing file wins; if neither is found, return `Nothing`.

    loadUserConfig :: IO (Either Text UserConfig)

This function calls `findConfigFile`. If no file is found, it returns `Right defaultUserConfig`. If a file is found, it calls `KDL.decodeFileWith` with the `UserConfig` document decoder. Parse errors are returned as `Left` with a descriptive message.

Create `src/NotionCli/Config/ProjectConfig.hs` with these functions:

    findProjectConfig :: IO (Maybe FilePath)

This function walks up the directory tree from the current working directory, checking each directory for a file named `.notion-cli.kdl`. It stops at the filesystem root. The first match wins. This is implemented by getting the current directory with `getCurrentDirectory`, checking if `.notion-cli.kdl` exists there, and if not, moving to the parent directory (via `takeDirectory`) and repeating. Stop when the parent equals the current directory (root reached).

    loadProjectConfig :: IO (Maybe (Either Text ProjectConfig))

This function calls `findProjectConfig`. If no file is found, it returns `Nothing`. If a file is found, it parses it with `KDL.decodeFileWith` and returns `Just` the result.

Verify the milestone by running `cabal build`.


### Milestone 3: Resolution and CLI Integration

This milestone is the core integration. It wires the config system into the CLI, adds the `--workspace` global option, and preserves backwards compatibility with `NOTION_TOKEN`. At the end of this milestone, users can create a config file and use `--workspace` to select a workspace, or continue using `NOTION_TOKEN` as before.

Create `src/NotionCli/Config/Resolve.hs` with the resolution function:

    resolveConfig :: Maybe Text -> IO ResolvedConfig

The `Maybe Text` parameter is the workspace name from the `--workspace` CLI flag (if provided). The resolution logic proceeds as follows:

1. Load the user config via `loadUserConfig`. If it fails, print a warning to stderr and proceed with `defaultUserConfig`.
2. Load the project config via `loadProjectConfig`. If it fails to parse, print a warning to stderr and proceed as if no project config exists.
3. Determine the active workspace name using this priority order: (a) the `--workspace` CLI flag, if provided; (b) the project config's `workspace` field, if a project config was found; (c) the user config's `defaultWorkspace`, if set; (d) the literal string `"default"`.
4. Look up the workspace in the user config's `workspaces` map. If found, return a `ResolvedConfig` with the workspace name, token, and base URL from the `WorkspaceConfig`.
5. If the workspace is not found in the config, fall back to the `NOTION_TOKEN` environment variable. If `NOTION_TOKEN` is set, return a `ResolvedConfig` with the active workspace name, the token from the environment, and `defaultBaseUrl`. This preserves backwards compatibility.
6. If neither a config workspace nor `NOTION_TOKEN` is available, print an error message to stderr explaining the options (create a config file or set `NOTION_TOKEN`) and exit with failure.

Refactor `src/NotionCli/Config.hs` to become the public API module. It re-exports `ResolvedConfig`, `resolveConfig`, and `withNotionClient`. The `withNotionClient` function is updated to take a `ResolvedConfig` instead of `AppConfig`:

    withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a
    withNotionClient ResolvedConfig{token, baseUrl} action = do
        clientEnv <- getClientEnv baseUrl
        let methods = makeMethods clientEnv token
        action methods

Remove `AppConfig` and `loadConfig` from this module since they are replaced by `ResolvedConfig` and `resolveConfig`.

Modify `src/NotionCli/Cli.hs` to add a global `--workspace` option. Define a `GlobalOpts` record:

    data GlobalOpts = GlobalOpts
        { workspace :: !(Maybe Text)
        }

    data FullCommand = FullCommand
        { globalOpts :: !GlobalOpts
        , command :: !Command
        }

Update the parser to parse `GlobalOpts` alongside the subcommand. The `--workspace` option is optional, takes a string argument, and has help text "Name of the workspace to use". Update `runCli` to pass the workspace name from `GlobalOpts` to `resolveConfig`:

    runCli :: IO ()
    runCli = do
        FullCommand{globalOpts, command} <- execParser opts
        config <- resolveConfig (workspace globalOpts)
        withNotionClient config $ \methods ->
            handleCommand methods command

Verify this milestone by testing four scenarios (described in the Validation section).


### Milestone 4: Config Show Subcommand

This milestone adds a `config show` subcommand that displays the resolved configuration, which config files were found, and which workspace is active. This is a diagnostic tool that helps users verify their setup.

Create `src/NotionCli/Commands/Config/Types.hs`:

    data ConfigCommand = ConfigShow
        deriving stock (Show)

Create `src/NotionCli/Commands/Config/Parser.hs` with a parser for the `config` subcommand. It has one sub-subcommand: `show`.

Create `src/NotionCli/Commands/Config/Handler.hs` with the handler. The `config show` command displays: which config files were found (user config path and source, project config path if any), the list of defined workspaces (names only, not tokens), the active workspace name, and whether the token came from a config file or the `NOTION_TOKEN` environment variable. Tokens are masked in output (show only the first 8 characters followed by `...`).

Create `src/NotionCli/Commands/Config.hs` as the barrel module re-exporting the public API.

Add `Config !ConfigCommand` to the `Command` sum type in `Cli.hs` and wire it into the parser and dispatcher. The `config show` command does not need a Notion client, so it should be dispatched before `withNotionClient` is called. Restructure `runCli` to handle config-only commands separately:

    runCli :: IO ()
    runCli = do
        FullCommand{globalOpts, command} <- execParser opts
        case command of
            Config configCmd -> handleConfigCommand (workspace globalOpts)
            _ -> do
                config <- resolveConfig (workspace globalOpts)
                withNotionClient config $ \methods ->
                    handleCommand methods command

Verify by running `notion-cli config show` with and without a config file.


## Concrete Steps

All commands are run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

After adding the kdl-hs dependency and creating the new modules (Milestones 1-2), run:

    cabal build

Expected output should end with a line like:

    Building library for notion-cli-0.1.0.0..

After wiring the CLI (Milestone 3), test with an existing `NOTION_TOKEN`:

    export NOTION_TOKEN=ntn_test_token
    cabal run notion-cli -- page get SOME_PAGE_ID

This should behave identically to the current behavior.

Test with a config file:

    mkdir -p ~/.config/notion-cli
    cat > ~/.config/notion-cli/config.kdl << 'EOF'
    default-workspace "personal"

    workspace "personal" {
        token "ntn_your_personal_token"
    }

    workspace "work" {
        token "ntn_your_work_token"
    }
    EOF

    cabal run notion-cli -- --workspace work page get SOME_PAGE_ID

After adding `config show` (Milestone 4):

    cabal run notion-cli -- config show

Expected output (approximate):

    Config files:
      User config: ~/.config/notion-cli/config.kdl (XDG)
      Project config: (none)

    Workspaces:
      personal
      work

    Active workspace: personal (from user config default)
    Token: ntn_your...


## Validation and Acceptance

Four scenarios validate the config system end-to-end:

Scenario 1 (backwards compatibility): Unset any config file. Set `NOTION_TOKEN=ntn_test`. Run `cabal run notion-cli -- config show`. The output should show no config files found, one implicit workspace "default", and the token sourced from the environment variable.

Scenario 2 (user config with default workspace): Create `~/.config/notion-cli/config.kdl` with two workspaces and a `default-workspace` declaration. Run `cabal run notion-cli -- config show`. The output should show the user config file, both workspaces listed, and the default workspace active.

Scenario 3 (project override): In a test directory, create `.notion-cli.kdl` containing `workspace "work"`. Run `cabal run notion-cli -- config show` from that directory. The output should show both the user config and project config files, with "work" as the active workspace and a note that it came from the project config.

Scenario 4 (CLI flag override): Run `cabal run notion-cli -- --workspace personal config show`. Regardless of project config, the active workspace should be "personal" with a note that it came from the `--workspace` flag.

Scenario 5 (error case): Unset `NOTION_TOKEN` and remove any config files. Run `cabal run notion-cli -- page get anything`. The output should be a clear error message explaining how to set up a config file or set the environment variable, followed by a non-zero exit code.


## Idempotence and Recovery

All steps in this plan are additive. New modules are created; the existing `Config.hs` is refactored but its public interface (`withNotionClient`) is preserved with a new type. If any step fails partway, the previous commit leaves the codebase in a compiling state, and the failing step can be retried.

The config file discovery is read-only and idempotent. Loading config files multiple times produces the same result. The resolution logic is a pure function of its inputs (config files + env var + CLI flag) with no side effects beyond reading the environment.

If a config file has a syntax error, the system prints a warning and falls back to defaults (for user config) or ignores the file (for project config). This means a broken config file never prevents the CLI from running entirely when `NOTION_TOKEN` is available as a fallback.


## Interfaces and Dependencies

New dependencies added to `notion-cli.cabal`:

    kdl-hs       >= 1.0   && < 1.1    -- KDL parser and decoder
    directory    >= 1.3   && < 1.5    -- File existence checks, XDG paths
    filepath     >= 1.4   && < 1.6    -- Path manipulation

New modules and their key exports:

In `src/NotionCli/Config/Types.hs`, define:

    data UserConfig = UserConfig
        { defaultWorkspace :: !(Maybe Text)
        , workspaces :: !(Map Text WorkspaceConfig)
        }
    data WorkspaceConfig = WorkspaceConfig
        { token :: !Text
        , baseUrl :: !Text
        }
    data ProjectConfig = ProjectConfig
        { workspace :: !Text
        }
    data ResolvedConfig = ResolvedConfig
        { workspaceName :: !Text
        , token :: !Text
        , baseUrl :: !Text
        }
    data ConfigSource = ConfigFromEnv | ConfigFromXDG
    defaultBaseUrl :: Text
    defaultUserConfig :: UserConfig

In `src/NotionCli/Config/UserConfig.hs`, define:

    findConfigFile :: IO (Maybe (FilePath, ConfigSource))
    loadUserConfig :: IO (Either Text UserConfig)

In `src/NotionCli/Config/ProjectConfig.hs`, define:

    findProjectConfig :: IO (Maybe FilePath)
    loadProjectConfig :: IO (Maybe (Either Text ProjectConfig))

In `src/NotionCli/Config/Resolve.hs`, define:

    data TokenSource = FromConfig | FromEnv | FromFlag
    resolveConfig :: Maybe Text -> IO ResolvedConfig

In `src/NotionCli/Config.hs` (refactored), re-export:

    ResolvedConfig (..)
    resolveConfig
    withNotionClient :: ResolvedConfig -> (Methods -> IO a) -> IO a

In `src/NotionCli/Commands/Config.hs` and submodules:

    data ConfigCommand = ConfigShow
    configCommandParser :: Parser ConfigCommand
    handleConfigCommand :: Maybe Text -> ConfigCommand -> IO ()
