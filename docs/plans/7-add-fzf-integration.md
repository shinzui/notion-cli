---
id: 7
slug: add-fzf-integration
title: "Add FZF Integration for Interactive Resource Selection"
kind: exec-plan
created_at: 2026-03-30T15:40:17Z
intention: "intention_01kmzhnyhre04b79f6ma2903dq"
---


# Add FZF Integration for Interactive Resource Selection

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, every notion-cli command that operates on a Notion resource requires the user to type a UUID or alias key from memory. If the user forgets the alias name, they must first run `notion-cli alias list`, scan the output, copy a key, and then run the actual command. This is two commands where one should suffice.

After this plan is implemented, users can run any resource command without an argument — for example, just `notion-cli page get` — and an interactive fuzzy finder (fzf) appears showing all configured aliases of the relevant type. The user selects one, and the command proceeds as if they had typed that alias on the command line. If fzf is not installed or the terminal is not interactive, the CLI falls back to the current behavior of printing an error with usage instructions.

This is the foundation for broader FZF integration. Future plans can extend the picker to search the Notion API directly, toggle between alias and API views, support multi-select, and offer preview panes. This plan establishes the core infrastructure and the first concrete integration point: alias-based selection for all resource commands.


## Progress

- [x] Milestone 1: Core FZF module (types, config detection, process spawning) (2026-03-30)
- [x] Milestone 2: Alias selector and page get integration (proof of concept) (2026-03-30)
- [x] Milestone 3: Extend to all remaining resource and alias commands (2026-03-30)
- [x] Milestone 4: Documentation and help updates (2026-03-30)


## Surprises & Discoveries

- The `FzfOpts` Semigroup instance required a local `(<|>)` definition for `Maybe` (right-biased) rather than using `Alternative`'s `(<|>)` which is left-biased. Defined it inline to keep the semantics clear.
- The `key` field name is shared across `Alias`, `AliasGetOpts`, `AliasRemoveOpts`, and `AliasSetOpts` (due to `DuplicateRecordFields`). In `resolveAliasKey`, accessing `key alias` where `alias :: Alias` was ambiguous. Fixed by importing `NotionCli.Alias.Types qualified as Alias` and using `Alias.key`.
- An unused import of `Handle` from `System.IO` in `Fzf.hs` was caught by `-Wunused-imports`. Removed immediately.


## Decision Log

- Decision: Start FZF integration with resource aliases rather than Notion API search.
  Rationale: Aliases are local (SQLite), fast, and require no API token or network. This lets us validate the FZF infrastructure end-to-end without introducing network dependencies into the interactive selection flow. Aliases are also the data source the user explicitly curated, so showing them first in an interactive picker is the most natural UX. Future plans can add API-backed search as a toggle within the same picker.
  Date: 2026-03-30

- Decision: Put all core FZF types and the process spawner in a single module (`NotionCli.Fzf`) rather than splitting into `Fzf.Config`, `Fzf.Types`, `Fzf.Process`.
  Rationale: The core surface area is small (roughly 120 lines). Splitting it across three files would add import boilerplate without aiding comprehension. When the FZF subsystem grows (expect keys, multi-select, toggle loops), splitting can happen then. The alias selector lives in its own module (`NotionCli.Fzf.AliasSelector`) since it depends on domain types.
  Date: 2026-03-30

- Decision: Thread `FzfConfig` as an explicit parameter through `handleCommand` and all command handlers rather than bundling it into `ResolvedConfig` or using a Reader monad.
  Rationale: The codebase uses explicit parameter passing for `ResolvedConfig` and `Methods`. Adding `FzfConfig` as another parameter keeps the style consistent. `FzfConfig` is not configuration — it is runtime capability detection — so it does not belong in `ResolvedConfig`. A Reader monad or `Has` typeclass would be a significant architectural departure for this codebase.
  Date: 2026-03-30

- Decision: Scope the initial FZF integration to single-select only (no `--expect` keys, no multi-select, no toggle loop).
  Rationale: The initial use case — picking an alias from a list — is a single-select operation. Adding expect keys and toggle infrastructure now would be speculative. The core `FzfOpts` monoid is extensible, so adding `withExpect` and `withMulti` constructors later requires no breaking changes.
  Date: 2026-03-30

- Decision: Filter the alias picker by resource type when the command implies a specific type (e.g., `page get` shows only page aliases), but show all aliases when the command accepts any type (e.g., `alias get`).
  Rationale: Showing database aliases in a `page get` picker would let the user select something that immediately fails type checking in `resolveIdOrAlias`. Filtering up front prevents this confusing UX. For `alias get` and `alias remove`, which operate on any alias regardless of type, showing all aliases is correct.
  Date: 2026-03-30


## Outcomes & Retrospective

All four milestones completed in a single session. The implementation adds:

- `NotionCli.Fzf` — Core module with `FzfConfig` detection, `FzfOpts` monoid, `Candidate`/`FzfResult` types, and `runFzf` process spawning using index-based selection.
- `NotionCli.Fzf.AliasSelector` — Alias-specific FZF selector with `formatAliasCandidate`, `selectAlias`, and `resolveWithFzf` (the primary integration point for command handlers).
- `FzfConfig` threaded through `runCli`, `handleCommand`, and all command handlers (`handlePageCommand`, `handleDatabaseCommand`, `handleDataSourceCommand`, `handleCommentCommand`, `handleAliasCommand`).
- All resource commands (`page get`, `database get`, `database datasources`, `datasource get`, `datasource query`, `datasource views`, `comment list`) now accept optional positional ID arguments with FZF fallback.
- `alias get` and `alias remove` also support optional key arguments with FZF selection.
- New `help/fzf.md` help topic registered in the help system.
- Updated `help/aliases.md` with an "Interactive Selection with FZF" section.

Backward compatibility fully preserved — all commands continue to work with explicit ID/alias arguments. The FZF integration is a pure progressive enhancement that degrades gracefully when fzf is not installed.

New dependency: `process >=1.6 && <1.8` (GHC boot library, for `System.Process`).

The architecture cleanly separates concerns: core FZF infrastructure (`Fzf.hs`) knows nothing about aliases or the domain; the alias selector (`Fzf.AliasSelector`) bridges FZF and the alias system; command handlers just call `resolveWithFzf` instead of `resolveIdOrAlias`. Future FZF integrations (API search, multi-select, toggle views) can build on this foundation without changing existing code.


## Context and Orientation

The notion-cli project is a Haskell command-line tool for interacting with Notion workspaces. It is built with `optparse-applicative` for CLI argument parsing, `sqlite-simple` for local alias storage, and `notion-client` for Notion API calls. The build system is Cabal with a Nix flake. The project uses `GHC2024` language edition and explicit `IO` actions (no monad transformer stack or custom effect system).

The tool has two distinct alias systems. **Resource aliases** are short names that map to Notion resource UUIDs, stored in a SQLite database (`aliases.db`) scoped per workspace. **Command aliases** are CLI shortcuts defined in the KDL config file (e.g., `pl` expands to `page list`). This plan only touches resource aliases as the data source for FZF selection.

The key files and modules involved are:

`app/Main.hs` is the executable entry point. It calls `runCli` from `NotionCli.Cli`.

`src/NotionCli/Cli.hs` is the central dispatcher. It loads user config for command alias expansion, parses arguments via `optparse-applicative`, and routes commands. For commands that need the Notion API (`Page`, `Comment`, `Database`, `DataSource`), it resolves config and creates a client via `withNotionClient`, then calls `handleCommand`. For `Alias` commands, it resolves config and calls `handleAliasCommand` (no API client). For `Completions`, `Config`, and `Help`, it handles them directly without config resolution.

The `handleCommand` function dispatches to per-command handlers: `handlePageCommand`, `handleCommentCommand`, `handleDatabaseCommand`, `handleDataSourceCommand`. Each receives `ResolvedConfig` and `Methods`.

`src/NotionCli/Config/Types.hs` defines `ResolvedConfig`, the resolved configuration record passed through all handlers. It contains `workspaceName`, `token`, `baseUrl`, `dataDir`, and source-tracking fields. The `dataDir` field is the filesystem path where the alias database lives.

`src/NotionCli/Alias/Db.hs` provides SQLite operations: `withAliasDb` (opens DB, initializes schema), `setAlias`, `getAlias`, `listAliases`, `removeAlias`, `renameAlias`, `countAliases`. The `listAliases` function returns all aliases for a workspace as a list of `Alias` records.

`src/NotionCli/Alias/Types.hs` defines `ResourceType` (`PageResource | DatabaseResource | DataSourceResource`) and the `Alias` record with fields `key`, `workspace`, `resourceType`, `resourceId`, `description`, and `createdAt`.

`src/NotionCli/Alias/Resolve.hs` defines `resolveIdOrAlias :: FilePath -> Text -> Maybe ResourceType -> Text -> IO Text`. It takes a data directory, workspace name, optional expected resource type, and the user-provided text. If the text looks like a UUID (32 or 36 hex characters), it returns it unchanged. Otherwise, it looks up the alias in the database and validates the resource type if one was expected. This function is called by every command handler that accepts a resource ID or alias.

Every command that takes a resource ID uses a mandatory positional argument parser. For example, `pageGetParser` in `src/NotionCli/Commands/Page/Parser.hs` uses `strArgument (metavar "PAGE_ID_OR_ALIAS")` to require the argument. The corresponding types (e.g., `PageGetOpts` in `src/NotionCli/Commands/Page/Types.hs`) store this as `pageId :: !Text`. The handler then passes this text to `resolveIdOrAlias`.

`src/NotionCli/Pretty.hs` provides ANSI formatting helpers: `bold`, `dim`, `sectionHeader`, `putDim`. These are used throughout the CLI for formatted output.

The `src/NotionCli/Prelude.hs` module re-exports common imports: `Control.Monad` (forM_, unless, void, when), `Data.Maybe` (fromMaybe, isJust, isNothing), `Data.Text` (Text), `GHC.Generics` (Generic), `Data.Aeson` (FromJSON, ToJSON, Value), and `Control.Monad.IO.Class` (MonadIO, liftIO).

`notion-cli.cabal` lists all 51 exposed modules and build dependencies. The `process` package (which provides `System.Process` for spawning fzf) is not currently a dependency and must be added.

The reference document at `/Users/shinzui/Keikaku/bokuno/haskell-jitsurei/cli/fzf-integration.md` describes the proven FZF integration pattern used in other Haskell CLI projects. The core technique is index-based selection: candidates are numbered, the index column is hidden from the user via `--with-nth=2..`, and fzf's output is parsed by extracting the index and looking up the associated value in a `Map`. This avoids all issues with special characters in display text. The pattern uses a `Candidate a` type with `candidateDisplay :: Text` and `candidateValue :: a`, a `FzfOpts` monoid for composable option construction, and spawns fzf as a subprocess with `delegate_ctlc = True` so Ctrl-C goes to fzf instead of killing the parent process.


## Plan of Work

The work is divided into four milestones. Each milestone is independently verifiable and builds incrementally on the previous one.


### Milestone 1: Core FZF Module

This milestone creates the foundational `NotionCli.Fzf` module containing all types, config detection, option construction, and process spawning needed to run fzf as a subprocess and retrieve the user's selection. After this milestone, the project compiles with the new module and a simple `IO` action can invoke fzf programmatically, but no CLI command uses it yet.

Add `process` to the `build-depends` in `notion-cli.cabal`. The `process` package provides `System.Process` (specifically `createProcess`, `proc`, `CreatePipe`, `waitForProcess`, and related types). Use version bounds `>=1.6 && <1.8`.

Create `src/NotionCli/Fzf.hs`. This module exports everything the rest of the codebase needs to interact with fzf.

Define `FzfConfig` with five strict fields: `fzfBinary :: !FilePath` (the resolved path to the fzf executable, or the string "fzf" as a fallback), `fzfAvailable :: !Bool` (whether `findExecutable "fzf"` succeeded), `stdinIsTerminal :: !Bool` (the result of `hIsTerminalDevice stdin`), `stdoutIsTerminal :: !Bool` (the result of `hIsTerminalDevice stdout`), and `ttyAvailable :: !Bool` (whether `/dev/tty` can be opened for reading). Derive `Show` with `deriving stock`.

Define `detectFzfConfig :: IO FzfConfig`. This function calls `findExecutable "fzf"` (from `System.Directory`), checks `hIsTerminalDevice` on both `stdin` and `stdout`, and probes `/dev/tty` availability by attempting to open it for reading inside a `try @SomeException` block. If the open succeeds, close the handle immediately and record `True`; if it throws, record `False`. Assemble the `FzfConfig` record from these results.

Define `isFzfAvailable :: FzfConfig -> Bool`. Returns `True` when fzf is installed and either stdin is a terminal or `/dev/tty` is available. The `/dev/tty` check matters because fzf can read user input directly from the terminal device even when stdin is piped (e.g., inside shell pipelines). The condition is: `fzfAvailable cfg && (stdinIsTerminal cfg || ttyAvailable cfg)`.

Define `FzfOpts` as a record with strict optional fields: `fzfPrompt :: !(Maybe Text)`, `fzfHeader :: !(Maybe Text)`, `fzfPreview :: !(Maybe Text)`, `fzfHeight :: !(Maybe Text)`, `fzfAnsi :: !Bool`, `fzfNoSort :: !Bool`. Give it a `Semigroup` instance where `Maybe` fields are right-biased (the right value wins if it is `Just`) and `Bool` fields are sticky-true (once set, they stay set). Give it a `Monoid` instance where `mempty` has all `Maybe` fields as `Nothing` and all `Bool` fields as `False`. Derive `Show`.

Define smart constructors for each option: `withPrompt :: Text -> FzfOpts`, `withHeader :: Text -> FzfOpts`, `withPreview :: Text -> FzfOpts`, `withHeight :: Text -> FzfOpts`, `withAnsi :: FzfOpts`, `withNoSort :: FzfOpts`. Each sets one field on `mempty`. This gives call sites a readable combinator syntax: `withPrompt "alias> " <> withHeight "40%" <> withAnsi <> withNoSort`.

Define `optsToArgs :: FzfOpts -> [String]`. Converts `FzfOpts` to a list of command-line arguments for the fzf process. Each `Just` field produces its flag and value (e.g., `["--prompt", "alias> "]`), each `True` boolean produces its flag (e.g., `["--ansi"]`), and `Nothing`/`False` fields produce nothing.

Define `Candidate a` with two strict fields: `candidateDisplay :: !Text` (the text the user sees in the fzf list) and `candidateValue :: !a` (the value returned when selected). Derive `Show` and `Functor` with `deriving stock`.

Define `FzfResult a` with four constructors: `FzfSelected !a` (the user pressed Enter on an item), `FzfNoMatch` (fzf found no matches, exit code 1), `FzfCancelled` (the user pressed Escape or Ctrl-C, exit code 130), and `FzfError !Text` (any other failure). Derive `Show` and `Functor` with `deriving stock`.

Define `runFzf :: FzfConfig -> FzfOpts -> [Candidate a] -> IO (FzfResult a)`. This is the core function that spawns fzf as a subprocess and returns the user's selection. The implementation:

1. If the candidate list is empty, return `FzfNoMatch` immediately (short-circuit, do not spawn fzf).
2. If `isFzfAvailable cfg` is `False`, return `FzfError "fzf is not available"`.
3. Zip candidates with integer indices starting at 0: `[(0, c0), (1, c1), ...]`.
4. Build a `Map Int a` from index to `candidateValue`.
5. Format each line as `show i <> "\t" <> Text.unpack (candidateDisplay c)` for fzf's stdin.
6. Assemble the fzf argument list: `["-1", "--with-nth=2.."] ++ optsToArgs opts`. The `-1` flag tells fzf to auto-select when there is only one candidate. The `--with-nth=2..` flag hides the index column (field 1, tab-separated) from the user so they only see the display text.
7. Create the process spec using `proc (fzfBinary cfg) args` with `std_in = CreatePipe`, `std_out = CreatePipe`, `std_err = Inherit`, and `delegate_ctlc = True`. Setting `std_err = Inherit` is critical because fzf renders its interactive UI to stderr — it must reach the terminal. Setting `delegate_ctlc = True` forwards Ctrl-C to fzf instead of killing the parent process; fzf handles it by exiting with code 130.
8. Within a `try @SomeException` block: create the process, write all input lines to its stdin, close the stdin handle, lazily read stdout, wait for the process to complete, and collect the exit code and output.
9. Interpret the result: `ExitSuccess` means the user selected an item — parse the index from the output (it is the text before the first tab on the output line), look it up in the value map, and return `FzfSelected value`. `ExitFailure 1` means no match — return `FzfNoMatch`. `ExitFailure 130` means the user cancelled — return `FzfCancelled`. Any other exit code or exception — return `FzfError` with a descriptive message.

For parsing the index from fzf's output: the output line has the format `<index>\t<display>`. Split on the first tab character, parse the prefix as an `Int` with `readMaybe`, and look up the value in the `Map`. If parsing fails or the index is not in the map, return `FzfError "failed to parse fzf selection"`.

Register `NotionCli.Fzf` in the `exposed-modules` list in `notion-cli.cabal`.

Acceptance: `cabal build` succeeds with no errors. The new module is syntactically complete and type-checks. No CLI behavior changes yet.


### Milestone 2: Alias Selector and Page Get Integration

This milestone creates the alias-specific FZF selector module and integrates it with the `page get` command as a proof of concept. After this milestone, running `notion-cli page get` without an argument displays an interactive fzf picker showing all page aliases for the current workspace. The user selects one, and the page is retrieved. Running `notion-cli page get my-alias` continues to work as before.

Create `src/NotionCli/Fzf/AliasSelector.hs`. This module bridges the core FZF module and the alias system.

Define `formatAliasCandidate :: Alias -> Candidate Alias`. This converts an alias record into an FZF candidate. The display text should be formatted as: the alias key in bold, followed by two spaces, the resource type in dim, followed by two spaces, the resource ID truncated to 12 characters with "..." appended, and optionally two spaces and the description in dim if present. Use the ANSI formatting helpers from `NotionCli.Pretty` (`bold`, `dim`). The candidate value is the `Alias` record itself. Example display (with ANSI codes): `\ESC[1mmy-alias\ESC[0m  \ESC[2mpage\ESC[0m  \ESC[2mabc123def456...\ESC[0m  \ESC[2mMy weekly report\ESC[0m`.

Define `defaultAliasOpts :: Maybe ResourceType -> FzfOpts`. Returns the default FZF options for the alias picker. The prompt should reflect the resource type if known: `"page alias> "` for `Just PageResource`, `"database alias> "` for `Just DatabaseResource`, `"data-source alias> "` for `Just DataSourceResource`, and `"alias> "` for `Nothing`. Combine with `withHeight "40%"`, `withAnsi`, and `withNoSort`. The `withAnsi` flag enables ANSI color interpretation in fzf so the bold and dim formatting renders correctly. The `withNoSort` flag preserves the input order (alphabetical from `listAliases`, which orders by key).

Define `selectAlias :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> IO (FzfResult Alias)`. This function loads aliases from the database, optionally filters them by resource type, formats them as candidates, and invokes `runFzf`. Implementation: call `withAliasDb dir $ \conn -> listAliases conn workspace` to get all aliases. If `Maybe ResourceType` is `Just t`, filter the list to aliases where `resourceType == t`. Map the filtered list through `formatAliasCandidate` to produce `[Candidate Alias]`. Call `runFzf fzfConfig (defaultAliasOpts mResourceType) candidates` and return the result.

Define `resolveWithFzf :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> Maybe Text -> IO Text`. This is the primary integration point for command handlers. It replaces the direct call to `resolveIdOrAlias` when the ID argument is optional. Three-way dispatch:

1. `Just idText` — the user provided an ID or alias on the command line. Delegate to `resolveIdOrAlias dir workspace mResourceType idText` (existing behavior, unchanged).
2. `Nothing` and `isFzfAvailable fzfConfig` is `True` — the user did not provide an ID and fzf is available. Call `selectAlias` to show the picker. On `FzfSelected alias`, return `resourceId alias` (the UUID). On `FzfNoMatch`, print an error to stderr indicating no aliases of the expected type are configured, suggest creating one with `notion-cli alias set KEY --page UUID`, and call `exitFailure`. On `FzfCancelled`, print nothing and call `exitFailure` (the user intentionally cancelled). On `FzfError msg`, print the error to stderr and call `exitFailure`.
3. `Nothing` and `isFzfAvailable fzfConfig` is `False` — the user did not provide an ID and fzf is not available. Print an error to stderr indicating the ID argument is required, suggest installing fzf for interactive selection, and call `exitFailure`.

Register `NotionCli.Fzf.AliasSelector` in the `exposed-modules` list in `notion-cli.cabal`.

Now thread `FzfConfig` through the application. In `src/NotionCli/Cli.hs`, modify `runCli` to call `detectFzfConfig` near the top (after loading user config, before parsing arguments). The `FzfConfig` is a runtime capability check and should only be detected once per invocation.

Change the `handleCommand` function signature from `ResolvedConfig -> Methods -> Command -> IO ()` to `FzfConfig -> ResolvedConfig -> Methods -> Command -> IO ()`. Update all call sites within `handleCommand` to pass `fzfConfig` as the first argument to each command handler. Update the call to `handleCommand` in `runCli` to pass the detected `FzfConfig`.

Change `handleAliasCommand` (imported from `NotionCli.Commands.Alias.Handler`) to accept `FzfConfig` as a new first parameter. Update the call in `runCli`.

Update `handlePageCommand` in `src/NotionCli/Commands/Page/Handler.hs` to accept `FzfConfig` as the first parameter: `handlePageCommand :: FzfConfig -> ResolvedConfig -> Methods -> PageCommand -> IO ()`.

In `src/NotionCli/Commands/Page/Types.hs`, change `PageGetOpts` so that `pageId` becomes optional:

    data PageGetOpts = PageGetOpts
        { pageId :: !(Maybe Text)
        , outputFormat :: !OutputFormat
        }

In `src/NotionCli/Commands/Page/Parser.hs`, change `pageGetParser` to wrap the argument in `optional`:

    pageGetParser :: Parser PageGetOpts
    pageGetParser =
        PageGetOpts
            <$> optional (Text.pack <$> strArgument (metavar "PAGE_ID_OR_ALIAS" <> help "The Notion page ID or alias (uses FZF if not provided)"))
            <*> outputFormatParser

In the `PageGet` case of `handlePageCommand`, replace the call to `resolveIdOrAlias` with `resolveWithFzf`:

    PageGet PageGetOpts{pageId = mPageId, outputFormat} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
        let uuid = UUID resolvedId
        -- ... rest unchanged

For all other command handlers (`handleCommentCommand`, `handleDatabaseCommand`, `handleDataSourceCommand`), accept `FzfConfig` as the first parameter but do not change their internal logic yet. Just pass it through so the project compiles. These handlers will be updated in Milestone 3.

For `handleAliasCommand` in `src/NotionCli/Commands/Alias/Handler.hs`, accept `FzfConfig` as the first parameter and pass it through to all sub-handlers in the case expression. No logic changes to alias sub-handlers yet.

Acceptance: `cabal build` succeeds. Running `notion-cli page get` (without an argument) on a system with fzf installed shows an interactive alias picker filtered to page aliases. If a page alias exists, selecting it retrieves the page. Running `notion-cli page get my-alias` continues to work as before. Running `notion-cli page get abc123...` (a UUID) continues to work. On a system without fzf, running `notion-cli page get` without an argument prints an error suggesting the user install fzf or provide an ID.


### Milestone 3: Extend to All Remaining Resource and Alias Commands

This milestone applies the same pattern from Milestone 2 to every command that takes a resource ID as a positional argument. After this milestone, all resource commands support omitting the ID for FZF-based selection, and the alias `get` and `remove` commands also support interactive alias picking.

The changes follow the same three-step pattern for each command:

1. In the Types module, change the ID field from `!Text` to `!(Maybe Text)`.
2. In the Parser module, wrap the `strArgument` in `optional` and update the help text to mention FZF.
3. In the Handler module, replace `resolveIdOrAlias` with `resolveWithFzf`, passing the appropriate `Maybe ResourceType` filter.

**Database commands** (`src/NotionCli/Commands/Database/`):

In `Types.hs`, change `DatabaseGetOpts` so `databaseId :: !(Maybe Text)`, and `DatabaseListDSOpts` so `databaseId :: !(Maybe Text)`.

In `Parser.hs`, change `databaseGetParser` and `databaseListDSParser` to use `optional (Text.pack <$> strArgument ...)`.

In `Handler.hs`, in both the `DatabaseGet` and `DatabaseListDataSources` cases, replace `resolveIdOrAlias dir (workspaceName config) (Just DatabaseResource) databaseId` with `resolveWithFzf fzfConfig dir (workspaceName config) (Just DatabaseResource) mDatabaseId`.

**DataSource commands** (`src/NotionCli/Commands/DataSource/`):

In `Types.hs`, change `DSGetOpts`, `DSQueryOpts`, and `DSViewsOpts` so their `dataSourceId` field becomes `!(Maybe Text)`. Note: `DSSearchOpts` has `queryText :: !Text` which is a search query, not a resource ID — leave it unchanged.

In `Parser.hs`, change `dsGetParser`, `dsQueryParser`, and `dsViewsParser` to use `optional (Text.pack <$> strArgument ...)`. Leave `dsSearchParser` unchanged.

In `Handler.hs`, in the `DSGet`, `DSQuery`, and `DSViews` cases, replace `resolveIdOrAlias` with `resolveWithFzf fzfConfig dir (workspaceName config) (Just DataSourceResource) mDataSourceId`. Leave `DSSearch` unchanged.

**Comment commands** (`src/NotionCli/Commands/Comment/`):

In `Types.hs` (`src/NotionCli/Commands/Comment/Types.hs`), change `CommentListOpts` so `pageId :: !(Maybe Text)`.

In `Parser.hs` (`src/NotionCli/Commands/Comment/Parser.hs`), change the parser to use `optional (Text.pack <$> strArgument ...)`.

In `Handler.hs`, replace `resolveIdOrAlias` with `resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId`.

**Alias get and remove commands** (`src/NotionCli/Commands/Alias/`):

In `Types.hs`, change `AliasGetOpts` so `key :: !(Maybe Text)`, and `AliasRemoveOpts` so `key :: !(Maybe Text)`.

In `Parser.hs`, change the `alias get` and `alias remove` parsers to use `optional (Text.pack <$> strArgument ...)`. Update the help text to mention FZF.

In `Handler.hs`, the `handleGet` and `handleRemove` functions need a slightly different integration than the resource commands. These commands operate on aliases themselves, not on Notion resources. When the key is `Nothing` and fzf is available, call `selectAlias fzfConfig dir ws Nothing` (no resource type filter — show all aliases). On `FzfSelected alias`, use `key alias` as the alias key and proceed with the existing logic. When the key is `Nothing` and fzf is not available, print an error and exit. When the key is `Just k`, proceed with the existing logic unchanged.

Acceptance: `cabal build` succeeds. Every resource command (`page get`, `database get`, `database datasources`, `datasource get`, `datasource query`, `datasource views`, `comment list`) can be run without a positional argument and presents an FZF picker filtered to the relevant alias type. The alias `get` and `remove` commands can be run without a key argument and present an FZF picker showing all aliases. All commands continue to work with explicit ID/alias arguments. The `datasource search` and `page create` commands are unchanged (they use different argument patterns).


### Milestone 4: Documentation and Help Updates

This milestone adds a new help topic for FZF integration and updates existing help files to mention interactive selection.

Create a new file `help/fzf.md` describing the FZF integration: what it does, how to install fzf, how it works with aliases, which commands support it, and how the fallback behavior works when fzf is not available or the terminal is not interactive.

Update `help/aliases.md` to add a section about interactive alias selection via FZF, explaining that commands now accept optional resource ID arguments and will present a picker when fzf is available.

Register the new help topic in the help command system. In `src/NotionCli/Commands/Help/Types.hs`, add `"fzf"` as a valid help topic. In `src/NotionCli/Commands/Help/Handler.hs`, add the case for the `"fzf"` topic that reads and displays the embedded `help/fzf.md` content. In the corresponding embedded file definition, add a `file-embed` entry for `help/fzf.md`.

Acceptance: `cabal build` succeeds. Running `notion-cli help fzf` displays the new help topic. Running `notion-cli help aliases` shows the updated content including the FZF section.


## Concrete Steps

All commands are run from the repository root (`/Users/shinzui/Keikaku/bokuno/notion-cli`) unless stated otherwise.

**Building and testing throughout:** After each set of code changes, verify the project compiles:

    cabal build

If compilation fails, read the error, fix it, and re-run. The project does not currently have a test suite, so validation is via compilation and manual CLI invocation.

**Milestone 1 commands:**

    cabal build
    # Expected: compiles successfully with new NotionCli.Fzf module
    # No CLI behavior changes

**Milestone 2 commands:**

    cabal build

    # Test 1: page get with explicit alias (existing behavior preserved)
    cabal run notion-cli -- page get some-alias
    # Expected: resolves alias and retrieves page (if alias exists)

    # Test 2: page get without argument (new FZF behavior)
    cabal run notion-cli -- page get
    # Expected: FZF picker appears showing page aliases
    # Selecting one retrieves the page
    # Pressing Escape exits cleanly

    # Test 3: page get without argument, no fzf installed
    PATH="" cabal run notion-cli -- page get
    # Expected: error message about missing argument and suggestion to install fzf

**Milestone 3 commands:**

    cabal build

    # Verify each command works without argument:
    cabal run notion-cli -- database get
    cabal run notion-cli -- database datasources
    cabal run notion-cli -- datasource get
    cabal run notion-cli -- datasource query
    cabal run notion-cli -- datasource views
    cabal run notion-cli -- comment list
    cabal run notion-cli -- alias get
    cabal run notion-cli -- alias remove
    # Expected: each shows FZF picker with aliases of the relevant type

    # Verify datasource search is unchanged (requires argument):
    cabal run notion-cli -- datasource search
    # Expected: error about missing QUERY argument (not FZF picker)

**Milestone 4 commands:**

    cabal clean && cabal build
    # (cabal clean needed because help files are embedded at compile time via Template Haskell)

    cabal run notion-cli -- help fzf
    # Expected: displays FZF integration help content

    cabal run notion-cli -- help aliases
    # Expected: displays aliases help with new FZF section


## Validation and Acceptance

The implementation is complete when:

1. `cabal build` succeeds with no errors related to the new code.

2. Running any resource command (`page get`, `database get`, `database datasources`, `datasource get`, `datasource query`, `datasource views`, `comment list`) without a positional argument, on a system with fzf installed, presents an interactive fuzzy finder showing configured aliases of the relevant resource type.

3. Selecting an alias in the picker proceeds with the command as if the user had typed that alias key on the command line.

4. Pressing Escape or Ctrl-C in the picker exits cleanly without error output.

5. When no aliases of the relevant type exist, the picker exits immediately and the CLI prints a helpful error message suggesting how to create an alias.

6. Running any resource command with an explicit ID or alias argument continues to work exactly as before (backward compatibility).

7. Running `alias get` or `alias remove` without a key argument shows a picker with all aliases (not filtered by type).

8. On a system without fzf installed, running a resource command without a positional argument prints a clear error message explaining that the ID is required and suggesting fzf installation for interactive selection.

9. `notion-cli help fzf` displays the FZF integration help topic.


## Idempotence and Recovery

All changes are additive. No existing module interfaces change in incompatible ways — `resolveIdOrAlias` continues to exist and work as before; `resolveWithFzf` is a new function that wraps it.

Parser changes (making arguments optional) are backward-compatible: commands that previously required an argument still accept it in the same position. The parser simply no longer fails when the argument is absent.

If fzf is not installed, all commands continue to work with explicit arguments. The FZF integration is a pure enhancement that degrades gracefully.

The `FzfConfig` detection runs once per invocation and is read-only — no state is modified, no files are written.

If a milestone is partially completed, the project may not compile (due to type mismatches from partially updated signatures). In that case, complete the remaining signature updates within the milestone or revert the in-progress changes with `git checkout -- src/`.


## Interfaces and Dependencies

One new external dependency is needed: `process >=1.6 && <1.8`. This package provides `System.Process` for spawning fzf as a subprocess. It is a GHC boot library (always bundled with GHC) but must be declared in `notion-cli.cabal`.

All other dependencies are already present: `containers` (for `Map`), `text`, `directory` (for `findExecutable`), and the existing alias/config modules.

New modules to create:

`src/NotionCli/Fzf.hs` — exports:

    data FzfConfig
    detectFzfConfig :: IO FzfConfig
    isFzfAvailable :: FzfConfig -> Bool

    data FzfOpts
    instance Semigroup FzfOpts
    instance Monoid FzfOpts
    withPrompt :: Text -> FzfOpts
    withHeader :: Text -> FzfOpts
    withPreview :: Text -> FzfOpts
    withHeight :: Text -> FzfOpts
    withAnsi :: FzfOpts
    withNoSort :: FzfOpts

    data Candidate a
    data FzfResult a

    runFzf :: FzfConfig -> FzfOpts -> [Candidate a] -> IO (FzfResult a)

`src/NotionCli/Fzf/AliasSelector.hs` — exports:

    formatAliasCandidate :: Alias -> Candidate Alias
    selectAlias :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> IO (FzfResult Alias)
    resolveWithFzf :: FzfConfig -> FilePath -> Text -> Maybe ResourceType -> Maybe Text -> IO Text

Modified module signatures:

In `src/NotionCli/Cli.hs`:

    handleCommand :: FzfConfig -> ResolvedConfig -> Methods -> Command -> IO ()

In `src/NotionCli/Commands/Page/Handler.hs`:

    handlePageCommand :: FzfConfig -> ResolvedConfig -> Methods -> PageCommand -> IO ()

In `src/NotionCli/Commands/Database/Handler.hs`:

    handleDatabaseCommand :: FzfConfig -> ResolvedConfig -> Methods -> DatabaseCommand -> IO ()

In `src/NotionCli/Commands/DataSource/Handler.hs`:

    handleDataSourceCommand :: FzfConfig -> ResolvedConfig -> Methods -> DataSourceCommand -> IO ()

In `src/NotionCli/Commands/Comment/Handler.hs`:

    handleCommentCommand :: FzfConfig -> ResolvedConfig -> Methods -> CommentCommand -> IO ()

In `src/NotionCli/Commands/Alias/Handler.hs`:

    handleAliasCommand :: FzfConfig -> ResolvedConfig -> AliasCommand -> IO ()
