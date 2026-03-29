# Add Workspace-Scoped Data Directories and Alias Status Command

Intention: intention_01kmx42tsqej9vkas3vasb3me8

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Currently, all alias data lives in a single SQLite database at `~/.local/share/notion-cli/aliases.db` regardless of which workspace is active. There is no way to isolate alias data for testing or keep separate databases for different workspaces. A user who wants a local, throwaway alias database for development or testing must set the `NOTION_CLI_DATA` environment variable manually each time.

After this change, the config file can specify a `data-dir` per workspace, and the project config can also specify a `data-dir` to override it. The alias system will use the resolved data directory to locate the SQLite database. A user testing locally can point a workspace at a project-local directory (e.g., `.notion-cli/`), while production workspaces continue using the global XDG data directory. A new `alias status` command shows the full resolved configuration (config file paths, active workspace, token source, data directory) alongside the database state (file path, size, alias count), giving a single-command view of what is active and where data lives.

For example:

    # User config (~/.config/notion-cli/config.kdl):
    workspace "personal" {
        token "ntn_xxx"
    }
    workspace "test" {
        token "ntn_yyy"
        data-dir "/tmp/notion-test"
    }

    # Project config (.notion-cli.kdl):
    workspace "dev"
    data-dir ".notion-cli"

    # Check full status — config and DB state in one view:
    notion-cli alias status
    #   Config
    #     User config:     ~/.config/notion-cli/config.kdl (XDG)
    #     Project config:  /Users/me/project/.notion-cli.kdl
    #     Workspace:       dev (from project config)
    #     Token:           ntn_xxxx... (from config file)
    #
    #   Alias Database
    #     Data directory:  /Users/me/project/.notion-cli (from project config)
    #     Database:        /Users/me/project/.notion-cli/aliases.db
    #     File size:       4.1 KB
    #     Aliases:         2

    # Use a different workspace to see its config:
    notion-cli -w personal alias status
    #   Config
    #     ...
    #     Workspace:       personal (from --workspace flag)
    #
    #   Alias Database
    #     Data directory:  /Users/me/.local/share/notion-cli (XDG default)
    #     ...


## Progress

- [x] Add `dataDir :: !(Maybe Text)` to `WorkspaceConfig` in `src/NotionCli/Config/Types.hs`. (2026-03-29)
- [x] Add `dataDir :: !(Maybe Text)` to `ProjectConfig` in `src/NotionCli/Config/Types.hs`. (2026-03-29)
- [x] Add `DataDirSource` enum to `src/NotionCli/Config/Types.hs`. (2026-03-29)
- [x] Add `dataDir :: !FilePath` and `dataDirSource :: !DataDirSource` to `ResolvedConfig`. (2026-03-29)
- [x] Update `userConfigDecoder` to parse optional `data-dir` in workspace blocks. (2026-03-29)
- [x] Update `projectConfigDecoder` to parse optional `data-dir`. (2026-03-29)
- [x] Change `loadProjectConfig` to return the project config file path alongside the parsed config. (2026-03-29)
- [x] Update `resolveConfig` to resolve `dataDir` with layered priority. (2026-03-29)
- [x] Add data directory line to `config show` output. (2026-03-29)
- [x] Verify build compiles cleanly after config changes. (2026-03-29)
- [x] Change `withAliasDb` to accept a `FilePath` parameter for the data directory. (2026-03-29)
- [x] Export `dbFilePath` utility from `NotionCli.Alias.Db`. (2026-03-29)
- [x] Export `countAliases` from `NotionCli.Alias.Db`. (2026-03-29)
- [x] Update `resolveIdOrAlias` signature to accept `FilePath`. (2026-03-29)
- [x] Update alias command handlers to pass `dataDir` from `ResolvedConfig`. (2026-03-29)
- [x] Update page and comment handlers to pass `dataDir` through to `resolveIdOrAlias`. (2026-03-29)
- [x] Verify build and existing alias CRUD still works. (2026-03-29)
- [x] Add `AliasStatus` constructor to `AliasCommand` in `src/NotionCli/Commands/Alias/Types.hs`. (2026-03-29)
- [x] Add `alias status` subcommand parser in `src/NotionCli/Commands/Alias/Parser.hs`. (2026-03-29)
- [x] Implement `handleStatus` in `src/NotionCli/Commands/Alias/Handler.hs`. (2026-03-29)
- [x] Update `help/aliases.md` to document data directory configuration. (2026-03-29)
- [x] Verify full round-trip with local and global data directories. (2026-03-29)


## Surprises & Discoveries

- `DuplicateRecordFields` causes ambiguous `dataDir` field access in `Resolve.hs` and `Config/Handler.hs` because `dataDir` is now a field on `WorkspaceConfig`, `ProjectConfig`, and `ResolvedConfig`. Resolved by using record pattern matching (e.g., `ProjectConfig{dataDir = dd}`) instead of field accessor functions, consistent with the approach used in the alias system (noted in `docs/plans/add-alias-system.md` Surprises).


## Decision Log

- Decision: Add `data-dir` as an optional field to both workspace config and project config, with a layered resolution order.
  Rationale: The user needs two distinct use cases: a project-local database for testing and a global database for regular use. Putting `data-dir` in workspace config allows per-workspace customization, while putting it in project config allows per-project overrides. The layered resolution (project config > workspace config > env var > XDG default) mirrors the existing workspace name resolution pattern and keeps the override semantics consistent across the config system.
  Date: 2026-03-29

- Decision: Relative paths in project config are resolved relative to the project config file's parent directory. Relative paths in workspace config are resolved relative to the user config file's parent directory.
  Rationale: A project config at `/home/user/project/.notion-cli.kdl` with `data-dir ".notion-cli"` should produce `/home/user/project/.notion-cli/aliases.db`, not a path relative to the user's current working directory. Resolving relative to the config file makes paths deterministic regardless of where the CLI is invoked. The same principle applies to workspace config paths. Absolute paths are used as-is in both cases.
  Date: 2026-03-29

- Decision: Add a `DataDirSource` enum to track where the resolved data directory came from.
  Rationale: The config system already tracks `TokenSource` and `WorkspaceSource` to show provenance in `config show`. Adding `DataDirSource` follows this pattern and allows the `alias status` and `config show` commands to display where the database path originated (project config, workspace config, env var, or XDG default).
  Date: 2026-03-29

- Decision: The `alias status` command is a new subcommand of `alias`, not an extension to `config show`.
  Rationale: The status command shows database-specific information (file size, alias count, DB path) that belongs in the alias command group. The `config show` command is extended with one additional line showing the data directory, but the detailed database inspection lives under `alias status`. This keeps the separation of concerns between config display and alias-specific state.
  Date: 2026-03-29

- Decision: The `alias status` command displays both the full resolved config and the database state.
  Rationale: The user needs a single command to understand the complete picture: which config files are active, which workspace is selected, where the token comes from, and where the alias database lives. Splitting this across `config show` and `alias status` would require running two commands. By including config info in `alias status`, users can diagnose issues (wrong workspace, wrong DB, wrong token) from one place. The formatting helpers (`showWsSource`, `maskToken`, etc.) are duplicated from `Config/Handler.hs` as local functions rather than extracting a shared module, keeping the change minimal.
  Date: 2026-03-29

- Decision: Keep the `workspace` column in the aliases SQLite table unchanged.
  Rationale: Even though workspace-scoped data directories mean a workspace could have its own dedicated DB file, the workspace column provides defense in depth. The same DB file could be shared by multiple workspaces (e.g., the global default), and the column ensures aliases remain correctly partitioned. Removing it would break the existing schema for no gain.
  Date: 2026-03-29


## Outcomes & Retrospective

All three milestones completed in a single pass. The workspace-scoped data directory system is fully operational:

- `data-dir` optional field added to both workspace config and project config KDL formats
- Layered resolution: project config > workspace config > `NOTION_CLI_DATA` env > XDG default
- Relative paths resolve against the parent directory of the config file that specifies them
- `DataDirSource` enum tracks provenance, displayed in both `config show` and `alias status`
- `withAliasDb` and `resolveIdOrAlias` accept an explicit data directory parameter
- All alias CRUD, page, and comment handlers thread the resolved data directory
- `alias status` command shows full config state (config files, workspace, token) and DB state (path, size, alias count)
- `config show` extended with a "Data directory" section
- `help aliases` updated with DATA DIRECTORY and STATUS sections
- Clean build on GHC 9.12 with no warnings

The `config show` data directory line was moved from Milestone 3 to Milestone 1 since it naturally belonged with the config type changes.


## Context and Orientation

The notion-cli project is a Haskell CLI application (GHC 9.12, GHC2024 language edition, cabal build system, nix flake for dev environment) that interacts with the Notion API. It was recently extended with an alias system (see `docs/plans/add-alias-system.md`) that lets users create short names for Notion resource IDs.

The configuration system lives under `src/NotionCli/Config/` and resolves a `ResolvedConfig` record from multiple sources. Configuration files use the KDL format, parsed via the `kdl-hs` library. There are two config files:

The user config file at `~/.config/notion-cli/config.kdl` (or `$NOTION_CLI_CONFIG`) defines workspaces with their API tokens. Its structure is parsed by `userConfigDecoder` in `src/NotionCli/Config/Types.hs`. Each workspace block currently has two fields: `token` (required) and `base-url` (optional, defaults to `https://api.notion.com/v1`).

The project config file at `.notion-cli.kdl` (found by walking up the directory tree from the current working directory) currently has a single field: `workspace`, which overrides the default workspace for that project. It is parsed by `projectConfigDecoder` in `src/NotionCli/Config/Types.hs` and loaded by `findProjectConfig` / `loadProjectConfig` in `src/NotionCli/Config/ProjectConfig.hs`.

Config resolution happens in `src/NotionCli/Config/Resolve.hs`. The `resolveConfig` function produces a `ResolvedConfig` by layering sources: CLI flag > project config > user default > fallback. The `ResolvedConfig` record has five fields: `workspaceName`, `token`, `baseUrl`, `tokenSource`, and `workspaceSource`. The source fields track provenance so `config show` can display where each value originated.

The alias storage layer lives under `src/NotionCli/Alias/`. The database module (`src/NotionCli/Alias/Db.hs`) has a `getDbPath` function that checks the `NOTION_CLI_DATA` environment variable, falls back to `getXdgDirectory XdgData "notion-cli"`, creates the directory if needed, and returns the path with `aliases.db` appended. The `withAliasDb` function opens the connection at that path, enables WAL mode, creates the table if needed, and runs a callback.

The alias resolution module (`src/NotionCli/Alias/Resolve.hs`) provides `resolveIdOrAlias`, which takes a workspace name, optional expected resource type, and a string that might be a UUID or alias key. It calls `withAliasDb` internally, which in turn calls `getDbPath`. This means the DB path is currently hardcoded in the call chain with no way to override it per-workspace.

The alias command handlers (`src/NotionCli/Commands/Alias/Handler.hs`) all call `withAliasDb` directly, using the workspace name from `ResolvedConfig`. The page and comment handlers call `resolveIdOrAlias` for transparent alias resolution.

The CLI entry point (`src/NotionCli/Cli.hs`) dispatches commands. `Config` and `Help` commands are handled without config resolution. `Alias` commands resolve config first. `Page` and `Comment` commands resolve config and create a Notion API client.

The `config show` command (`src/NotionCli/Commands/Config/Handler.hs`) displays config file locations, workspaces, the active workspace with its source, and the masked token with its source. It does not currently display the data directory.

Output formatting uses the `NotionCli.Pretty` module, which provides `bold`, `dim`, `sectionHeader`, and `putDim` functions for ANSI-styled terminal output.


## Plan of Work

The work is organized into three milestones. Each milestone is independently verifiable and leaves the codebase building and working.


### Milestone 1: Config Types, Decoders, and Resolution

This milestone adds the `data-dir` field to the config types, updates the KDL decoders to parse it, and updates `resolveConfig` to resolve the data directory from layered sources. At the end, the config system is aware of data directories, `config show` displays the resolved data directory, and the project compiles cleanly. No alias behavior changes yet.

In `src/NotionCli/Config/Types.hs`, add a `DataDirSource` enum:

    data DataDirSource
        = DataDirFromProject
        | DataDirFromWorkspace
        | DataDirFromEnv
        | DataDirFromXDG
        deriving stock (Eq, Show)

The four constructors correspond to the four resolution layers: project config `data-dir`, workspace config `data-dir`, `NOTION_CLI_DATA` environment variable, and XDG data directory default.

Add `DataDirSource` to the module's export list.

Add an optional `dataDir` field to `WorkspaceConfig`:

    data WorkspaceConfig = WorkspaceConfig
        { token :: !Text
        , baseUrl :: !Text
        , dataDir :: !(Maybe Text)
        }
        deriving stock (Show, Eq)

Add an optional `dataDir` field to `ProjectConfig`:

    data ProjectConfig = ProjectConfig
        { workspace :: !Text
        , dataDir :: !(Maybe Text)
        }
        deriving stock (Show, Eq)

Add `dataDir` and `dataDirSource` fields to `ResolvedConfig`:

    data ResolvedConfig = ResolvedConfig
        { workspaceName :: !Text
        , token :: !Text
        , baseUrl :: !Text
        , tokenSource :: !TokenSource
        , workspaceSource :: !WorkspaceSource
        , dataDir :: !FilePath
        , dataDirSource :: !DataDirSource
        }
        deriving stock (Show, Eq)

This requires adding `import System.FilePath ()` or using `FilePath` which is just `String` from `Prelude`, so no new import is needed.

Update `userConfigDecoder` to parse the optional `data-dir` field in workspace blocks. In the `workspaceEntryDecoder` function, add parsing for `data-dir` alongside `base-url`:

    workspaceEntryDecoder :: KDL.NodeDecoder (Text, WorkspaceConfig)
    workspaceEntryDecoder = do
        name <- KDL.arg @Text
        config <- KDL.children $ do
            tok <- KDL.argAt @Text "token"
            url <- KDL.option defaultBaseUrl $ KDL.argAt @Text "base-url"
            ddir <- KDL.optional $ KDL.argAt @Text "data-dir"
            pure
                WorkspaceConfig
                    { token = tok
                    , baseUrl = url
                    , dataDir = ddir
                    }
        pure (name, config)

Update `projectConfigDecoder` to parse the optional `data-dir` field:

    projectConfigDecoder :: KDL.DocumentDecoder ProjectConfig
    projectConfigDecoder = KDL.document $ do
        ws <- KDL.argAt @Text "workspace"
        ddir <- KDL.optional $ KDL.argAt @Text "data-dir"
        pure ProjectConfig{workspace = ws, dataDir = ddir}

In `src/NotionCli/Config/ProjectConfig.hs`, change `loadProjectConfig` to return the file path alongside the parsed config so that callers can resolve relative paths. The current signature is:

    loadProjectConfig :: IO (Maybe (Either Text ProjectConfig))

Change it to:

    loadProjectConfig :: IO (Maybe (FilePath, Either Text ProjectConfig))

In the implementation, thread the `path` from `findProjectConfig` through to the return value:

    loadProjectConfig = do
        mPath <- findProjectConfig
        case mPath of
            Nothing -> pure Nothing
            Just path -> do
                result <- KDL.decodeFileWith projectConfigDecoder path
                case result of
                    Left err -> pure $ Just (path, Left $ KDL.renderDecodeError err)
                    Right config -> pure $ Just (path, Right config)

This change requires updating `src/NotionCli/Config/Resolve.hs` and `src/NotionCli/Commands/Config/Handler.hs`, which are the two callers of `loadProjectConfig`.

In `src/NotionCli/Config/Resolve.hs`, update `resolveConfig` to handle the new return type from `loadProjectConfig` and to resolve the data directory. The function currently extracts only the workspace name from the project config. After the change, it also extracts `dataDir` and the project config file's directory path.

Add these imports to `Resolve.hs`:

    import System.Directory (XdgDirectory (..), getXdgDirectory)
    import System.FilePath (takeDirectory, (</>), isRelative)

The data directory resolution logic within `resolveConfig` follows this priority:

1. Project config `data-dir` (if set). Relative paths are resolved relative to the project config file's parent directory.
2. Workspace config `data-dir` for the active workspace (if set). Relative paths are resolved relative to the user config file's parent directory.
3. `NOTION_CLI_DATA` environment variable (if set).
4. XDG data directory (`~/.local/share/notion-cli/`).

The implementation in `resolveConfig`, after the existing workspace and token resolution:

    -- Resolve data directory
    (resolvedDataDir, ddSource) <- resolveDataDir mProjectPath mProjectDataDir mWorkspaceDataDir

where `mProjectPath` is the project config file path (from `loadProjectConfig`), `mProjectDataDir` is the `dataDir` from `ProjectConfig`, and `mWorkspaceDataDir` is the `dataDir` from the matched `WorkspaceConfig`.

The `resolveDataDir` helper:

    resolveDataDir :: Maybe FilePath -> Maybe Text -> Maybe Text -> IO (FilePath, DataDirSource)
    resolveDataDir mProjectPath mProjectDataDir mWsDataDir =
        case mProjectDataDir of
            Just dd -> do
                let dir = resolveRelative mProjectPath (Text.unpack dd)
                pure (dir, DataDirFromProject)
            Nothing -> case mWsDataDir of
                Just dd -> do
                    mUserPath <- findConfigFile
                    let configDir = case mUserPath of
                            Just (p, _) -> takeDirectory p
                            Nothing -> "."
                    let dir = if isRelative (Text.unpack dd)
                                then configDir </> Text.unpack dd
                                else Text.unpack dd
                    pure (dir, DataDirFromWorkspace)
                Nothing -> do
                    mEnvPath <- lookupEnv "NOTION_CLI_DATA"
                    case mEnvPath of
                        Just envPath -> pure (envPath, DataDirFromEnv)
                        Nothing -> do
                            xdgDir <- getXdgDirectory XdgData "notion-cli"
                            pure (xdgDir, DataDirFromXDG)

    resolveRelative :: Maybe FilePath -> FilePath -> FilePath
    resolveRelative mBasePath relPath
        | isRelative relPath = case mBasePath of
            Just basePath -> takeDirectory basePath </> relPath
            Nothing -> relPath
        | otherwise = relPath

This requires adding `import NotionCli.Config.UserConfig (findConfigFile)` to `Resolve.hs` (it is already imported via `loadUserConfig`, but `findConfigFile` specifically is needed). Also add `import Data.Text qualified as Text` if not already present (it is).

The resolved `ResolvedConfig` construction gains the two new fields:

    pure ResolvedConfig
        { workspaceName = activeWorkspace
        , token = ...
        , baseUrl = ...
        , tokenSource = ...
        , workspaceSource = wsSource
        , dataDir = resolvedDataDir
        , dataDirSource = ddSource
        }

Both branches of the token resolution (from config and from env) must include these fields.

Update `src/NotionCli/Commands/Config/Handler.hs` to handle the new `loadProjectConfig` return type. The current code:

    mProjectFile <- findProjectConfig

This line uses `findProjectConfig` directly, not `loadProjectConfig`, so it is unaffected. However, the `loadUserConfigSafe` call further down also needs no change. Add a new section after the token display to show the data directory:

    TIO.putStrLn ""
    TIO.putStrLn $ bold "Data directory:"
    TIO.putStrLn $
        "  "
            <> Text.pack (dataDir resolved)
            <> " "
            <> dim ("(" <> showDdSource (dataDirSource resolved) <> ")")

With the helper:

    showDdSource :: DataDirSource -> Text
    showDdSource DataDirFromProject = "from project config"
    showDdSource DataDirFromWorkspace = "from workspace config"
    showDdSource DataDirFromEnv = "from NOTION_CLI_DATA env var"
    showDdSource DataDirFromXDG = "XDG default"

This requires importing `DataDirSource(..)` from `NotionCli.Config.Types`.

Acceptance for Milestone 1: `cabal build` succeeds with no errors or warnings. Running `notion-cli config show` displays the data directory line. A project config with `data-dir ".notion-cli"` resolves to the project directory. A workspace config with `data-dir "/tmp/notion-test"` resolves to that absolute path. Without any `data-dir` configured, the default XDG path is displayed.

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

Expected: clean build, no errors.

    cabal run notion-cli -- config show

Expected: output includes a "Data directory:" section showing the resolved path and source.


### Milestone 2: Thread Data Directory Through Alias System

This milestone changes the alias storage layer to accept a data directory parameter instead of computing it internally, and threads that parameter from `ResolvedConfig` through all callers. At the end, aliases are stored in the workspace-scoped data directory, and all existing alias CRUD and resolution still works.

In `src/NotionCli/Alias/Db.hs`, change `withAliasDb` to accept a `FilePath` parameter for the data directory instead of computing it internally. The current signature is:

    withAliasDb :: (Connection -> IO a) -> IO a

Change it to:

    withAliasDb :: FilePath -> (Connection -> IO a) -> IO a

The implementation becomes:

    withAliasDb dir action = do
        let dbPath = dbFilePath dir
        createDirectoryIfMissing True dir
        withConnection dbPath $ \conn -> do
            execute_ conn "PRAGMA journal_mode=WAL"
            execute_ conn "CREATE TABLE IF NOT EXISTS aliases (...)"
            action conn

Add a public utility function to compute the DB file path from a directory:

    dbFilePath :: FilePath -> FilePath
    dbFilePath dir = dir </> "aliases.db"

Export `dbFilePath` from the module (it will be used by the status command to check file existence and size).

Remove the `getDbPath` function entirely, along with its imports of `lookupEnv` and `getXdgDirectory`. The `System.Directory` import changes to only need `createDirectoryIfMissing`. The `System.Environment` import is removed.

Update the module export list:

    module NotionCli.Alias.Db (
        withAliasDb,
        dbFilePath,
        setAlias,
        getAlias,
        listAliases,
        removeAlias,
    ) where

In `src/NotionCli/Alias/Resolve.hs`, add a `FilePath` parameter to `resolveIdOrAlias`. The current signature is:

    resolveIdOrAlias :: Text -> Maybe ResourceType -> Text -> IO Text

Change it to:

    resolveIdOrAlias :: FilePath -> Text -> Maybe ResourceType -> Text -> IO Text

The `FilePath` is the data directory. The implementation changes the `withAliasDb` call to pass the directory:

    mAlias <- withAliasDb dir $ \conn -> getAlias conn workspace keyOrId

In `src/NotionCli/Commands/Alias/Handler.hs`, update all handler functions to pass `dataDir config` to `withAliasDb`. For example, `handleSet` currently calls:

    withAliasDb $ \conn -> setAlias conn ws key resType resId description

Change to:

    withAliasDb (dataDir config) $ \conn -> setAlias conn ws key resType resId description

Apply the same change to `handleGet`, `handleList`, and `handleRemove`.

In `src/NotionCli/Commands/Page/Handler.hs`, update calls to `resolveIdOrAlias` to pass the data directory. The current call:

    resolvedId <- resolveIdOrAlias (workspaceName config) (Just PageResource) pageId

Change to:

    resolvedId <- resolveIdOrAlias (dataDir config) (workspaceName config) (Just PageResource) pageId

Apply the same pattern to the `PageCreate` branch where `resolveIdOrAlias` is called for `DatabaseRef` and `DataSourceRef`.

In `src/NotionCli/Commands/Comment/Handler.hs`, apply the same change: pass `dataDir config` as the first argument to `resolveIdOrAlias`.

Acceptance for Milestone 2: `cabal build` succeeds. Existing alias CRUD works as before when no `data-dir` is configured (falls back to XDG default). Setting a `data-dir` in the config causes the alias database to be created at the specified location.

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

Expected: clean build, no errors.

    cabal run notion-cli -- alias set testkey --page abc123 --description "Test"
    cabal run notion-cli -- alias get testkey
    cabal run notion-cli -- alias list
    cabal run notion-cli -- alias remove testkey

Expected: all commands work as before, using the default XDG data directory.

To test with a project-local data directory, create a `.notion-cli.kdl` file in the project root (or a test directory) with `data-dir ".notion-cli"`, then run alias commands and verify the database appears at `.notion-cli/aliases.db`.


### Milestone 3: Alias Status Command and Help Updates

This milestone adds the `alias status` subcommand that displays the full resolved configuration and database state in a single view. The config section shows config file paths, active workspace with source, and masked token with source. The database section shows the data directory with source, database file path, file size, and alias count. It also updates the embedded help documentation. At the end, users can inspect both their configuration and database state with one command.

In `src/NotionCli/Commands/Alias/Types.hs`, add `AliasStatus` to the `AliasCommand` sum type:

    data AliasCommand
        = AliasSet !AliasSetOpts
        | AliasGet !AliasGetOpts
        | AliasList
        | AliasRemove !AliasRemoveOpts
        | AliasStatus
        deriving stock (Show)

In `src/NotionCli/Commands/Alias/Parser.hs`, add a `status` subcommand to `aliasCommandParser`. The status command takes no arguments:

    command "status" (info (pure AliasStatus <**> helper) (progDesc "Show alias database status and current configuration"))

In `src/NotionCli/Commands/Alias/Handler.hs`, add a case for `AliasStatus` in `handleAliasCommand`:

    AliasStatus -> handleStatus config

Implement `handleStatus`. The function displays two sections: a "Config" section showing the resolved configuration state (mirroring the information from `config show`), and an "Alias Database" section showing the database state. The handler calls `findConfigFile` and `findProjectConfig` directly to obtain config file paths, similar to how `config show` works.

    handleStatus :: ResolvedConfig -> IO ()
    handleStatus config = do
        let ws = workspaceName config
            dir = dataDir config
            path = dbFilePath dir

        -- Config section
        sectionHeader "Config"
        Text.putStrLn ""
        mUserFile <- findConfigFile
        case mUserFile of
            Nothing -> Text.putStrLn $ "  User config:     " <> dim "(none)"
            Just (p, source) ->
                Text.putStrLn $
                    "  User config:     " <> Text.pack p <> " " <> dim ("(" <> showConfigSource source <> ")")
        mProjectFile <- findProjectConfig
        case mProjectFile of
            Nothing -> Text.putStrLn $ "  Project config:  " <> dim "(none)"
            Just p -> Text.putStrLn $ "  Project config:  " <> Text.pack p
        Text.putStrLn $
            "  Workspace:       " <> bold ws <> " " <> dim ("(" <> showWsSource (workspaceSource config) <> ")")
        Text.putStrLn $
            "  Token:           " <> maskToken (token config) <> " " <> dim ("(" <> showTokenSource (tokenSource config) <> ")")
        Text.putStrLn ""

        -- Alias Database section
        sectionHeader "Alias Database"
        Text.putStrLn ""
        Text.putStrLn $
            "  Data directory:  " <> Text.pack dir <> " " <> dim ("(" <> showDdSource (dataDirSource config) <> ")")
        Text.putStrLn $ "  Database:        " <> Text.pack path
        exists <- doesFileExist path
        if exists
            then do
                size <- getFileSize path
                Text.putStrLn $ "  File size:       " <> formatBytes size
                count <- withAliasDb dir $ \conn -> countAliases conn ws
                Text.putStrLn $ "  Aliases:         " <> Text.pack (show count)
            else
                Text.putStrLn $ "  Status:          " <> dim "(database not yet created)"

The helper functions `showConfigSource`, `showWsSource`, `showTokenSource`, and `maskToken` replicate the formatting logic from `src/NotionCli/Commands/Config/Handler.hs`. Rather than importing them (they are not exported), define them locally in the alias handler:

    showConfigSource :: ConfigSource -> Text
    showConfigSource ConfigFromEnv = "NOTION_CLI_CONFIG"
    showConfigSource ConfigFromXDG = "XDG"

    showWsSource :: WorkspaceSource -> Text
    showWsSource WsFromFlag = "from --workspace flag"
    showWsSource WsFromProject = "from project config"
    showWsSource WsFromDefault = "from user config default"
    showWsSource WsFromFallback = "fallback"

    showTokenSource :: TokenSource -> Text
    showTokenSource TokenFromConfig = "from config file"
    showTokenSource TokenFromEnv = "from NOTION_TOKEN env var"

    maskToken :: Text -> Text
    maskToken t
        | Text.length t <= 8 = Text.replicate (Text.length t) "*"
        | otherwise = Text.take 8 t <> "..."

This requires adding imports:

    import System.Directory (doesFileExist, getFileSize)
    import NotionCli.Alias.Db (countAliases, dbFilePath, withAliasDb)
    import NotionCli.Config.Types (ResolvedConfig (..), DataDirSource (..), ConfigSource (..), TokenSource (..), WorkspaceSource (..))
    import NotionCli.Config.UserConfig (findConfigFile)
    import NotionCli.Config.ProjectConfig (findProjectConfig)

Add a `countAliases` function to `src/NotionCli/Alias/Db.hs`:

    countAliases :: Connection -> Text -> IO Int
    countAliases conn workspace = do
        [Only n] <- query conn "SELECT COUNT(*) FROM aliases WHERE workspace = ?" (Only workspace)
        pure n

Export `countAliases` from the module.

Add a `formatBytes` helper in the handler (local function, not a separate module):

    formatBytes :: Integer -> Text
    formatBytes n
        | n < 1024 = Text.pack (show n) <> " B"
        | n < 1024 * 1024 = Text.pack (show (n `div` 1024)) <> " KB"
        | otherwise = Text.pack (show (n `div` (1024 * 1024))) <> " MB"

Add a `showDdSource` helper in the handler:

    showDdSource :: DataDirSource -> Text
    showDdSource DataDirFromProject = "project config"
    showDdSource DataDirFromWorkspace = "workspace config"
    showDdSource DataDirFromEnv = "NOTION_CLI_DATA env var"
    showDdSource DataDirFromXDG = "XDG default"

Update `help/aliases.md` to document the data directory configuration. Add a section after the existing "Workspace Scoping" section:

    ## Data Directory

    By default, the alias database is stored at `~/.local/share/notion-cli/aliases.db`.
    You can override this per workspace or per project.

    In your user config (`~/.config/notion-cli/config.kdl`), add `data-dir` to a workspace:

        workspace "test" {
            token "ntn_xxx"
            data-dir "/tmp/notion-test"
        }

    In a project config (`.notion-cli.kdl`), add `data-dir` to use a project-local database:

        workspace "dev"
        data-dir ".notion-cli"

    Resolution priority: project config > workspace config > NOTION_CLI_DATA env > XDG default.

    Use `notion-cli alias status` to see which database is currently active.

Acceptance for Milestone 3: `cabal build` succeeds. `alias status` displays both config and database sections. `help aliases` includes the data directory documentation.

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    cabal build

Expected: clean build.

    cabal run notion-cli -- alias status

Expected output (approximately):

    Config

      User config:     /Users/shinzui/.config/notion-cli/config.kdl (XDG)
      Project config:  (none)
      Workspace:       default (fallback)
      Token:           ntn_xxxx... (from config file)

    Alias Database

      Data directory:  /Users/shinzui/.local/share/notion-cli (XDG default)
      Database:        /Users/shinzui/.local/share/notion-cli/aliases.db
      File size:       12 KB
      Aliases:         3

    cabal run notion-cli -- help aliases

Expected: help text includes the "Data Directory" section.


## Concrete Steps

All commands are run from the project root directory: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

After Milestone 1 (config type and resolution changes):

    cabal build

Expected: clean build with no errors or warnings.

    cabal run notion-cli -- config show

Expected output includes a new section:

    Data directory:
      /Users/shinzui/.local/share/notion-cli (XDG default)

To test with a workspace data-dir, add to `~/.config/notion-cli/config.kdl`:

    workspace "test" {
        token "ntn_xxx"
        data-dir "/tmp/notion-test"
    }

Then:

    cabal run notion-cli -- -w test config show

Expected: data directory shows `/tmp/notion-test (from workspace config)`.

After Milestone 2 (threading data dir through alias system):

    cabal build
    cabal run notion-cli -- alias set testkey --page abc123 --description "Milestone 2 test"
    cabal run notion-cli -- alias get testkey
    cabal run notion-cli -- alias list
    cabal run notion-cli -- alias remove testkey

Expected: all commands work as before. The database is at the default XDG location.

To verify project-local data dir, create a test `.notion-cli.kdl` with `data-dir ".notion-cli"` and run:

    cabal run notion-cli -- alias set localkey --page def456
    ls .notion-cli/aliases.db

Expected: the database file exists at `.notion-cli/aliases.db`.

After Milestone 3 (status command and help):

    cabal build
    cabal run notion-cli -- alias status

Expected output (approximately):

    Config

      User config:     /Users/shinzui/.config/notion-cli/config.kdl (XDG)
      Project config:  (none)
      Workspace:       default (fallback)
      Token:           ntn_xxxx... (from config file)

    Alias Database

      Data directory:  /Users/shinzui/.local/share/notion-cli (XDG default)
      Database:        /Users/shinzui/.local/share/notion-cli/aliases.db
      File size:       12 KB
      Aliases:         3

    cabal run notion-cli -- help aliases

Expected: help text includes the "Data Directory" section.


## Validation and Acceptance

The changes are accepted when all of the following behaviors are observed:

1. `notion-cli config show` displays the resolved data directory path and its source (project config, workspace config, env var, or XDG default).

2. A workspace with `data-dir "/tmp/notion-test"` in user config causes `notion-cli -w test alias set KEY --page ID` to create the database at `/tmp/notion-test/aliases.db`.

3. A project config with `data-dir ".notion-cli"` causes alias commands to use `.notion-cli/aliases.db` relative to the project config file's directory.

4. Without any `data-dir` configured, the existing behavior is preserved: the database lives at `~/.local/share/notion-cli/aliases.db` (or `$NOTION_CLI_DATA`).

5. `notion-cli alias status` shows two sections: a "Config" section with config file paths, active workspace (name and source), and masked token (with source); and an "Alias Database" section with data directory (path and source), database file path, file size (if the DB exists), and alias count.

6. `notion-cli alias status` for a workspace with no existing database shows "(database not yet created)" instead of an error.

7. Alias resolution in `page get`, `page create`, and `comment list` uses the correct workspace-scoped database.

8. `notion-cli help aliases` includes documentation about data directory configuration.

9. The `NOTION_CLI_DATA` environment variable still works as a fallback when no `data-dir` is configured in any config file.

10. Relative paths in project config are resolved relative to the project config file's directory, not the current working directory.


## Idempotence and Recovery

All config changes are additive. Existing config files without `data-dir` continue to work unchanged because the field is optional and defaults to the existing XDG behavior.

The `alias status` command is read-only. It does not modify any state.

If a `data-dir` path does not exist, the alias system creates it on first use (via `createDirectoryIfMissing True`). This is the existing behavior carried forward.

If a user changes `data-dir` for a workspace, existing aliases in the old database are not migrated. The user can set them up again or manually copy the database file. This is documented in the help text.

If the build fails after adding the new fields, check that the KDL decoder changes match the config file format and that all pattern matches on `ResolvedConfig` are updated to include the new fields.


## Interfaces and Dependencies

No new external dependencies. All changes use existing libraries (`sqlite-simple`, `optparse-applicative`, `directory`, `filepath`, `kdl-hs`).

**Modified types and their new shapes:**

In `src/NotionCli/Config/Types.hs`:

    data DataDirSource
        = DataDirFromProject
        | DataDirFromWorkspace
        | DataDirFromEnv
        | DataDirFromXDG
        deriving stock (Eq, Show)

    data WorkspaceConfig = WorkspaceConfig
        { token :: !Text
        , baseUrl :: !Text
        , dataDir :: !(Maybe Text)
        }

    data ProjectConfig = ProjectConfig
        { workspace :: !Text
        , dataDir :: !(Maybe Text)
        }

    data ResolvedConfig = ResolvedConfig
        { workspaceName :: !Text
        , token :: !Text
        , baseUrl :: !Text
        , tokenSource :: !TokenSource
        , workspaceSource :: !WorkspaceSource
        , dataDir :: !FilePath
        , dataDirSource :: !DataDirSource
        }

In `src/NotionCli/Config/ProjectConfig.hs`:

    loadProjectConfig :: IO (Maybe (FilePath, Either Text ProjectConfig))

In `src/NotionCli/Alias/Db.hs`:

    withAliasDb :: FilePath -> (Connection -> IO a) -> IO a
    dbFilePath :: FilePath -> FilePath
    countAliases :: Connection -> Text -> IO Int

In `src/NotionCli/Alias/Resolve.hs`:

    resolveIdOrAlias :: FilePath -> Text -> Maybe ResourceType -> Text -> IO Text

In `src/NotionCli/Commands/Alias/Types.hs`, `AliasCommand` gains `AliasStatus`.

In `src/NotionCli/Commands/Alias/Handler.hs`, `handleAliasCommand` gains the `AliasStatus` case.

In `src/NotionCli/Commands/Alias/Parser.hs`, `aliasCommandParser` gains the `status` subcommand.
