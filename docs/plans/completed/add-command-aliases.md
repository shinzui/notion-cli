# Add Command Aliases via Config File

Intention: intention_01kmx48kx3ez8atcn6p0h0yypx

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can define short command aliases in their KDL config file that expand before optparse-applicative parsing. For example, a user who frequently runs `notion-cli page list --database-id abc123` can define a command alias `pl` that expands to `page list --database-id abc123`, then simply type `notion-cli pl`. Extra arguments appended after the alias are preserved. Users can inspect their configured command aliases via `notion-cli config aliases`. Built-in commands are protected from being shadowed by command aliases.

This feature is distinct from the resource alias system (`docs/plans/add-alias-system.md`), which maps human-readable names to Notion resource UUIDs stored in a SQLite database. Command aliases are config-file-defined shortcuts that expand CLI invocations before parsing. The two systems coexist without conflict: command aliases use the KDL config node `command-alias` and the module namespace `NotionCli.CommandAlias`, while resource aliases use `NotionCli.Alias` and the `alias` CLI command.


## Progress

- [x] Add `commandAliases` field to `UserConfig` in `NotionCli.Config.Types` and update `userConfigDecoder` (2026-03-29)
- [x] Update `defaultUserConfig` to set `commandAliases = Map.empty` (2026-03-29)
- [x] Create `NotionCli.CommandAlias` module with `expandAlias` and `builtinCommands` (2026-03-29)
- [x] Add `ConfigAliases` constructor to `ConfigCommand` and update `configCommandParser` (2026-03-29)
- [x] Add handler logic for `ConfigAliases` in `NotionCli.Commands.Config.Handler` (2026-03-29)
- [x] Integrate alias expansion into `NotionCli.Cli.runCli` (switch from `execParser` to `getArgs` + `execParserPure`) (2026-03-29)
- [x] Update `notion-cli.cabal` with the new module (2026-03-29)
- [x] Validate: build succeeds, `config aliases` prints "No command aliases configured." (2026-03-29)
- [x] Validate: build succeeds, `--help` shows all commands, `config --help` shows `aliases` subcommand (2026-03-29)


## Surprises & Discoveries

- The resource alias system (`NotionCli.Alias`, `NotionCli.Commands.Alias`) was already fully implemented in the codebase, including the `Alias !AliasCommand` constructor in `Cli.hs` and `ResolvedConfig` threading. The plan's namespace conflict avoidance strategy (using `NotionCli.CommandAlias` and `config aliases` subcommand) proved correct.


## Decision Log

- Decision: Use KDL format for command alias config instead of YAML (as in the reference pattern).
  Rationale: The project already uses KDL for all configuration. Consistency with the existing config format is more important than matching the reference pattern verbatim.
  Date: 2026-03-29

- Decision: Store command aliases as a `Map Text Text` inside the existing `UserConfig`, not as a separate config file.
  Rationale: Command aliases are user-level settings that belong alongside workspace config. Keeping them in the same file reduces config file proliferation and leverages the existing config loading infrastructure.
  Date: 2026-03-29

- Decision: Use KDL node name `command-alias` with child nodes for each alias entry.
  Rationale: KDL's node-based structure maps naturally to key-value pairs. Each alias is a child node whose name is the alias key and whose argument is the expansion text. The `command-alias` name distinguishes this from the resource alias system which uses `alias` as its CLI command.
  Date: 2026-03-29

- Decision: List command aliases via `notion-cli config aliases` rather than a standalone top-level command.
  Rationale: Command aliases are purely a config-file feature — users edit their KDL config directly to add or remove them. A listing subcommand under `config` is sufficient for inspection and avoids adding a top-level command for what is essentially a config inspection feature. This also avoids any namespace conflict with the resource alias system's `alias` command.
  Date: 2026-03-29

- Decision: Use module name `NotionCli.CommandAlias` instead of `NotionCli.Alias`.
  Rationale: `NotionCli.Alias` is reserved for the resource alias system (`docs/plans/add-alias-system.md`). Using `NotionCli.CommandAlias` avoids module namespace conflicts between the two features.
  Date: 2026-03-29


## Outcomes & Retrospective

All progress items complete. The command alias feature is implemented:

- `UserConfig` extended with `commandAliases` field, decoded from a `command-alias` KDL node.
- `NotionCli.CommandAlias` module provides `expandAlias` with built-in command protection.
- `runCli` switches from `execParser` to `getArgs` + `expandAlias` + `execParserPure` + `handleParseResult`.
- `config aliases` subcommand lists configured command aliases.
- No conflicts with the resource alias system (`NotionCli.Alias`, `alias` CLI command).

To use: add a `command-alias { ... }` block to `~/.config/notion-cli/config.kdl` with child nodes mapping alias names to command expansions.


## Context and Orientation

This project is a Haskell CLI tool (`notion-cli`) for interacting with Notion workspaces. It uses `optparse-applicative` for argument parsing and `kdl-hs` for configuration.

The CLI entry point is `src/NotionCli/Cli.hs`. The `runCli` function currently calls `execParser opts`, which internally reads `getArgs` and parses. To support command alias expansion, we need to switch to `getArgs` followed by `execParserPure` so we can modify the argument list before parsing.

Configuration lives at `~/.config/notion-cli/config.kdl` and is decoded in `src/NotionCli/Config/Types.hs` using `userConfigDecoder`. The `UserConfig` type holds a default workspace name and a map of workspace configurations. The config is loaded by `src/NotionCli/Config/UserConfig.hs`.

Commands follow a consistent module structure. Each command has a directory under `src/NotionCli/Commands/` with `Types.hs` (data types), `Parser.hs` (optparse-applicative parser), and `Handler.hs` (execution logic). The `config` command currently has a single subcommand `show`, defined in `src/NotionCli/Commands/Config/Types.hs` as `data ConfigCommand = ConfigShow`.

The `builtinCommands` list will enumerate all registered subcommands to prevent command aliases from shadowing them. In this project, the built-in commands are `page`, `comment`, `config`, `help`, and `alias` (from the resource alias system).

The `kdl-hs` library provides `KDL.optional`, `KDL.nodeWith`, `KDL.remainingNodesWith`, `KDL.children`, and `KDL.arg` combinators for decoding KDL documents. To decode the `command-alias` node, we use `KDL.nodeWith "command-alias"` at the document level, then `KDL.children` to enter the children block, then `KDL.remainingNodesWith` with a decoder that reads a single `KDL.arg @Text` from each child node. This returns `Map Text [Text]`, which we flatten to `Map Text Text` by taking the first element of each list.

A separate plan exists for a resource alias system (`docs/plans/add-alias-system.md`) that maps human-readable names to Notion UUIDs. That system uses the `alias` CLI command, `NotionCli.Alias.*` modules, and a SQLite database. This plan is designed to coexist with it: different KDL node name (`command-alias` vs the resource alias system's CLI-managed data), different module namespace (`NotionCli.CommandAlias` vs `NotionCli.Alias`), and no competing CLI command (we add a subcommand under `config` instead).


## Plan of Work

The work is a single milestone with five discrete edits. All changes are additive and the codebase remains compilable after each logical group of edits.


### Milestone 1: Command Alias Expansion and Config Listing

This milestone delivers the complete command alias feature: config parsing, pre-parse expansion, built-in command protection, and the `config aliases` subcommand. At the end, users can add command alias entries to their KDL config and use them from the CLI.

The KDL config format for command aliases will look like this:

    command-alias {
        pl "page list"
        cs "comment show"
    }

Each child node under `command-alias` has a name (the alias) and a single string argument (the expansion). This is idiomatic KDL — each alias is its own node inside a children block.

**Step 1: Extend `UserConfig` with command aliases.**

In `src/NotionCli/Config/Types.hs`, add a field `commandAliases :: !(Map Text Text)` to `UserConfig`. Update `defaultUserConfig` to set `commandAliases = Map.empty`. Update `userConfigDecoder` to optionally decode a `command-alias` node. The decoder approach:

1. At the document level, use `KDL.option Map.empty` wrapping `KDL.nodeWith "command-alias"`.
2. Inside the node decoder, use `KDL.children` to enter the children block.
3. Inside the children, use `KDL.remainingNodesWith (KDL.arg @Text)` to get a `Map Text [Text]`.
4. Flatten with `Map.mapMaybe listToMaybe` to get `Map Text Text`.

The decoder fragment:

    cmdAliases <- KDL.option Map.empty $
        KDL.nodeWith "command-alias" $ KDL.children $ do
            rawMap <- KDL.remainingNodesWith (KDL.arg @Text)
            pure $ Map.mapMaybe listToMaybe rawMap

This requires adding an import of `Data.Maybe (listToMaybe)` — but `listToMaybe` is not in the project's `Prelude`. Import it directly in `Types.hs`, or use a manual pattern match: `Map.map head` (safe here because `remainingNodesWith` only produces non-empty lists for matched nodes). However, `Map.mapMaybe listToMaybe` is safer and clearer. Add the import.

**Step 2: Create `src/NotionCli/CommandAlias.hs`.**

This module exports `expandAlias` and `builtinCommands`. The `expandAlias` function takes a `Map Text Text` (the command alias map) and a `[String]` (raw CLI args). It checks if the first argument matches a built-in command (in which case, args pass through unchanged), then looks up the first argument in the alias map. If found, it splits the expansion on whitespace and prepends the result to the remaining arguments. If not found, args pass through unchanged.

    module NotionCli.CommandAlias (
        expandAlias,
        builtinCommands,
    ) where

    builtinCommands :: [Text]
    builtinCommands = ["page", "comment", "config", "help", "alias"]

    expandAlias :: Map Text Text -> [String] -> [String]
    expandAlias aliases args = case args of
        [] -> []
        (first : rest) ->
            let firstText = Text.pack first
             in if firstText `elem` builtinCommands
                    then args
                    else case Map.lookup firstText aliases of
                        Nothing -> args
                        Just expansion ->
                            map Text.unpack (Text.words expansion) <> rest

Key properties: first-argument only, single-pass (no recursive expansion), built-in protection, argument appending.

**Step 3: Extend the `config` command with an `aliases` subcommand.**

In `src/NotionCli/Commands/Config/Types.hs`, add `ConfigAliases` to the `ConfigCommand` type:

    data ConfigCommand = ConfigShow | ConfigAliases

In `src/NotionCli/Commands/Config/Parser.hs`, add the `aliases` subcommand to the `configCommandParser`:

    configCommandParser :: Parser ConfigCommand
    configCommandParser =
        subparser
            ( command "show" (info (pure ConfigShow <**> helper) (progDesc "Show resolved configuration"))
                <> command "aliases" (info (pure ConfigAliases <**> helper) (progDesc "List configured command aliases"))
            )

In `src/NotionCli/Commands/Config/Handler.hs`, add handling for `ConfigAliases`. The handler loads the user config (already done for `ConfigShow`), extracts `commandAliases`, and prints them in a formatted table. If the map is empty, print "No command aliases configured." Otherwise, print each alias left-justified with its expansion, sorted alphabetically:

    handleConfigCommand mWorkspace ConfigAliases = showAliases

    showAliases :: IO ()
    showAliases = do
        mUserConf <- loadUserConfigSafe
        case mUserConf of
            Nothing -> TIO.putStrLn "No command aliases configured."
            Just userConf ->
                let aliases = commandAliases userConf
                 in if Map.null aliases
                        then TIO.putStrLn "No command aliases configured."
                        else do
                            let maxKeyLen = maximum $ map Text.length $ Map.keys aliases
                            mapM_
                                (\(name, expansion) ->
                                    TIO.putStrLn $
                                        Text.justifyLeft (maxKeyLen + 2) ' ' name <> "= " <> expansion
                                )
                                (Map.toAscList aliases)

The `loadUserConfigSafe` helper already exists in the handler module (used by `showConfig`), but it is currently defined inside the `where` clause of `showConfig`. It needs to be extracted to module-level scope so both `showConfig` and `showAliases` can use it.

**Step 4: Integrate alias expansion into `src/NotionCli/Cli.hs`.**

The critical change is switching from `execParser opts` to a three-step process:

1. Load the user config to get the command alias map.
2. Read raw args with `getArgs` and expand them with `expandAlias`.
3. Parse with `execParserPure` and `handleParseResult`.

The updated `runCli`:

    runCli :: IO ()
    runCli = do
        userConf <- loadUserConfigForAliases
        rawArgs <- getArgs
        let expandedArgs = expandAlias (commandAliases userConf) rawArgs
        FullCommand{globalOpts, cmd} <-
            handleParseResult $
                execParserPure (prefs showHelpOnEmpty) opts expandedArgs
        let mWorkspace = workspace globalOpts
        case cmd of
            Config configCmd -> handleConfigCommand mWorkspace configCmd
            Help helpCmd -> handleHelpCommand helpCmd
            _ -> do
                config <- resolveConfig mWorkspace
                withNotionClient config $ \methods ->
                    handleCommand methods cmd

The `loadUserConfigForAliases` helper loads the user config silently (falling back to `defaultUserConfig` on any error), since we need aliases before parsing but should not block the CLI on config errors:

    loadUserConfigForAliases :: IO UserConfig
    loadUserConfigForAliases = do
        result <- loadUserConfig
        case result of
            Right cfg -> cfg
            Left _ -> pure defaultUserConfig

New imports needed in `Cli.hs`: `System.Environment (getArgs)`, `Options.Applicative (execParserPure, handleParseResult, prefs, showHelpOnEmpty)`, `NotionCli.CommandAlias (expandAlias)`, `NotionCli.Config.UserConfig (loadUserConfig)`, `NotionCli.Config.Types (UserConfig(..), defaultUserConfig)`.

**Step 5: Update `notion-cli.cabal`.**

Add the new module to `exposed-modules`:

    NotionCli.CommandAlias

No new dependencies are needed. `System.Environment.getArgs` comes from `base`, and all other imports are from existing dependencies.


## Concrete Steps

All commands are run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

After making all the edits described in the Plan of Work, build the project:

    cabal build

Expected output should end with a line like:

    Building executable 'notion-cli' for notion-cli-0.1.0.0..

To test the config aliases listing with no aliases configured:

    cabal run notion-cli -- config aliases

Expected output:

    No command aliases configured.

To test with aliases, add to `~/.config/notion-cli/config.kdl`:

    command-alias {
        pl "page list"
    }

Then run:

    cabal run notion-cli -- config aliases

Expected output:

    pl  = page list

To test expansion:

    cabal run notion-cli -- pl --database-id some-id

This should behave identically to:

    cabal run notion-cli -- page list --database-id some-id

To test built-in protection, even if a command alias `page` were defined, running `notion-cli page` would invoke the real `page` command, not the alias.


## Validation and Acceptance

1. `cabal build` succeeds with no errors and no new warnings related to the command alias module.

2. Running `cabal run notion-cli -- config aliases` with no aliases configured prints "No command aliases configured."

3. After adding command aliases to the config file, running `cabal run notion-cli -- config aliases` prints the aliases in sorted order with aligned columns.

4. Running `cabal run notion-cli -- <alias> <extra-args>` expands the alias and passes extra arguments through to the expanded command.

5. Running `cabal run notion-cli -- page` (a built-in command) is never intercepted by a command alias, even if an alias named `page` exists in the config.

6. Running `cabal run notion-cli -- config --help` shows `aliases` as a registered subcommand alongside `show`.

7. The resource alias system (`notion-cli alias set/get/list/remove`) continues to work without interference.


## Idempotence and Recovery

All steps are additive file creations or edits. Building can be retried at any point with `cabal build`. If a KDL decoder change causes parse failures, the `KDL.option Map.empty` wrapper ensures that a missing `command-alias` node is handled gracefully, and the existing config without command aliases continues to work.

If a build fails partway, fix the issue and re-run `cabal build`. No destructive operations are involved.


## Interfaces and Dependencies

No new external dependencies are required. All needed modules (`Data.Map.Strict`, `Data.Text`, `System.Environment`, `Options.Applicative`, `KDL`) are already available.

At the end of this milestone, the following new module and its key exports must exist:

In `src/NotionCli/CommandAlias.hs`:

    expandAlias :: Map Text Text -> [String] -> [String]
    builtinCommands :: [Text]

The `UserConfig` type in `src/NotionCli/Config/Types.hs` gains a new field:

    commandAliases :: !(Map Text Text)

The `ConfigCommand` type in `src/NotionCli/Commands/Config/Types.hs` gains a new constructor:

    | ConfigAliases

The `configCommandParser` in `src/NotionCli/Commands/Config/Parser.hs` gains the `aliases` subcommand.

The `handleConfigCommand` in `src/NotionCli/Commands/Config/Handler.hs` gains handling for `ConfigAliases`.

The `runCli` function in `src/NotionCli/Cli.hs` switches from `execParser` to `getArgs` + `expandAlias` + `execParserPure` + `handleParseResult`.


---

Revision: 2026-03-29 — Renamed from "alias" to "command-alias" throughout to avoid conflicts with the resource alias system (`docs/plans/add-alias-system.md`). Changed the listing command from a standalone `alias list` to `config aliases` subcommand. Changed module from `NotionCli.Alias` to `NotionCli.CommandAlias`. Removed the `NotionCli.Commands.Alias` module tree entirely — the feature is integrated into the existing `config` command instead.
