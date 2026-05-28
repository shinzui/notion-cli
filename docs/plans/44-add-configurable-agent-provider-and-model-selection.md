---
id: 44
slug: add-configurable-agent-provider-and-model-selection
title: "Add configurable agent provider and model selection"
kind: exec-plan
created_at: 2026-05-27T22:48:49Z
intention: "intention_01ksnsm1tme2nre1pagwc416t9"
master_plan: "docs/masterplans/1-configurable-agent-providers-via-baikai.md"
---

# Add configurable agent provider and model selection

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

Today `ntn agent assist` accepts only the single flag `--debug` and uses Claude Code
unconditionally. After this plan lands, the user has three ways to pick which AI
provider (`claude-cli`, `codex-cli`, `anthropic`, `openai`) and which model to use:

1. **CLI flags** on the assist command — `--provider claude-cli`, `--model sonnet`.
2. **Environment variables** — `NTN_AGENT_PROVIDER=codex-cli NTN_AGENT_MODEL=gpt-5`.
3. **KDL config** — a new optional stanza in `~/.config/ntn/config.kdl`
   (user-level) or `.ntn.kdl` (project-level):

    ```kdl
    agent {
        provider "claude-cli"
        model "sonnet"
    }
    ```

Precedence runs CLI flag → environment variable → project config → user config →
built-in default (which is `claude-cli` with no model). When two sources both specify
the same field, the higher-precedence one wins. Blank strings (after trimming) are
treated as "absent" so an unset KDL value cannot silently shadow a higher-precedence
source.

This plan does **not** change what `ntn agent assist` actually does at runtime — it
still launches Claude Code the old way, ignoring the resolved provider. That switch
is EP-45's job. What this plan delivers is:

- The `AssistOpts` record gains `agentProvider :: Maybe Text` and
  `agentModel :: Maybe Text` fields, and the parser accepts the two new flags.
- A new module `NotionCli.Commands.Agent.Config` exposes
  `loadAgentModelConfig :: AssistOpts -> IO (Either Text AgentModelConfig)` that runs
  the precedence pipeline and returns either a resolved config or a user-facing
  error.
- The KDL decoders in `NotionCli.Config.Types` accept (and ignore unknown values
  inside) the optional `agent` block in both user and project configs.
- A new test module `NotionCli.Commands.Agent.ConfigTest` exercises the precedence
  rules in pure form without touching the filesystem.

The reader can prove the change works by running `ntn agent assist --provider
codex-cli --model gpt-5 --debug` and observing that the existing debug output is
still printed (the new flags are accepted but currently ignored at runtime, exactly
as intended for this plan), and by running `cabal test notion-cli-test` and seeing
the new `Agent.Config` group pass.


## Progress

- [x] M1: Extend `AssistOpts` and `assistOptsParser` with `--provider` and `--model`.
- [x] M1: `ntn agent assist --provider claude-cli --model sonnet --debug` still prints the prompt.
- [x] M2: Extend the KDL decoders for user and project config with an optional `agent` stanza.
- [x] M2: `ntn agent assist --debug` still prints the prompt with an `agent` block present in config.
- [x] M3: Implement `NotionCli.Commands.Agent.Config` with the precedence resolver.
- [x] M3: Implement `loadAgentModelConfig` and constants for env var / config-key names.
- [x] M4: Add `NotionCli.Commands.Agent.ConfigTest` with pure precedence tests.
- [x] M4: `cabal test notion-cli-test` passes including the new test group.


## Surprises & Discoveries

- KDL combinator chosen: `KDL.option (Nothing, Nothing) $ KDL.nodeWith "agent" $
  KDL.children $ do ...`. This matches the `command-alias` style closely — both
  use `nodeWith` + `children`, the difference being that `agent` returns a pair
  of `Maybe Text` rather than a `Map`. No surprises in the decoder itself.

- M3 `loadAgentModelConfig` only needed type-annotated record access for the
  *project* config branch (`(p :: Config.ProjectConfig).agentProvider`) because
  `OverloadedRecordDot` on `u.agentProvider` resolves cleanly when `mUser ::
  Either Text UserConfig` — GHC knows `u :: UserConfig` from the case scrutinee.
  The project case has the same shape but I kept the explicit annotation for
  symmetry and clarity. `Config.UserConfig` and `Config.ProjectConfig` share
  the `agentProvider` / `agentModel` field names, so the annotation costs
  nothing and documents intent.

- M4 / `nix build`: the pinned `haskell-nix` flake input (`github:shinzui/haskell-nix`)
  was at commit `4747cb8` from 2026-04-24, which predates the baikai package
  overlays added in `1fe113b feat: add baikai package overlays`. Running
  `nix flake update haskell-nix` bumped it to `38402d7` (2026-05-26), which
  ships `patches/baikai/0.1.nix`, `patches/baikai-claude/0.1.nix`,
  `patches/baikai-openai/0.1.nix`, plus the `streamly` 0.11 / `streamly-core`
  0.3 patches that nixpkgs lacks. After the bump, `nix build` succeeds with
  only four local derivations rebuilt (notion-client, notion-client-effectful,
  notion-cli-core, notion-cli-exe) — all baikai dependencies are pre-built by
  the shared overlay. No edits to `nix/haskell-overlay.nix` were needed.


## Decision Log

- Decision: Keep the resolved config type (`AgentModelConfig`) in the existing
  `NotionCli.Commands.Agent.Completion` module from EP-43, rather than redefining
  it here.
  Rationale: Single source of truth. The Config module produces values of the
  Completion module's types.
  Date: 2026-05-27.

- Decision: Add fields directly to the existing `UserConfig` and `ProjectConfig`
  records in `NotionCli.Config.Types`, rather than creating a separate
  `AgentSettings` value with its own decoder file.
  Rationale: The existing types already aggregate "everything in the file" and
  parsing two records out of one KDL document would force readers to look in two
  places. The `agent.provider` and `agent.model` values are conceptually peers of
  `default-workspace` and `data-dir`.
  Date: 2026-05-27.

- Decision: Treat blank/whitespace strings (after `Text.strip`) as absent.
  Rationale: Matches seihou's behavior (see `seihou-cli/src/Seihou/CLI/AgentConfig.hs`
  `firstNonBlank`). Otherwise an empty `model ""` in a checked-in project config
  would silently shadow a user's `NTN_AGENT_MODEL` env var, which is confusing.
  Date: 2026-05-27.

- Decision: Validate provider strings at `loadAgentModelConfig` time, not at parse
  time inside `KDL.decodeFileWith`.
  Rationale: KDL parse errors are noisy and global (failing the parse aborts every
  other field). Validating in the resolver lets us produce a precise error message
  like "agent.provider = 'llama' in .ntn.kdl: expected one of ..." while still
  loading the rest of the config.
  Date: 2026-05-27.


## Outcomes & Retrospective

- All four milestones landed on plan. `cabal build all` is clean (no new
  warnings); `cabal test notion-cli-test` reports 144 tests passing including
  the new `Agent.Config` group with 8 subtests across the documented
  precedence rules. `cabal run ntn -- agent assist --help` lists both
  `--provider PROVIDER` and `--model MODEL` with the help text from M1.
  `cabal run ntn -- agent assist --provider codex-cli --model gpt-5 --debug`
  prints the same prompt as `--debug` alone, matching the M1 acceptance proof.

- KDL acceptance verified by hand-fixture in `/tmp/ntn-test-cfg/.ntn.kdl`:
  full `agent { provider "codex-cli"; model "gpt-5" }`, partial `agent {
  provider "anthropic" }`, and absent-block forms all parse cleanly and the
  rest of `ntn` is unaffected.

- `nix build` succeeds end-to-end and the built `./result/bin/ntn agent
  assist --help` lists the new flags. This required only a `nix flake update
  haskell-nix` to pick up the shared baikai/streamly overlays already shipped
  by the haskell-nix flake. The `nix/haskell-overlay.nix` file itself did not
  need editing — see Surprises for the full story.

- The resolver shipped with one minor code-style note: only the project-config
  field-access branches retained the explicit `(p :: Config.ProjectConfig)`
  type annotation. The user-config branches use plain `u.agentProvider` via
  `OverloadedRecordDot`, which is enough because GHC sees `u :: UserConfig`
  from the `case mUser of Right u ->` scrutinee. Kept the project annotation
  for symmetry and to make the resolver readable without scrolling back to
  the imports.

- EP-45 is unblocked. It will consume `loadAgentModelConfig` from
  `NotionCli.Commands.Agent.Config` and the `AgentModelConfig` /
  `AgentProvider` types from `NotionCli.Commands.Agent.Completion`.


## Context and Orientation

Before starting, read EP-43 in full at
`docs/plans/43-add-baikai-dependency-and-agent-completion-facade.md` — this plan
depends on the `NotionCli.Commands.Agent.Completion` module it introduces. EP-43 is
a hard dependency and must be Complete before this plan starts.

The repository root is `/Users/shinzui/Keikaku/bokuno/notion-cli`. The Haskell
workspace has two local packages: `notion-cli-core` (lightweight, KDL config, alias
store) and `notion-cli-exe` (CLI commands, the `ntn` executable, FZF, HTTP client
wiring).

Today's relevant files:

- `notion-cli-exe/src/NotionCli/Commands/Agent/Types.hs` — `AssistOpts` record with
  the single `debug :: Bool` field, and `AgentCommand = AgentAssist AssistOpts`.
- `notion-cli-exe/src/NotionCli/Commands/Agent/Parser.hs` — the optparse parser. The
  current body of `assistOptsParser` is:

    ```haskell
    assistOptsParser :: Parser AssistOpts
    assistOptsParser =
        AssistOpts
            <$> switch
                ( long "debug"
                    <> help "Print the system prompt instead of launching Claude Code"
                )
    ```

- `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs` — calls
  `handleAgentCommand config (AgentAssist opts)` and dispatches on `debug opts`. This
  plan does **not** modify the handler's runtime behavior; EP-45 does.

- `notion-cli-core/src/NotionCli/Config/Types.hs` — defines `UserConfig` (with
  `defaultWorkspace`, `workspaces`, `commandAliases`) and `ProjectConfig` (with
  `defaultWorkspace`, `dataDir`). Also defines the two `KDL.DocumentDecoder` values
  that parse them. The existing project config decoder is short and easy to extend:

    ```haskell
    projectConfigDecoder :: KDL.DocumentDecoder ProjectConfig
    projectConfigDecoder = KDL.document $ do
        mDefWs <- KDL.optional $ KDL.argAt @Text "default-workspace"
        mLegacyWs <- KDL.optional $ KDL.argAt @Text "workspace"
        ddir <- KDL.optional $ KDL.argAt @Text "data-dir"
        pure ProjectConfig{defaultWorkspace = mDefWs <|> mLegacyWs, dataDir = ddir}
    ```

- `notion-cli-core/src/NotionCli/Config/Resolve.hs` — composes user and project
  config into a `ResolvedConfig`. This file is **not** touched by this plan because
  the resolved agent config is independent of the resolved workspace config; the
  handler in EP-45 will read them separately.

- `notion-cli-exe/test/Spec.hs` — the tasty test driver.

Key term definitions used throughout this plan:

- **Precedence resolver** — a pure function `resolveAgentModelConfig :: AgentConfigInputs
  -> Either Text AgentModelConfig` that takes all input sources as parameters and
  picks the winner. The `IO` wrapper `loadAgentModelConfig` is responsible for
  populating `AgentConfigInputs` by reading env vars and config files.
- **KDL stanza** — a named node-with-children in a KDL document, e.g.
  `agent { provider "claude-cli"; model "sonnet" }`. KDL is the config format used
  by notion-cli; the decoders live in `kdl-hs >= 1.0`.
- **`AssistOpts`** — the record produced by the optparse-applicative parser for
  `ntn agent assist`. This plan extends it with two new optional fields.


## Plan of Work

Four milestones. The first two are independent (CLI and KDL changes). The third
brings them together via the resolver. The fourth adds tests.


### Milestone M1 — Extend `AssistOpts` and the CLI parser

After this milestone, `ntn agent assist --help` lists two new flags
(`--provider`, `--model`) and the binary still launches Claude exactly as today.
The acceptance proof is the help text containing the new lines and
`ntn agent assist --provider codex-cli --model gpt-5 --debug` printing the same
prompt that `ntn agent assist --debug` prints today.

The work:

1. **Edit `notion-cli-exe/src/NotionCli/Commands/Agent/Types.hs`.** Extend the
   `AssistOpts` record so it now reads:

    ```haskell
    data AssistOpts = AssistOpts
        { debug :: !Bool
        , agentProvider :: !(Maybe Text)
        , agentModel :: !(Maybe Text)
        }
        deriving stock (Show, Eq)
    ```

    The file already imports `Data.Text (Text)` indirectly via the project's
    prelude module `NotionCli.Prelude`; if a fresh import is needed, add
    `import Data.Text (Text)`. The `deriving stock (Show, Eq)` is new — the
    existing record had no derived classes, but `Eq` is needed for the unit tests.

2. **Edit `notion-cli-exe/src/NotionCli/Commands/Agent/Parser.hs`.** Replace
   `assistOptsParser` with:

    ```haskell
    assistOptsParser :: Parser AssistOpts
    assistOptsParser =
        AssistOpts
            <$> switch
                ( long "debug"
                    <> help "Print the system prompt instead of launching the agent"
                )
            <*> optional
                ( option
                    (Text.pack <$> str)
                    ( long "provider"
                        <> metavar "PROVIDER"
                        <> help "Agent provider: claude-cli (default), codex-cli, anthropic, or openai"
                    )
                )
            <*> optional
                ( option
                    (Text.pack <$> str)
                    ( long "model"
                        <> metavar "MODEL"
                        <> help "Model name (e.g., sonnet, gpt-5). Defaults to the provider's choice."
                    )
                )
    ```

    Add `import Data.Text qualified as Text` at the top of the file if it is not
    already imported. Note the help line for `--debug` was lightly edited from
    "Claude Code" to "the agent" — this matches the file's role as
    provider-agnostic going forward.

3. **Build and smoke test:**

    ```bash
    cabal build all
    cabal run ntn -- agent assist --help
    ```

    Expected: the help text now lists the three flags. Then:

    ```bash
    cabal run ntn -- agent assist --provider codex-cli --model gpt-5 --debug
    ```

    Expected: prints the assembled system prompt (same as
    `cabal run ntn -- agent assist --debug` today). The provider and model values
    are accepted by optparse but completely ignored by the handler — that is
    intentional for this milestone.


### Milestone M2 — Extend KDL config with an optional `agent` stanza

After this milestone, both user (`~/.config/ntn/config.kdl`) and project
(`.ntn.kdl`) configs accept an optional `agent { provider "..."; model "..." }`
block. Missing blocks parse fine. Either field can be absent inside a present
block. The acceptance proof is loading a hand-crafted KDL file that contains the
block and reading the resulting `UserConfig` / `ProjectConfig` value in `ghci`.

The work:

1. **Edit `notion-cli-core/src/NotionCli/Config/Types.hs`.** Extend the existing
   `UserConfig` and `ProjectConfig` records and their decoders.

    `UserConfig` becomes:

    ```haskell
    data UserConfig = UserConfig
        { defaultWorkspace :: !(Maybe Text)
        , workspaces :: !(Map Text WorkspaceConfig)
        , commandAliases :: !(Map Text Text)
        , agentProvider :: !(Maybe Text)
        , agentModel :: !(Maybe Text)
        }
        deriving stock (Show, Eq)
    ```

    `ProjectConfig` becomes:

    ```haskell
    data ProjectConfig = ProjectConfig
        { defaultWorkspace :: !(Maybe Text)
        , dataDir :: !(Maybe Text)
        , agentProvider :: !(Maybe Text)
        , agentModel :: !(Maybe Text)
        }
        deriving stock (Show, Eq)
    ```

    Update `defaultUserConfig` so the new fields are `Nothing`:

    ```haskell
    defaultUserConfig :: UserConfig
    defaultUserConfig = UserConfig Nothing Map.empty Map.empty Nothing Nothing
    ```

    Update the `userConfigDecoder` body to consume an optional `agent` node:

    ```haskell
    userConfigDecoder :: KDL.DocumentDecoder UserConfig
    userConfigDecoder = KDL.document $ do
        defWs <- KDL.optional $ KDL.argAt @Text "default-workspace"
        wsList <- KDL.many $ KDL.nodeWith "workspace" workspaceEntryDecoder
        cmdAliases <- KDL.option Map.empty $
            KDL.nodeWith "command-alias" $
                KDL.children $ do
                    rawMap <- KDL.remainingNodesWith (KDL.arg @Text)
                    pure $ Map.mapMaybe listToMaybe rawMap
        (mProv, mMod) <- KDL.option (Nothing, Nothing) $
            KDL.nodeWith "agent" $
                KDL.children $ do
                    p <- KDL.optional $ KDL.argAt @Text "provider"
                    m <- KDL.optional $ KDL.argAt @Text "model"
                    pure (p, m)
        pure
            UserConfig
                { defaultWorkspace = defWs
                , workspaces = Map.fromList wsList
                , commandAliases = cmdAliases
                , agentProvider = mProv
                , agentModel = mMod
                }
    ```

    Update the `projectConfigDecoder` body similarly:

    ```haskell
    projectConfigDecoder :: KDL.DocumentDecoder ProjectConfig
    projectConfigDecoder = KDL.document $ do
        mDefWs <- KDL.optional $ KDL.argAt @Text "default-workspace"
        mLegacyWs <- KDL.optional $ KDL.argAt @Text "workspace"
        ddir <- KDL.optional $ KDL.argAt @Text "data-dir"
        (mProv, mMod) <- KDL.option (Nothing, Nothing) $
            KDL.nodeWith "agent" $
                KDL.children $ do
                    p <- KDL.optional $ KDL.argAt @Text "provider"
                    m <- KDL.optional $ KDL.argAt @Text "model"
                    pure (p, m)
        pure
            ProjectConfig
                { defaultWorkspace = mDefWs <|> mLegacyWs
                , dataDir = ddir
                , agentProvider = mProv
                , agentModel = mMod
                }
    ```

    Update the doc-comment KDL examples on the two decoders to mention the new
    block. For `userConfigDecoder`, add to the example:

    ```kdl
    agent {
        provider "claude-cli"
        model "sonnet"
    }
    ```

    For `projectConfigDecoder`:

    ```kdl
    agent {
        provider "codex-cli"
    }
    ```

2. **Build:** `cabal build all`. The compile must succeed. If GHC complains about
   a missing pattern in some other module that pattern-matches `UserConfig{..}`,
   those must be updated to include the new fields. Search for `UserConfig{` and
   `ProjectConfig{` and update each call site. (At the time of writing, only
   `defaultUserConfig` and the decoders use record-update syntax, so this is a
   small edit, but verify with grep.)

3. **Smoke test** in `ghci`:

    ```bash
    cabal repl notion-cli-core
    ```

    Then in `ghci`:

    ```haskell
    :set -package text
    import qualified KDL
    import NotionCli.Config.Types
    let src = "agent { provider \"codex-cli\"; model \"gpt-5\" }"
    KDL.decodeWith projectConfigDecoder "<inline>" src
    ```

    Expected: returns `Right (ProjectConfig {defaultWorkspace = Nothing, dataDir =
    Nothing, agentProvider = Just "codex-cli", agentModel = Just "gpt-5"})`.

    Also test that absent block still parses:

    ```haskell
    KDL.decodeWith projectConfigDecoder "<inline>" ""
    ```

    Expected: returns `Right (ProjectConfig Nothing Nothing Nothing Nothing)`.

   If the exact `KDL.decodeWith` signature differs in the installed `kdl-hs`
   version (the project pins `>=1.0 && <1.1`), adapt to whichever inline-decode
   helper that version exposes — the existing `UserConfig.loadUserConfig` calls
   `KDL.decodeFileWith userConfigDecoder path` and that path-based form is the
   canonical one.


### Milestone M3 — Precedence resolver

After this milestone, the new module `NotionCli.Commands.Agent.Config` exists and
exposes a precedence resolver. No caller invokes it yet. Acceptance is the build
succeeding and `:browse NotionCli.Commands.Agent.Config` listing the expected names.

The work:

1. **Create the module file** at
   `notion-cli-exe/src/NotionCli/Commands/Agent/Config.hs`:

    ```haskell
    {-# LANGUAGE OverloadedRecordDot #-}

    module NotionCli.Commands.Agent.Config (
        AgentConfigInputs (..),
        agentProviderEnvVar,
        agentModelEnvVar,
        agentProviderConfigKey,
        agentModelConfigKey,
        resolveAgentModelConfig,
        loadAgentModelConfig,
    ) where

    import Data.Text (Text)
    import Data.Text qualified as Text
    import NotionCli.Commands.Agent.Completion (
        AgentModelConfig (..),
        AgentProvider,
        defaultAgentModelConfig,
        providerFromText,
     )
    import NotionCli.Commands.Agent.Types (AssistOpts (..))
    import NotionCli.Config.ProjectConfig (loadProjectConfig)
    import NotionCli.Config.Types qualified as Config
    import NotionCli.Config.UserConfig (loadUserConfig)
    import NotionCli.Prelude
    import System.Environment (lookupEnv)

    -- | The environment variable that sets the agent provider. Read at runtime.
    agentProviderEnvVar :: String
    agentProviderEnvVar = "NTN_AGENT_PROVIDER"

    -- | The environment variable that sets the agent model.
    agentModelEnvVar :: String
    agentModelEnvVar = "NTN_AGENT_MODEL"

    -- | The KDL key (under the @agent@ stanza) for the provider value.
    agentProviderConfigKey :: Text
    agentProviderConfigKey = "agent.provider"

    -- | The KDL key (under the @agent@ stanza) for the model value.
    agentModelConfigKey :: Text
    agentModelConfigKey = "agent.model"

    -- | All input sources for the precedence resolver, in priority order
    -- (highest first).
    data AgentConfigInputs = AgentConfigInputs
        { cliProvider :: !(Maybe Text)
        , cliModel :: !(Maybe Text)
        , envProvider :: !(Maybe Text)
        , envModel :: !(Maybe Text)
        , projectProvider :: !(Maybe Text)
        , projectModel :: !(Maybe Text)
        , userProvider :: !(Maybe Text)
        , userModel :: !(Maybe Text)
        }
        deriving stock (Eq, Show)

    -- | Run the precedence pipeline. Pure; safe to test.
    --
    -- Precedence (highest wins): CLI > env > project config > user config >
    -- built-in default ('defaultAgentModelConfig'). Blank/whitespace strings are
    -- treated as absent.
    --
    -- Returns 'Left' when a present non-blank provider string is invalid. A
    -- present non-blank model string is always accepted (the provider validates
    -- it at dispatch time, not here).
    resolveAgentModelConfig :: AgentConfigInputs -> Either Text AgentModelConfig
    resolveAgentModelConfig inputs = do
        let providerCandidate =
                firstNonBlank
                    [ inputs.cliProvider
                    , inputs.envProvider
                    , inputs.projectProvider
                    , inputs.userProvider
                    ]
            modelCandidate =
                firstNonBlank
                    [ inputs.cliModel
                    , inputs.envModel
                    , inputs.projectModel
                    , inputs.userModel
                    ]
        prov <- case providerCandidate of
            Nothing -> Right (agentProvider defaultAgentModelConfig)
            Just raw -> providerFromText raw
        Right AgentModelConfig{agentProvider = prov, agentModel = modelCandidate}

    -- | Run the precedence pipeline against the real filesystem and environment.
    --
    -- Reads:
    --
    -- * 'AssistOpts' for CLI flags.
    -- * 'agentProviderEnvVar' and 'agentModelEnvVar' for env vars.
    -- * The first @.ntn.kdl@ found by walking up from cwd for project config.
    -- * The user-level config at @$NTN_CONFIG@ or @~/.config/ntn/config.kdl@.
    --
    -- Config-load warnings are surfaced via the same 'IO' actions that
    -- 'resolveConfig' already uses for workspace settings — the user has already
    -- seen those warnings by the time this is called, so we silently ignore
    -- parse failures here and fall through to a lower precedence source.
    loadAgentModelConfig :: AssistOpts -> IO (Either Text AgentModelConfig)
    loadAgentModelConfig opts = do
        envProv <- fmap toText <$> lookupEnv agentProviderEnvVar
        envMod <- fmap toText <$> lookupEnv agentModelEnvVar
        mUser <- loadUserConfig
        mProject <- loadProjectConfig
        let userProv = case mUser of
                Right u -> Config.agentProvider (u :: Config.UserConfig)
                Left _ -> Nothing
            userMod = case mUser of
                Right u -> Config.agentModel (u :: Config.UserConfig)
                Left _ -> Nothing
            projProv = case mProject of
                Just (_, Right p) -> Config.agentProvider (p :: Config.ProjectConfig)
                _ -> Nothing
            projMod = case mProject of
                Just (_, Right p) -> Config.agentModel (p :: Config.ProjectConfig)
                _ -> Nothing
        pure $
            resolveAgentModelConfig
                AgentConfigInputs
                    { cliProvider = opts.agentProvider
                    , cliModel = opts.agentModel
                    , envProvider = envProv
                    , envModel = envMod
                    , projectProvider = projProv
                    , projectModel = projMod
                    , userProvider = userProv
                    , userModel = userMod
                    }

    -- | First entry that is 'Just' and not blank/whitespace after trimming.
    firstNonBlank :: [Maybe Text] -> Maybe Text
    firstNonBlank = foldr step Nothing
      where
        step Nothing acc = acc
        step (Just t) acc
            | Text.null (Text.strip t) = acc
            | otherwise = Just t

    toText :: String -> Text
    toText = Text.pack
    ```

    Two notes on the code:

    - The `loadAgentModelConfig` body uses `Config.agentProvider (u :: Config.UserConfig)`
      with an explicit type annotation. This is required because both `UserConfig` and
      `ProjectConfig` define a field called `agentProvider` (and the project's cabal
      file already has `DuplicateRecordFields` enabled). Without the annotation,
      GHC cannot pick a selector.

    - `lookupEnv` returns `Maybe String`, hence the small `toText` helper. We treat
      a present-but-empty env var as "absent" only after the resolver runs — it goes
      through `firstNonBlank` like everything else.

2. **Register the module** in `notion-cli-exe/notion-cli-exe.cabal`. Add to
   `exposed-modules:` (alphabetical, after `NotionCli.Commands.Agent.Completion`):

    ```cabal
    NotionCli.Commands.Agent.Config
    ```

3. **Build:** `cabal build all`. If a "Could not deduce" error mentions
   `Config.agentProvider`, the annotation `(u :: Config.UserConfig)` may need to
   be moved one level out — adjust to whatever form GHC accepts.


### Milestone M4 — Pure tests for the precedence resolver

After this milestone, `cabal test notion-cli-test` runs a new test group
`Agent.Config` that asserts every precedence rule exhaustively without touching
the filesystem or environment.

The work:

1. **Create the test module** at
   `notion-cli-exe/test/NotionCli/Commands/Agent/ConfigTest.hs`:

    ```haskell
    module NotionCli.Commands.Agent.ConfigTest (tests) where

    import Data.Text qualified as Text
    import NotionCli.Commands.Agent.Completion
    import NotionCli.Commands.Agent.Config
    import Test.Tasty (TestTree, testGroup)
    import Test.Tasty.HUnit (assertBool, testCase, (@?=))

    -- A blank-inputs starting point that individual tests override field-by-field.
    blank :: AgentConfigInputs
    blank =
        AgentConfigInputs
            { cliProvider = Nothing
            , cliModel = Nothing
            , envProvider = Nothing
            , envModel = Nothing
            , projectProvider = Nothing
            , projectModel = Nothing
            , userProvider = Nothing
            , userModel = Nothing
            }

    tests :: TestTree
    tests =
        testGroup
            "Agent.Config"
            [ testGroup
                "resolveAgentModelConfig"
                [ testCase "all-blank inputs yield the built-in default" $
                    resolveAgentModelConfig blank
                        @?= Right defaultAgentModelConfig
                , testCase "CLI flag beats env, project, user" $
                    resolveAgentModelConfig
                        blank
                            { cliProvider = Just "codex-cli"
                            , envProvider = Just "anthropic"
                            , projectProvider = Just "openai"
                            , userProvider = Just "claude-cli"
                            }
                        @?= Right
                            ( AgentModelConfig
                                { agentProvider = AgentProviderCodexCli
                                , agentModel = Nothing
                                }
                            )
                , testCase "env beats project and user" $
                    resolveAgentModelConfig
                        blank
                            { envProvider = Just "openai"
                            , projectProvider = Just "claude-cli"
                            , userProvider = Just "anthropic"
                            }
                        @?= Right
                            ( AgentModelConfig
                                { agentProvider = AgentProviderOpenAI
                                , agentModel = Nothing
                                }
                            )
                , testCase "project beats user" $
                    resolveAgentModelConfig
                        blank
                            { projectProvider = Just "anthropic"
                            , userProvider = Just "openai"
                            }
                        @?= Right
                            ( AgentModelConfig
                                { agentProvider = AgentProviderAnthropic
                                , agentModel = Nothing
                                }
                            )
                , testCase "blank strings are treated as absent" $
                    resolveAgentModelConfig
                        blank
                            { cliProvider = Just "   "
                            , envProvider = Just ""
                            , projectProvider = Just "codex-cli"
                            }
                        @?= Right
                            ( AgentModelConfig
                                { agentProvider = AgentProviderCodexCli
                                , agentModel = Nothing
                                }
                            )
                , testCase "model resolves independently of provider" $
                    resolveAgentModelConfig
                        blank
                            { cliProvider = Just "claude-cli"
                            , envModel = Just "sonnet"
                            }
                        @?= Right
                            ( AgentModelConfig
                                { agentProvider = AgentProviderClaudeCli
                                , agentModel = Just "sonnet"
                                }
                            )
                , testCase "invalid provider returns a useful error" $
                    case resolveAgentModelConfig blank{cliProvider = Just "llama"} of
                        Left err ->
                            assertBool "error names accepted values" $
                                Text.isInfixOf "claude-cli" err
                                    && Text.isInfixOf "codex-cli" err
                        Right _ -> assertBool "expected Left" False
                , testCase "an invalid lower-priority provider is preempted by a valid higher-priority one" $
                    -- The validator only runs against the winning candidate, so
                    -- garbage in user config is harmless if CLI/env override it.
                    resolveAgentModelConfig
                        blank
                            { cliProvider = Just "claude-cli"
                            , userProvider = Just "junk"
                            }
                        @?= Right
                            ( AgentModelConfig
                                { agentProvider = AgentProviderClaudeCli
                                , agentModel = Nothing
                                }
                            )
                ]
            ]
    ```

2. **Register the test module and the module under test** in
   `notion-cli-exe/notion-cli-exe.cabal`. In the `test-suite notion-cli-test` stanza,
   add to `other-modules:`:

    ```cabal
    NotionCli.Commands.Agent.Config
    NotionCli.Commands.Agent.ConfigTest
    NotionCli.Commands.Agent.Types
    ```

    `Types` is added because `Agent.Config` imports `AssistOpts` from it. Existing
    test modules use the same trick (e.g., `NotionCli.Commands.DataSource.Types`).

3. **Wire the test group** into `notion-cli-exe/test/Spec.hs`. Import
   `NotionCli.Commands.Agent.ConfigTest qualified as AgentConfigTest` and add
   `AgentConfigTest.tests` to the test-tree list in `main`.

4. **Run tests:**

    ```bash
    cabal test notion-cli-test --test-show-details=direct
    ```

    Expected output includes:

    ```text
    Agent.Config
      resolveAgentModelConfig
        all-blank inputs yield the built-in default: OK
        CLI flag beats env, project, user:           OK
        env beats project and user:                   OK
        project beats user:                            OK
        blank strings are treated as absent:           OK
        model resolves independently of provider:      OK
        invalid provider returns a useful error:       OK
        an invalid lower-priority provider ... :       OK
    ```


## Concrete Steps

```bash
# Working dir: /Users/shinzui/Keikaku/bokuno/notion-cli

# M1
$EDITOR notion-cli-exe/src/NotionCli/Commands/Agent/Types.hs
$EDITOR notion-cli-exe/src/NotionCli/Commands/Agent/Parser.hs
cabal build all
cabal run ntn -- agent assist --help        # verify new flags listed
cabal run ntn -- agent assist --provider codex-cli --model gpt-5 --debug
# Expected: same prompt as `ntn agent assist --debug` today.

# M2
$EDITOR notion-cli-core/src/NotionCli/Config/Types.hs
cabal build all
cabal repl notion-cli-core  # optional ghci spot check

# M3
$EDITOR notion-cli-exe/src/NotionCli/Commands/Agent/Config.hs   # create
$EDITOR notion-cli-exe/notion-cli-exe.cabal                      # exposed-modules
cabal build all

# M4
$EDITOR notion-cli-exe/test/NotionCli/Commands/Agent/ConfigTest.hs   # create
$EDITOR notion-cli-exe/test/Spec.hs                                   # wire group
$EDITOR notion-cli-exe/notion-cli-exe.cabal                            # test other-modules
cabal test notion-cli-test --test-show-details=direct

# Wrap up
nix fmt
git status
```


## Validation and Acceptance

Accepted when:

1. `cabal build all` succeeds with no new warnings.
2. `cabal test notion-cli-test` is green, including the new `Agent.Config` group
   with at least eight subtests.
3. `cabal run ntn -- agent assist --help` lists `--provider PROVIDER` and
   `--model MODEL` with the help text from M1.
4. `cabal run ntn -- agent assist --provider codex-cli --model gpt-5 --debug`
   prints the same prompt text as `cabal run ntn -- agent assist --debug` (the new
   flags are accepted but ignored at runtime, which is correct for this plan).
5. A hand-crafted `.ntn.kdl` containing `agent { provider "anthropic" }` parses
   successfully under the project config loader (verifiable in `ghci` per M2).
6. `nix build` succeeds.


## Idempotence and Recovery

All edits are safe to repeat. Re-running `cabal build all` after a successful
build is a no-op. Re-running the same test suite is a no-op.

If `cabal build all` fails with "duplicate field" errors after the KDL changes,
verify the `DuplicateRecordFields` extension is enabled in the relevant cabal
stanza — it already is for `notion-cli-core` and `notion-cli-exe`, but if the new
fields conflict with imports in a downstream module, fix the conflict by adding a
local type annotation (the pattern used in `loadAgentModelConfig`).

If a unit test fails:

- For provider-parsing failures, double-check the case-insensitivity behavior of
  `Text.toLower` (it uses Haskell `Char.toLower`, which is ASCII-only here — this
  is fine because the accepted strings are ASCII).
- For precedence failures, re-read `firstNonBlank` — the `foldr` walks
  left-to-right, picking the *first* `Just`-and-non-blank entry.

To roll back: `git checkout --` the four modified files and delete the two new
files. No external state is touched.


## Interfaces and Dependencies

**Existing modules modified:**

- `notion-cli-exe/src/NotionCli/Commands/Agent/Types.hs` — `AssistOpts` gains two
  optional `Text` fields.
- `notion-cli-exe/src/NotionCli/Commands/Agent/Parser.hs` — `assistOptsParser`
  gains two `optional` parsers.
- `notion-cli-core/src/NotionCli/Config/Types.hs` — `UserConfig`, `ProjectConfig`,
  `defaultUserConfig`, `userConfigDecoder`, `projectConfigDecoder` all gain two
  fields and the decoders gain an optional `agent` stanza.

**New modules:**

- `notion-cli-exe/src/NotionCli/Commands/Agent/Config.hs` —
  `AgentConfigInputs(..)`, `resolveAgentModelConfig`, `loadAgentModelConfig`,
  and four name constants.
- `notion-cli-exe/test/NotionCli/Commands/Agent/ConfigTest.hs` — tasty group
  `tests`.

**External dependencies:** none beyond what EP-43 added. No new entries in
`build-depends`.

**Consumed by EP-45:**

- `loadAgentModelConfig` is called from `handleAgentCommand` before the launcher
  dispatch.
- `AgentProvider`/`AgentModelConfig` values flow into baikai's interactive launcher
  wrappers.

**Git trailers required on every commit:**

```text
MasterPlan: docs/masterplans/1-configurable-agent-providers-via-baikai.md
ExecPlan: docs/plans/44-add-configurable-agent-provider-and-model-selection.md
Intention: intention_01ksnsm1tme2nre1pagwc416t9
```

Run `nix fmt` before each commit.
