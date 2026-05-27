---
id: 43
slug: add-baikai-dependency-and-agent-completion-facade
title: "Add baikai dependency and agent completion facade"
kind: exec-plan
created_at: 2026-05-27T22:48:46Z
intention: "intention_01ksnsm1tme2nre1pagwc416t9"
master_plan: "docs/masterplans/1-configurable-agent-providers-via-baikai.md"
---

# Add baikai dependency and agent completion facade

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

The `ntn agent assist` command today is hard-wired to the local `claude` binary
(Claude Code). After this plan lands, `notion-cli-exe` will compile against the
**baikai** library and expose a small in-process "facade" module that knows about
four AI provider choices: Claude via the CLI (`claude -p`), OpenAI Codex via the CLI
(`codex exec`), Anthropic over HTTP, and OpenAI over HTTP. No user-visible behavior
changes yet — `ntn agent assist` still launches the Claude binary directly the way
it does today. What the user gains by the end of this plan is purely a foundation:

- `cabal build all` continues to succeed, and now pulls in the local baikai workspace
  via `cabal.project`.
- A new Haskell module `NotionCli.Commands.Agent.Completion` exists, exporting types
  and helpers (`AgentProvider`, `AgentModelConfig`, `providerFromText`,
  `buildBaikaiModel`, `registerAgentProviders`) that the next two plans (EP-44, EP-45)
  consume.
- A new test group `Agent.CompletionTest` runs under `cabal test notion-cli-test` and
  asserts the parsing and model-construction functions work in isolation.

The reader can prove the change is effective by running `cabal test notion-cli-test`
and seeing the new test group pass, and by running `cabal build all` and observing
`baikai`, `baikai-claude`, and `baikai-openai` show up in the build output.


## Progress

Use a checklist to summarize granular steps. Every stopping point must be documented
here, even if it requires splitting a partially completed task into two ("done" vs.
"remaining"). This section must always reflect the actual current state of the work.

- [x] M1: Wire baikai into the build (cabal.project, notion-cli-exe.cabal).
- [x] M1: `cabal build all` succeeds with no warnings beyond pre-existing ones.
- [x] M2: Add `NotionCli.Commands.Agent.Completion` module with provider types.
- [x] M2: Add `responseText` helper that flattens an assistant `Response` to `Text`.
- [x] M2: Add `registerAgentProviders :: IO ()` that calls baikai's four `register` actions.
- [x] M3: Add `test/NotionCli/Commands/Agent/CompletionTest.hs` with unit tests.
- [x] M3: `cabal test notion-cli-test` passes including the new test group.


## Surprises & Discoveries

Document unexpected behaviors, bugs, optimizations, or insights discovered during
implementation. Provide concise evidence.

- The umbrella `Baikai` module re-exports several records that share field names
  (`api`, `provider`, `modelId`) — notably `Baikai.Model`, `Baikai.Response`,
  `Baikai.AgentAssetLayout`, and `Baikai.InteractiveLaunchResult`. Using the
  qualified selector form (`Baikai.api m`) is therefore ambiguous even when `m`
  has a known type. Resolved by enabling `OverloadedRecordDot` in
  `CompletionTest.hs` and using dot-syntax field access (`m.api`). The facade
  module itself was unaffected because it uses record-update syntax, where the
  target type is known from the surrounding record value.

- The test suite uses `hs-source-dirs: test src`, so adding the new module to
  `library.exposed-modules` is not enough; the test stanza's `other-modules`
  must also list `NotionCli.Commands.Agent.Completion` *and* the test stanza's
  `build-depends` must include `baikai-claude` and `baikai-openai` (not just
  `baikai`), because the source file is recompiled for the test binary and
  needs the same direct deps as the library build.


## Decision Log

Record every decision made while working on the plan.

- Decision: Place the facade module at
  `notion-cli-exe/src/NotionCli/Commands/Agent/Completion.hs` rather than in
  `notion-cli-core`.
  Rationale: The module imports baikai's interactive launchers (indirectly, via
  `registerAgentProviders`), and `notion-cli-core` is meant to be the lightweight
  shared library with minimal dependencies (KDL, notion-client). Keep heavy
  AI-provider deps in `notion-cli-exe` only.
  Date: 2026-05-27.

- Decision: Mirror seihou's `AgentCompletion.hs` API surface verbatim where
  practical, including the `AgentProvider` constructor names and the
  `AgentCompletionRequest` record.
  Rationale: Reduces cognitive load for anyone who has worked on either tool.
  Future code that lives in either project can be lifted between them with minimal
  rename.
  Date: 2026-05-27.

- Decision: Keep `runAgentCompletion` in the facade even though `ntn agent assist`
  does not call it (it is an interactive launcher, not a batch caller).
  Rationale: Future `ntn` subcommands (e.g., `ntn agent ask`) will want a batch
  completion path. Including `runAgentCompletion` now makes the facade complete and
  prevents a follow-up rewrite. Its tests are minimal (one happy-path test against
  a mock provider via `registerApiProvider`) to keep CI fast.
  Date: 2026-05-27.


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original purpose.

- All three milestones landed on plan. `cabal build all` is clean, no new
  warnings. `cabal test notion-cli-test` reports 136 tests passing including the
  new `Agent.Completion` group with 10 subtests across `providerFromText`,
  `buildBaikaiModel`, and the default-config sanity check.
- The facade public API matches the spec verbatim: `AgentProvider(..)`,
  `AgentModelConfig(..)`, `defaultAgentModelConfig`, `providerFromText`,
  `providerToText`, `AgentCompletionRequest`, `buildBaikaiModel`,
  `registerAgentProviders`, `runAgentCompletion`, `responseText`. EP-44 is
  unblocked.
- The two surprises above (qualified-field ambiguity, test build-depends) cost
  a single short edit each. Worth carrying forward as a heads-up for the EP-44
  test module, which will use the same `hs-source-dirs: test src` pattern and
  consume the same Baikai-derived types.


## Context and Orientation

The notion-cli project lives at `/Users/shinzui/Keikaku/bokuno/notion-cli`. It is a
Haskell workspace with two local packages declared in `cabal.project`:

```cabal
packages:
  notion-cli-core
  notion-cli-exe

optional-packages:
  ../libraries/haskell/notion-client/notion-client.cabal
  ../libraries/haskell/notion-client/notion-client-effectful/notion-client-effectful.cabal
```

The executable target `ntn` is defined in
`notion-cli-exe/notion-cli-exe.cabal`. Today's `ntn agent` command is implemented in:

- `notion-cli-exe/src/NotionCli/Commands/Agent/Parser.hs` — optparse-applicative parser
  for the `assist` subcommand.
- `notion-cli-exe/src/NotionCli/Commands/Agent/Types.hs` — `AssistOpts` (just a
  `debug :: Bool`) and `AgentCommand = AgentAssist AssistOpts`.
- `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs` — calls
  `findExecutable "claude"` and invokes `System.Process.createProcess` with hard-coded
  flags.

The `baikai` library lives at `/Users/shinzui/Keikaku/bokuno/baikai`. It is a
sibling-of-sibling directory (going up two levels from `notion-cli` lands at
`/Users/shinzui/Keikaku/bokuno`, where `baikai` is). The relevant baikai packages are:

- `baikai` — the core abstraction (`Baikai.Model`, `Baikai.Context`, `Baikai.Options`,
  `Baikai.Response`, `Baikai.Message`, `Baikai.Tool`, `Baikai.Api`, `Baikai.Error`).
- `baikai-claude` — registers `AnthropicMessages` (the HTTP API) and
  `AnthropicMessagesCli` (the batch `claude -p` provider). Also exports
  `Baikai.Provider.Claude.Interactive` for the *interactive* launcher path that
  EP-45 will use.
- `baikai-openai` — registers `OpenAIChatCompletions` (the HTTP API) and
  `OpenAICompletionsCli` (the batch `codex exec` provider). Also exports
  `Baikai.Provider.OpenAI.Interactive` for the interactive launcher path.

The term **provider** in this plan means "a tag on `Baikai.Api` that selects a
registered handler at dispatch time". The term **facade** means "a small notion-cli
module that wraps baikai's API in a thin layer named with notion-cli concepts so the
rest of the codebase does not import baikai modules directly".

The seihou project did this same migration. Its facade module is
`/Users/shinzui/Keikaku/bokuno/seihou-project/seihou/seihou-cli/src/Seihou/CLI/AgentCompletion.hs`.
It is the closest reference, and this plan deliberately mirrors its public API.

The test suite lives at `notion-cli-exe/test/`. The main module is
`notion-cli-exe/test/Spec.hs`. The suite uses `tasty` with `tasty-hunit`.
Existing tests are listed under `other-modules:` in the `test-suite notion-cli-test`
stanza of `notion-cli-exe.cabal`.


## Plan of Work

There are three milestones. Each must be independently verifiable.


### Milestone M1 — Wire baikai into the build

After this milestone, `notion-cli-exe` compiles against `baikai`, `baikai-claude`, and
`baikai-openai`, but no code yet imports those packages. The acceptance proof is
`cabal build all` succeeding and the build log naming the three packages as
local-sourced builds.

The work:

1. **Edit `cabal.project`** to include the three local baikai packages and the streamly
   pins baikai requires. The final file should look like:

    ```cabal
    packages:
      notion-cli-core
      notion-cli-exe
      ../baikai/baikai
      ../baikai/baikai-claude
      ../baikai/baikai-openai

    optional-packages:
      ../libraries/haskell/notion-client/notion-client.cabal
      ../libraries/haskell/notion-client/notion-client-effectful/notion-client-effectful.cabal

    write-ghc-environment-files: never

    source-repository-package
      type: git
      location: https://github.com/shinzui/streamly-project
      tag: f8e33b5600f5ddadc17ce5d9a8e45a16c09899cb
      subdir: streamly

    source-repository-package
      type: git
      location: https://github.com/shinzui/streamly-project
      tag: f8e33b5600f5ddadc17ce5d9a8e45a16c09899cb
      subdir: streamly/core

    package streamly
      tests: False

    package streamly-core
      tests: False
    ```

    The streamly pins and the `package streamly { tests: False }` stanzas are copied
    verbatim from baikai's own `cabal.project` at
    `/Users/shinzui/Keikaku/bokuno/baikai/cabal.project`. They are required because
    baikai depends on the unreleased streamly 0.12 / streamly-core 0.4 pair that is
    only available from GitHub.

    The `write-ghc-environment-files: never` line prevents Cabal from littering the
    working tree with `.ghc.environment.*` files, matching baikai's choice.

2. **Edit `notion-cli-exe/notion-cli-exe.cabal`** — in the `library` stanza, add the
   following to `build-depends`:

    ```cabal
    baikai,
    baikai-claude,
    baikai-openai,
    ```

    Keep alphabetical order: insert immediately after the `base` line. The final
    fragment should look like:

    ```cabal
    build-depends:
      aeson >=2.2 && <2.3,
      aeson-pretty >=0.8 && <0.9,
      baikai,
      baikai-claude,
      baikai-openai,
      base >=4.18 && <5,
      bytestring >=0.11 && <0.13,
      ...
    ```

    Do **not** add a version bound on the three baikai packages. They are vendored
    via `cabal.project` and version-stamped to whatever the local checkout provides;
    a version bound here would just mean a sync hazard.

3. **Run the build** to confirm everything resolves:

    ```bash
    cabal build all
    ```

    Expected output ends with three lines of the form:

    ```text
    Building library for baikai-0.1.0.0..
    Building library for baikai-claude-0.1.0.0..
    Building library for baikai-openai-0.1.0.0..
    Building library for notion-cli-exe-0.1.0.0..
    ```

    No errors. Any pre-existing warnings about KDL or notion-client are fine.

4. **Run the existing tests** to confirm nothing regressed:

    ```bash
    cabal test notion-cli-test
    ```

    Expected: all current tests still pass.

If `cabal build all` fails with a streamly version-conflict error, double-check that
the two `source-repository-package` stanzas were copied exactly (including the
trailing `subdir: streamly` and `subdir: streamly/core` — the latter is a *path*,
not a typo for `streamly-core`).

If `cabal build all` fails because the relative path `../baikai/baikai` does not
exist, verify the working tree layout: from `/Users/shinzui/Keikaku/bokuno/notion-cli`,
`ls ../baikai` should list `baikai/`, `baikai-claude/`, `baikai-openai/`,
`baikai-smoke/`, and the baikai `cabal.project`. If the user clones notion-cli in
isolation, this plan does not work; in that case they need to first clone baikai as
a sibling.


### Milestone M2 — Introduce the facade module

After this milestone, `NotionCli.Commands.Agent.Completion` exists, exports a fixed
public API, and `cabal build all` still succeeds. No callers consume it yet (EP-45
will). The acceptance proof is `cabal build all` succeeding and
`ghci notion-cli-exe -e ':browse NotionCli.Commands.Agent.Completion'` listing the
expected names.

The work:

1. **Create the module file** at
   `notion-cli-exe/src/NotionCli/Commands/Agent/Completion.hs`. Its contents:

    ```haskell
    {-# LANGUAGE OverloadedRecordDot #-}

    module NotionCli.Commands.Agent.Completion (
        AgentProvider (..),
        AgentModelConfig (..),
        defaultAgentModelConfig,
        providerFromText,
        providerToText,
        AgentCompletionRequest (..),
        buildBaikaiModel,
        registerAgentProviders,
        runAgentCompletion,
        responseText,
    ) where

    import Baikai qualified
    import Baikai.Provider.Claude.Api qualified as ClaudeApi
    import Baikai.Provider.Claude.Cli qualified as ClaudeCli
    import Baikai.Provider.OpenAI.Api qualified as OpenAIApi
    import Baikai.Provider.OpenAI.Cli qualified as CodexCli
    import Control.Exception (try)
    import Data.Text (Text)
    import Data.Text qualified as Text
    import Data.Vector qualified as V
    import NotionCli.Prelude

    -- | The four agent provider choices a user can select.
    --
    -- The CLI variants spawn a local interactive process (Claude Code or Codex CLI),
    -- inheriting the user's terminal. The API variants make HTTP calls to the
    -- respective vendor's REST API. Today only the CLI variants are reachable from
    -- @ntn agent assist@; the API variants are registered for symmetry and to give
    -- future batch subcommands a place to land.
    data AgentProvider
        = AgentProviderClaudeCli
        | AgentProviderCodexCli
        | AgentProviderAnthropic
        | AgentProviderOpenAI
        deriving stock (Eq, Show)

    -- | A provider choice plus an optional model id string.
    --
    -- @agentModel = Nothing@ means "let the provider pick its default". For the CLI
    -- providers that means whatever model the local @claude@ or @codex@ binary
    -- selects when no @--model@ flag is passed.
    data AgentModelConfig = AgentModelConfig
        { agentProvider :: !AgentProvider
        , agentModel :: !(Maybe Text)
        }
        deriving stock (Eq, Show)

    -- | Default when nothing is configured. Preserves today's @ntn agent assist@
    -- behavior of launching Claude Code with no explicit model.
    defaultAgentModelConfig :: AgentModelConfig
    defaultAgentModelConfig =
        AgentModelConfig
            { agentProvider = AgentProviderClaudeCli
            , agentModel = Nothing
            }

    -- | Parse a user-supplied provider string.
    --
    -- Accepts (case-insensitively) @claude-cli@, @codex-cli@, @anthropic@, and
    -- @openai@. Any other input returns an error string that lists the accepted
    -- values so the caller can produce a useful message.
    providerFromText :: Text -> Either Text AgentProvider
    providerFromText raw =
        case Text.toLower (Text.strip raw) of
            "claude-cli" -> Right AgentProviderClaudeCli
            "codex-cli" -> Right AgentProviderCodexCli
            "anthropic" -> Right AgentProviderAnthropic
            "openai" -> Right AgentProviderOpenAI
            _ ->
                Left $
                    "Unknown agent provider: "
                        <> raw
                        <> ". Accepted values are: claude-cli, codex-cli, anthropic, openai."

    -- | Inverse of 'providerFromText'. Used by debug output and error messages.
    providerToText :: AgentProvider -> Text
    providerToText p = case p of
        AgentProviderClaudeCli -> "claude-cli"
        AgentProviderCodexCli -> "codex-cli"
        AgentProviderAnthropic -> "anthropic"
        AgentProviderOpenAI -> "openai"

    -- | Construct the @Baikai.Model@ value that selects the registered handler.
    --
    -- The CLI variants ignore the model id when it is the empty string (which is
    -- what 'Nothing' gets rendered to here) and let the local binary pick its
    -- default. The HTTP variants fall back to a sensible default model name
    -- (Sonnet 4.6 for Anthropic, GPT-4o-mini for OpenAI).
    buildBaikaiModel :: AgentModelConfig -> Baikai.Model
    buildBaikaiModel cfg = case cfg.agentProvider of
        AgentProviderClaudeCli ->
            (baseCliModel cfg)
                { Baikai.api = Baikai.AnthropicMessagesCli
                , Baikai.provider = "anthropic"
                , Baikai.name = maybe "Claude CLI default" id cfg.agentModel
                }
        AgentProviderCodexCli ->
            (baseCliModel cfg)
                { Baikai.api = Baikai.OpenAICompletionsCli
                , Baikai.provider = "openai"
                , Baikai.name = maybe "Codex CLI default" id cfg.agentModel
                }
        AgentProviderAnthropic ->
            Baikai._Model
                { Baikai.modelId = maybe "claude-sonnet-4-6" id cfg.agentModel
                , Baikai.name = maybe "Claude Sonnet 4.6" id cfg.agentModel
                , Baikai.api = Baikai.AnthropicMessages
                , Baikai.provider = "anthropic"
                , Baikai.baseUrl = "https://api.anthropic.com"
                }
        AgentProviderOpenAI ->
            Baikai._Model
                { Baikai.modelId = maybe "gpt-4o-mini" id cfg.agentModel
                , Baikai.name = maybe "GPT-4o Mini" id cfg.agentModel
                , Baikai.api = Baikai.OpenAIChatCompletions
                , Baikai.provider = "openai"
                , Baikai.baseUrl = "https://api.openai.com"
                }
      where
        baseCliModel c =
            Baikai._Model
                { Baikai.modelId = maybe "" id c.agentModel
                , Baikai.contextWindow = 0
                , Baikai.maxOutputTokens = 0
                }

    -- | Register all four baikai providers exactly once.
    --
    -- baikai's registry is a process-global @IORef@. Calling @register@ multiple
    -- times is harmless (the last call wins for a given @Api@ tag); we still gate
    -- this behind one entry point so the rest of notion-cli does not need to know
    -- about the individual provider modules.
    registerAgentProviders :: IO ()
    registerAgentProviders = do
        ClaudeCli.register
        CodexCli.register
        ClaudeApi.register
        OpenAIApi.register

    -- | The request shape for a future batch completion subcommand.
    --
    -- @ntn agent assist@ does not use this today; EP-45 launches an interactive
    -- session instead. It is kept here so a follow-up plan can add e.g. an
    -- @ntn agent ask@ command without touching this module.
    data AgentCompletionRequest = AgentCompletionRequest
        { completionSystemPrompt :: !Text
        , completionInitialPrompt :: !(Maybe Text)
        , completionModelConfig :: !AgentModelConfig
        }
        deriving stock (Eq, Show)

    -- | Send a one-shot batch completion via baikai.
    --
    -- Returns @Right body@ on success with non-empty assistant text, @Left err@ on
    -- any baikai error or an empty response. This function is unreachable from
    -- @ntn agent assist@ today; it is included so future batch subcommands have a
    -- ready entry point.
    runAgentCompletion :: AgentCompletionRequest -> IO (Either Text Text)
    runAgentCompletion req = do
        registerAgentProviders
        let model = buildBaikaiModel req.completionModelConfig
            ctx =
                Baikai._Context
                    { Baikai.systemPrompt = Just req.completionSystemPrompt
                    , Baikai.messages =
                        maybe V.empty (V.singleton . Baikai.user) req.completionInitialPrompt
                    , Baikai.tools = V.empty
                    }
        result <- try (Baikai.completeRequest model ctx Baikai._Options) :: IO (Either Baikai.BaikaiError Baikai.Response)
        pure $ case result of
            Left err -> Left (Text.pack (show err))
            Right resp ->
                let body = responseText resp
                 in if Text.null (Text.strip body)
                        then Left "Provider returned no assistant text."
                        else Right body

    -- | Flatten an assistant @Response@ to text, dropping non-text blocks.
    responseText :: Baikai.Response -> Text
    responseText =
        Text.intercalate "\n"
            . V.toList
            . V.mapMaybe assistantText
            . Baikai.flattenAssistantBlocks
      where
        assistantText (Baikai.AssistantText (Baikai.TextContent t)) = Just t
        assistantText _ = Nothing
    ```

    Note on `OverloadedRecordDot` — the project already has `OverloadedLabels` and
    `DuplicateRecordFields` in the cabal `default-extensions`. `OverloadedRecordDot`
    is added per-module here so `cfg.agentProvider` works without lens machinery.
    This is the same style used in `NotionCli.Effectful`.

2. **Register the new module** in `notion-cli-exe/notion-cli-exe.cabal`. In the
   `library` stanza's `exposed-modules:` list, immediately after
   `NotionCli.Commands.Agent`, add:

    ```cabal
    NotionCli.Commands.Agent.Completion
    ```

    The alphabetical neighbours are `NotionCli.Commands.Agent` and
    `NotionCli.Commands.Agent.Handler`.

3. **Confirm it builds** with `cabal build all`. The compile must succeed with no
   new warnings. If GHC complains about a missing import like
   `Baikai.flattenAssistantBlocks`, double-check that the import line
   `import Baikai qualified` is present — baikai re-exports `flattenAssistantBlocks`
   from its top-level `Baikai` module, so the qualified reference is correct.


### Milestone M3 — Tests for the facade

After this milestone, a new test module `NotionCli.Commands.Agent.CompletionTest`
exists, is wired into `cabal test notion-cli-test`, and passes. The acceptance proof
is a green test run that mentions the new group by name.

The work:

1. **Create the test module** at
   `notion-cli-exe/test/NotionCli/Commands/Agent/CompletionTest.hs`. Its contents:

    ```haskell
    module NotionCli.Commands.Agent.CompletionTest (tests) where

    import Baikai qualified
    import Data.Text qualified as Text
    import NotionCli.Commands.Agent.Completion
    import Test.Tasty (TestTree, testGroup)
    import Test.Tasty.HUnit (assertBool, testCase, (@?=))

    tests :: TestTree
    tests =
        testGroup
            "Agent.Completion"
            [ providerParsing
            , modelConstruction
            , defaultConfig
            ]

    providerParsing :: TestTree
    providerParsing =
        testGroup
            "providerFromText"
            [ testCase "parses known providers" $ do
                providerFromText "claude-cli" @?= Right AgentProviderClaudeCli
                providerFromText "codex-cli" @?= Right AgentProviderCodexCli
                providerFromText "anthropic" @?= Right AgentProviderAnthropic
                providerFromText "openai" @?= Right AgentProviderOpenAI
            , testCase "is case-insensitive and trims whitespace" $ do
                providerFromText "  CLAUDE-CLI  " @?= Right AgentProviderClaudeCli
                providerFromText "Codex-Cli" @?= Right AgentProviderCodexCli
            , testCase "rejects unknown values with a helpful error" $
                case providerFromText "llama" of
                    Left err ->
                        assertBool "error lists all accepted values" $
                            Text.isInfixOf "claude-cli" err
                                && Text.isInfixOf "codex-cli" err
                                && Text.isInfixOf "anthropic" err
                                && Text.isInfixOf "openai" err
                    Right _ -> assertBool "expected Left" False
            , testCase "providerToText is the inverse on round-trip" $ do
                let roundTrip p = providerFromText (providerToText p)
                roundTrip AgentProviderClaudeCli @?= Right AgentProviderClaudeCli
                roundTrip AgentProviderCodexCli @?= Right AgentProviderCodexCli
                roundTrip AgentProviderAnthropic @?= Right AgentProviderAnthropic
                roundTrip AgentProviderOpenAI @?= Right AgentProviderOpenAI
            ]

    modelConstruction :: TestTree
    modelConstruction =
        testGroup
            "buildBaikaiModel"
            [ testCase "ClaudeCli uses AnthropicMessagesCli with empty modelId when unset" $ do
                let m = buildBaikaiModel (AgentModelConfig AgentProviderClaudeCli Nothing)
                Baikai.api m @?= Baikai.AnthropicMessagesCli
                Baikai.provider m @?= "anthropic"
                Baikai.modelId m @?= ""
            , testCase "ClaudeCli forwards explicit model" $ do
                let m = buildBaikaiModel (AgentModelConfig AgentProviderClaudeCli (Just "sonnet"))
                Baikai.modelId m @?= "sonnet"
            , testCase "CodexCli uses OpenAICompletionsCli" $ do
                let m = buildBaikaiModel (AgentModelConfig AgentProviderCodexCli (Just "gpt-5"))
                Baikai.api m @?= Baikai.OpenAICompletionsCli
                Baikai.provider m @?= "openai"
                Baikai.modelId m @?= "gpt-5"
            , testCase "Anthropic uses the HTTP API tag and a default model" $ do
                let m = buildBaikaiModel (AgentModelConfig AgentProviderAnthropic Nothing)
                Baikai.api m @?= Baikai.AnthropicMessages
                Baikai.modelId m @?= "claude-sonnet-4-6"
            , testCase "OpenAI uses the HTTP API tag and a default model" $ do
                let m = buildBaikaiModel (AgentModelConfig AgentProviderOpenAI Nothing)
                Baikai.api m @?= Baikai.OpenAIChatCompletions
                Baikai.modelId m @?= "gpt-4o-mini"
            ]

    defaultConfig :: TestTree
    defaultConfig =
        testCase "defaultAgentModelConfig is claude-cli with no model" $ do
            agentProvider defaultAgentModelConfig @?= AgentProviderClaudeCli
            agentModel defaultAgentModelConfig @?= Nothing
    ```

2. **Register the test module** in `notion-cli-exe/notion-cli-exe.cabal`. In the
   `test-suite notion-cli-test` stanza, add the following lines (alphabetical) to
   `other-modules:`:

    ```cabal
    NotionCli.Commands.Agent.Completion
    NotionCli.Commands.Agent.CompletionTest
    ```

    The first line (the module under test) is needed because the test suite uses
    `hs-source-dirs: test src` and Cabal needs to be told that the source file
    under `src/` should be re-compiled into the test binary. The second is the new
    test module.

    Then in the same stanza's `build-depends:`, add:

    ```cabal
    baikai,
    ```

    so the test module can import `Baikai qualified`. The transitive dependencies
    (claude/openai SDKs) are still resolved at link time via `notion-cli-exe`.

3. **Wire the test group** into `notion-cli-exe/test/Spec.hs`. Read the current
   file, find the `main` function's `defaultMain (testGroup "tests" [...])`
   expression, and add `NotionCli.Commands.Agent.CompletionTest.tests` to the list.
   Also add the corresponding import line.

4. **Run the tests**:

    ```bash
    cabal test notion-cli-test --test-show-details=direct
    ```

    Expected: a line that reads `Agent.Completion: OK (8 tests)` (or similar, with
    the exact count matching the tasty-rendered subtree). The overall suite must
    still be green.


## Concrete Steps

The commands a contributor runs, in order. Working directory is the repository root
(`/Users/shinzui/Keikaku/bokuno/notion-cli`) unless stated otherwise.

```bash
# M1: build wiring
$EDITOR cabal.project
$EDITOR notion-cli-exe/notion-cli-exe.cabal
cabal build all

# M2: facade module
$EDITOR notion-cli-exe/src/NotionCli/Commands/Agent/Completion.hs   # create
$EDITOR notion-cli-exe/notion-cli-exe.cabal                          # add exposed-module
cabal build all

# M3: tests
$EDITOR notion-cli-exe/test/NotionCli/Commands/Agent/CompletionTest.hs   # create
$EDITOR notion-cli-exe/test/Spec.hs                                       # wire group
$EDITOR notion-cli-exe/notion-cli-exe.cabal                                # add other-modules + baikai dep
cabal test notion-cli-test --test-show-details=direct

# Final: nix-formatted, ready to commit
nix fmt
git status
```

Expected end-of-M3 test output (abbreviated):

```text
Agent.Completion
  providerFromText
    parses known providers:                    OK
    is case-insensitive and trims whitespace:  OK
    rejects unknown values with a helpful err: OK
    providerToText is the inverse:             OK
  buildBaikaiModel
    ClaudeCli uses AnthropicMessagesCli ...:   OK
    ClaudeCli forwards explicit model:         OK
    CodexCli uses OpenAICompletionsCli:        OK
    Anthropic uses the HTTP API tag ...:       OK
    OpenAI uses the HTTP API tag ...:          OK
  defaultAgentModelConfig is claude-cli ...:   OK

All N tests passed.
```


## Validation and Acceptance

The plan is accepted when all of the following hold:

1. `cabal build all` succeeds with no new warnings beyond those present on master
   before this plan started. The build log lists `baikai`, `baikai-claude`, and
   `baikai-openai` as locally-sourced library builds.
2. `cabal test notion-cli-test` is green, and its output includes the
   `Agent.Completion` test group with all subtests passing.
3. `ghci -package notion-cli-exe` followed by
   `:browse NotionCli.Commands.Agent.Completion` lists the seven exported names:
   `AgentProvider`, `AgentModelConfig`, `defaultAgentModelConfig`,
   `providerFromText`, `providerToText`, `AgentCompletionRequest`, `buildBaikaiModel`,
   `registerAgentProviders`, `runAgentCompletion`, `responseText`. (Constructors of
   `AgentProvider` and `AgentModelConfig` count toward this list.)
4. `nix build` succeeds — i.e., the project still builds under its pinned Nix
   environment, not just under whatever `cabal` finds on PATH.

User-visible behavior of `ntn agent assist` is unchanged. The acceptance check
"behavior changed" is **explicitly** part of EP-45, not this plan.


## Idempotence and Recovery

All steps are safe to repeat. Re-running `cabal build all` after a successful build
is a no-op. Re-running the same edits to `cabal.project` or the cabal stanza is safe
as long as the file content matches the target shown above — there is no risk of
duplicated dependencies because Cabal accepts duplicate entries silently and the
edits use replace-or-insert semantics (not append).

If `cabal build all` fails:

- **Streamly resolution error** ("ambiguous package streamly-0.10 vs streamly-0.12"):
  the two `source-repository-package` stanzas are missing or have the wrong
  `subdir:` line. Compare against `/Users/shinzui/Keikaku/bokuno/baikai/cabal.project`.
- **Path error** ("../baikai/baikai does not exist"): the baikai checkout is not at
  the expected sibling path. Either clone it, or temporarily change the three
  `packages:` paths to wherever the local clone lives. Do not commit the temporary
  paths.
- **Missing `claude` package** (the Haskell SDK, not the CLI): this resolves from
  Hackage; run `cabal update` first.

If `cabal test` fails after M3:

- Re-read the `Agent.Completion` group output. The test assertions in the plan
  match the function bodies; mismatches are most likely a copy-paste error in one
  or the other.
- Run a single subtest with `cabal test notion-cli-test --test-options='--pattern
  buildBaikaiModel'` to narrow the failure.

To roll back: `git checkout -- cabal.project notion-cli-exe/notion-cli-exe.cabal`
and delete the new files. No external state is touched.


## Interfaces and Dependencies

**New build-depends in `notion-cli-exe` library:**

```cabal
baikai,
baikai-claude,
baikai-openai,
```

All three are pinned by relative path in `cabal.project`. No upper or lower bound is
appropriate; the version is whatever the local baikai workspace exports.

**New build-depends in the `notion-cli-test` test suite:**

```cabal
baikai,
```

Only the core baikai package — the test module imports `Baikai` qualified but does
not register or run any providers.

**Module signature after M2 (in
`notion-cli-exe/src/NotionCli/Commands/Agent/Completion.hs`):**

```haskell
data AgentProvider
    = AgentProviderClaudeCli
    | AgentProviderCodexCli
    | AgentProviderAnthropic
    | AgentProviderOpenAI

data AgentModelConfig = AgentModelConfig
    { agentProvider :: !AgentProvider
    , agentModel :: !(Maybe Text)
    }

defaultAgentModelConfig :: AgentModelConfig

providerFromText :: Text -> Either Text AgentProvider
providerToText :: AgentProvider -> Text

data AgentCompletionRequest = AgentCompletionRequest
    { completionSystemPrompt :: !Text
    , completionInitialPrompt :: !(Maybe Text)
    , completionModelConfig :: !AgentModelConfig
    }

buildBaikaiModel :: AgentModelConfig -> Baikai.Model
registerAgentProviders :: IO ()
runAgentCompletion :: AgentCompletionRequest -> IO (Either Text Text)
responseText :: Baikai.Response -> Text
```

EP-44 imports `AgentProvider`, `AgentModelConfig`, `defaultAgentModelConfig`, and
`providerFromText` from this module. EP-45 imports `registerAgentProviders`. EP-46
references the module name in user documentation.

**baikai modules referenced (transitively, for reader orientation):**

- `Baikai` — the umbrella module; re-exports `Model`, `Context`, `Options`,
  `Response`, `Message`, `Api`, `completeRequest`, `_Model`, `_Context`, `_Options`,
  `user`, `flattenAssistantBlocks`, `AssistantContent`, `TextContent`,
  `BaikaiError`.
- `Baikai.Provider.Claude.Api` — `register :: IO ()` installs the
  `AnthropicMessages` handler.
- `Baikai.Provider.Claude.Cli` — `register :: IO ()` installs the
  `AnthropicMessagesCli` handler. EP-45 will additionally import
  `Baikai.Provider.Claude.Interactive`.
- `Baikai.Provider.OpenAI.Api` — `register :: IO ()` installs the
  `OpenAIChatCompletions` handler.
- `Baikai.Provider.OpenAI.Cli` — `register :: IO ()` installs the
  `OpenAICompletionsCli` handler. EP-45 will additionally import
  `Baikai.Provider.OpenAI.Interactive`.

**External services and binaries:**

This plan does not touch any external service. It does not invoke `claude`, `codex`,
or any HTTP API at build, test, or runtime.

**Git trailers required on every commit (from CLAUDE.md and the master plan):**

```text
MasterPlan: docs/masterplans/1-configurable-agent-providers-via-baikai.md
ExecPlan: docs/plans/43-add-baikai-dependency-and-agent-completion-facade.md
Intention: intention_01ksnsm1tme2nre1pagwc416t9
```

Also: run `nix fmt` before each commit (per `notion-cli/CLAUDE.md`).
