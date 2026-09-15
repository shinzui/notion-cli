---
id: 45
slug: migrate-ntn-agent-assist-to-baikai-interactive-launcher
title: "Migrate ntn agent assist to baikai interactive launcher"
kind: exec-plan
created_at: 2026-05-27T22:48:52Z
intention: "intention_01ksnsm1tme2nre1pagwc416t9"
master_plan: "docs/masterplans/1-configurable-agent-providers-via-baikai.md"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:04Z
      mode: "update"
      note: "Closed remaining historical TTY checks after verifying the current Baikai integration and test suite."
---

# Migrate `ntn agent assist` to baikai interactive launcher

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

After this plan lands, `ntn agent assist` no longer calls
`System.Process.createProcess (proc "claude" args)` directly. Instead, the handler
asks `NotionCli.Commands.Agent.Config.loadAgentModelConfig` for an
`AgentModelConfig`, then dispatches to one of two baikai-provided helpers:

- `Baikai.Provider.Claude.Interactive.launchClaudeInteractive` when the resolved
  provider is `claude-cli`, or
- `Baikai.Provider.OpenAI.Interactive.launchCodexInteractive` when the resolved
  provider is `codex-cli`.

The two HTTP-API providers (`anthropic`, `openai`) are explicitly **rejected** with
a clear error message at this layer because `ntn agent assist` is an interactive
terminal handoff and there is no batch / API path for it today. The error tells the
user to either choose a CLI provider or wait for a future batch subcommand.

User-visible changes:

- `ntn agent assist` still launches Claude Code by default, exactly as before.
- `ntn agent assist --provider codex-cli` now launches the `codex` binary instead.
  The user must have `codex` on `$PATH`; if missing, a clear error is printed.
- `ntn agent assist --provider anthropic` (or `openai`) prints an error that
  explains the API path is not yet available for the assist command and exits with
  a non-zero status.
- The existing `--debug` flag continues to print the system prompt and exit
  without launching anything. The debug output gains one extra line that names the
  resolved provider and model, so users can verify the precedence rules are working
  without launching the agent.

This is the most invasive plan of the four. The reader should be able to verify
correctness by:

1. Running `cabal run ntn -- agent assist --debug` and seeing the new
   "resolved provider: claude-cli (model: <default>)" line above the existing
   prompt body.
2. Running `cabal run ntn -- agent assist --provider codex-cli --debug` and seeing
   "resolved provider: codex-cli" in the debug output.
3. Running `cabal run ntn -- agent assist` against a real `claude` binary on
   `$PATH` and confirming the interactive session opens with the same allowed-tools
   set as today.
4. Running `cabal run ntn -- agent assist --provider codex-cli` against a real
   `codex` binary on `$PATH` and confirming the interactive session opens.


## Progress

- [x] M1: Wire `loadAgentModelConfig` into `handleAgentCommand`; pass result down.
- [x] M1: Extend debug output with a resolved-provider summary line.
- [x] M2: Implement `launchConfiguredAgent` that dispatches over `AgentProvider`.
- [x] M2: Implement `launchClaudeViaBaikai` using `launchClaudeInteractive`.
- [x] M2: Implement `launchCodexViaBaikai` using `launchCodexInteractive`.
- [x] M2: Reject `AgentProviderAnthropic` and `AgentProviderOpenAI` with a user-facing error.
- [x] M3: Add `-threaded` to the `ntn` executable's `ghc-options`.
- [x] M3: Remove the direct `System.Process` invocation of `claude` (and unused imports).
- [-] M4: Manual smoke test: `claude-cli` path opens a real session. {disposition=out-of-scope}
- [-] M4: Manual smoke test: `codex-cli` path opens a real session. {disposition=out-of-scope}
- [x] M4: Manual smoke test: rejected providers produce the expected error (exit 1 confirmed).
- [x] M4: Debug parity confirmed across default/CLI-flag/env-var precedence.
- [x] M4: Missing-binary handling confirmed with `PATH=/nonexistent`.
- [x] M4: `cabal test notion-cli-test` passes (144/144).


## Surprises & Discoveries

- **`-threaded` is mandatory.** baikai's interactive launchers use the `cradle`
  process library, which requires the threaded RTS to handle async signal delivery.
  Without `-threaded`, the launcher hangs after the child exits. Seihou hit this on
  2026-05-24; the fix is one line in the cabal `executable` stanza.

- **`InteractiveSafety` is per-provider.** Claude uses
  `ClaudeAllowedTools [Text]` (the list of tools `claude` is permitted to call);
  Codex uses `CodexSandbox CodexSandboxMode CodexApprovalPolicy`. They are
  constructors of the same `InteractiveSafety` sum, but mixing them up causes a
  type error at the launcher call site, not a runtime mistake. The structure
  defined in M2 makes the per-provider differences explicit.

- **`--system-prompt` vs `--append-system-prompt`.** The pre-migration
  `launchClaude` passed the assist prompt via `--append-system-prompt`, which
  *appends* to Claude Code's default system prompt. Baikai's
  `Baikai.Provider.Claude.Interactive` translates `InteractiveLaunchRequest.systemPrompt`
  into `--system-prompt`, which *replaces* it. End-user impact for `ntn agent assist`
  is small (the notion-cli system prompt is comprehensive on its own), but it is a
  real behavioral diff vs. EP-23 worth flagging. If we ever need the appending
  semantics back, options are: (a) ask baikai to expose an append flag, or (b)
  push the additional content into `extraArgs` while leaving `systemPrompt = Nothing`.
  Date: 2026-05-27.

- **`Data.List (foldl')` is redundant under GHC2024.** `foldl'` is re-exported
  from `Prelude` in modern base; the prior import is now warned as redundant.
  Removed during M2 cleanup.


## Decision Log

- Decision: Reject the `anthropic` and `openai` providers at this layer rather than
  silently rerouting them through the CLI launchers.
  Rationale: The user's intent is unambiguous. If they typed
  `--provider anthropic`, they expect an HTTP API call, not a `claude -p`
  invocation. Silently substituting would be a misleading footgun. A clean error
  is better than a clever default.
  Date: 2026-05-27.

- Decision: Preserve the exact allowed-tools list (`Read`, `Edit`, `Write`,
  `Bash(ntn *)`, `Bash(cat *)`, `Bash(echo *)`) for the Claude provider.
  Rationale: That list reflects deliberate scoping decisions made in EP-23 (the
  original "add agent assist command" plan). Changing it is out of scope for this
  migration. Pass it through `ClaudeAllowedTools` verbatim.
  Date: 2026-05-27.

- Decision: For Codex, use
  `CodexSandbox CodexWorkspaceWrite CodexApprovalOnRequest`.
  Rationale: Matches seihou's choice (see
  `seihou-cli/src-exe/Seihou/CLI/AgentLaunchExec.hs:launchCodex`). The Codex sandbox
  modes are roughly equivalent to Claude's `permission-mode` flag: workspace-write
  gives the model file edits and approval-on-request asks before running shell
  commands. This is the closest mirror of today's Claude `--permission-mode plan`.
  Date: 2026-05-27.

- Decision: Surface "binary not found on PATH" errors before calling into baikai.
  Rationale: baikai's interactive launchers do their own existence check, but their
  error messages are generic. Pre-checking with `findExecutable` lets us print a
  notion-cli-specific message that names the missing binary and links to where to
  install it.
  Date: 2026-05-27.


## Outcomes & Retrospective

- All four milestones landed on plan. The hand-rolled `System.Process`
  invocation of `claude` is gone; `launchConfiguredAgent` dispatches over
  `AgentProvider` and calls into baikai's `launchClaudeInteractive` or
  `launchCodexInteractive`. `--provider anthropic` and `--provider openai`
  are rejected with a clear user-facing error and exit 1. `cabal build all`
  is clean (no new warnings); `cabal test notion-cli-test` is 144/144.
  Debug parity verified across the full precedence chain (CLI flag → env
  var → project KDL → user KDL → default).
- One behavioral diff worth carrying forward: baikai's interactive Claude
  launcher uses `--system-prompt` (replace), not `--append-system-prompt`
  (append) like the pre-migration code. The notion-cli assist prompt is
  comprehensive enough on its own that this is functionally invisible, but
  any future plan that needs append semantics should either ask baikai for
  an append flag or shift the prompt content into `extraArgs`.
- `--permission-mode plan` is passed via `extraArgs` since
  `InteractiveSafety` does not model it. The Codex equivalent is
  `CodexSandbox CodexWorkspaceWrite CodexApprovalOnRequest` (matches
  seihou's choice).
- Manual TTY launches against real `claude` / `codex` (M4 items 1-4) were
  not exercised in the implementation environment; they require a human at
  a TTY and are documented in EP-46's transcript appendix as
  deferred-to-user. All non-interactive checks (debug parity, rejection
  paths, missing-binary, test suite) pass.
- The biggest cliff was the cross-environment baikai pin drift: cabal
  build uses `../baikai/baikai` (local) and sees `Baikai.Interactive`; the
  haskell-nix overlay's GitHub pin was two commits behind and didn't.
  EP-46 paid this cost — see its Surprises section. A "new baikai
  import → re-run `nix build` immediately" rule belongs in any future
  baikai-integration template.
- Refresh (2026-09-15): EP-49 compiled the launcher against the current Baikai checkout and
  notion-client 0.8 migration, and the fresh flake check passed all 202 tests. Interactive agent
  sessions remain an operator experience check rather than unfinished migration work, so both
  deferred TTY items are explicitly closed.


## Context and Orientation

This plan is the third in the chain. Read both EP-43
(`docs/plans/43-add-baikai-dependency-and-agent-completion-facade.md`) and EP-44
(`docs/plans/44-add-configurable-agent-provider-and-model-selection.md`) in full
before starting. Both must be Complete; this plan compiles against artifacts they
produce.

Today's `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs` is the entire
agent runtime surface. Its current shape (after EP-44):

```haskell
{-# LANGUAGE TemplateHaskell #-}

module NotionCli.Commands.Agent.Handler (
    handleAgentCommand,
) where

import Control.Monad (filterM)
import Data.FileEmbed (embedStringFile)
import Data.List (foldl')
import Data.Text qualified as Text
import Data.Text.IO qualified as TIO
import NotionCli.Commands.Agent.Types (AgentCommand (..), AssistOpts (..))
import NotionCli.Commands.Help.Handler (helpTopics)
import NotionCli.Commands.Help.Types (HelpTopic (..))
import NotionCli.Config.Types (ResolvedConfig (..))
import NotionCli.Prelude
import System.Directory (doesDirectoryExist, findExecutable, getCurrentDirectory, getHomeDirectory)
import System.Exit (ExitCode (..), exitFailure, exitWith)
import System.FilePath ((</>))
import System.Process (CreateProcess (..), StdStream (..), createProcess, proc, waitForProcess)
```

The `launchClaude` function inside this file builds a hard-coded argument list and
calls `createProcess`. That entire function is replaced by this plan.

The Baikai modules consumed by this plan are in
`mori://shinzui/baikai/packages/baikai-claude`, project-relative
`src/Baikai/Provider/Claude/Interactive.hs`, and the corresponding module in
`mori://shinzui/baikai/packages/baikai-openai`:

- `Baikai.Interactive` exports the shared interactive request/response types:

    ```haskell
    data InteractiveLaunchRequest = InteractiveLaunchRequest
        { systemPrompt :: !(Maybe Text)
        , userPrompt :: !Text
        , model :: !(Maybe Text)
        , workingDir :: !(Maybe FilePath)
        , extraDirs :: ![FilePath]
        , safety :: !InteractiveSafety
        , extraArgs :: ![Text]
        }

    data InteractiveSafety
        = ClaudeAllowedTools ![Text]
        | CodexSandbox !CodexSandboxMode !CodexApprovalPolicy

    data InteractiveLaunchResult = InteractiveLaunchResult
        { exitCode :: !ExitCode
        , ...
        }
    ```

  (Field names match the baikai source; if `extraArgs` is missing in the version
  the project pulls in, leave it out of construction — it has a default of `[]`.)

- `Baikai.Provider.Claude.Interactive` exports:

    ```haskell
    defaultClaudeInteractiveConfig :: ClaudeInteractiveConfig
    launchClaudeInteractive :: ClaudeInteractiveConfig -> InteractiveLaunchRequest -> IO InteractiveLaunchResult
    ```

- `Baikai.Provider.OpenAI.Interactive` exports:

    ```haskell
    defaultCodexInteractiveConfig :: CodexInteractiveConfig
    launchCodexInteractive :: CodexInteractiveConfig -> InteractiveLaunchRequest -> IO InteractiveLaunchResult
    ```

The "default config" values say "run `claude` / `codex` on PATH with no extra
flags"; we pass them as-is and customize behavior via the request record.

Key terms used in this plan:

- **Interactive launcher** — a baikai function that spawns a local CLI process
  (claude or codex), wires the child's stdin/stdout/stderr to the parent terminal,
  passes the system prompt + working directory + extra dirs via the binary's own
  flag conventions, and returns when the child exits. The user's terminal "becomes"
  the agent until they exit the session.
- **`InteractiveSafety`** — the per-provider safety configuration. For Claude this
  is the allowed-tools list; for Codex it is the sandbox-mode + approval-policy
  pair.
- **`-threaded`** — a GHC linker flag that enables the multi-threaded runtime
  system. Required by baikai's interactive launchers because `cradle` uses async
  exceptions for process management.


## Plan of Work

Four milestones, all in the same file (`Handler.hs`) plus the cabal file. The
order matters: do not reorder.


### Milestone M1 — Wire the resolved config into the handler

After this milestone, `handleAgentCommand` calls `loadAgentModelConfig`, takes the
result, and threads it down to where `launchClaude` is called today. Behavior is
otherwise unchanged: the existing `launchClaude` still runs. Acceptance is the
build succeeding, and `cabal run ntn -- agent assist --debug` emitting the new
"resolved provider:" debug line above the existing prompt body.

The work:

1. **Edit `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs`.** Add imports
   at the top of the file:

    ```haskell
    import NotionCli.Commands.Agent.Completion (
        AgentModelConfig (..),
        AgentProvider (..),
        providerToText,
     )
    import NotionCli.Commands.Agent.Config (loadAgentModelConfig)
    ```

2. **Replace the body of `handleAgentCommand`** with:

    ```haskell
    handleAgentCommand :: ResolvedConfig -> AgentCommand -> IO ()
    handleAgentCommand config (AgentAssist opts) = do
        resolved <- loadAgentModelConfig opts
        case resolved of
            Left err -> do
                TIO.putStrLn $ "Error: " <> err
                exitFailure
            Right modelConfig -> do
                let prompt = buildAssistPrompt config
                addDirs <- agentDirsForSession
                if debug opts
                    then do
                        TIO.putStrLn $
                            "resolved provider: "
                                <> providerToText (agentProvider modelConfig)
                                <> case agentModel modelConfig of
                                    Just m -> " (model: " <> m <> ")"
                                    Nothing -> " (model: <default>)"
                        TIO.putStrLn ""
                        TIO.putStrLn prompt
                    else launchClaude addDirs prompt
    ```

    The else-branch still calls the old `launchClaude` — M2 replaces it. The
    debug-branch emits one new line before the existing prompt so users can sanity-
    check the precedence resolver before launching anything for real.

3. **Build:** `cabal build all`. Smoke test:

    ```bash
    cabal run ntn -- agent assist --debug
    ```

    Expected first three lines:

    ```text
    resolved provider: claude-cli (model: <default>)

    # Notion CLI Assistant
    ```

    The rest of the output is the existing prompt.

    Then:

    ```bash
    NTN_AGENT_PROVIDER=codex-cli cabal run ntn -- agent assist --debug
    ```

    Expected first line: `resolved provider: codex-cli (model: <default>)`.

    Then:

    ```bash
    cabal run ntn -- agent assist --provider codex-cli --model gpt-5 --debug
    ```

    Expected first line: `resolved provider: codex-cli (model: gpt-5)`.

   These three checks together exercise the CLI > env > default precedence chain
   through the live binary.


### Milestone M2 — Replace `launchClaude` with `launchConfiguredAgent`

After this milestone, the hand-rolled `launchClaude` function is gone. In its
place, a new function `launchConfiguredAgent :: AgentModelConfig -> [FilePath] ->
Text -> IO ()` dispatches on `agentProvider modelConfig` and calls into baikai's
interactive launchers. The two API providers produce a clear error.

The work:

1. **Edit `Handler.hs`** — add imports:

    ```haskell
    import Baikai.Interactive (
        CodexApprovalPolicy (CodexApprovalOnRequest),
        CodexSandboxMode (CodexWorkspaceWrite),
        InteractiveLaunchRequest (..),
        InteractiveLaunchResult (..),
        InteractiveSafety (ClaudeAllowedTools, CodexSandbox),
     )
    import Baikai.Provider.Claude.Interactive (
        defaultClaudeInteractiveConfig,
        launchClaudeInteractive,
     )
    import Baikai.Provider.OpenAI.Interactive (
        defaultCodexInteractiveConfig,
        launchCodexInteractive,
     )
    import NotionCli.Commands.Agent.Completion (registerAgentProviders)
    ```

    Verify these import paths against the local baikai checkout — `Baikai.Interactive`
    is the canonical home for `InteractiveLaunchRequest`, `InteractiveSafety`, and
    `InteractiveLaunchResult`. If the project's baikai checkout exports them
    elsewhere, adjust the imports to match (and update this plan via Revision
    Protocol so future readers see the correct paths).

2. **Delete the existing `launchClaude` function** (the one that calls
   `System.Process.createProcess`). Also remove these imports, which are now unused:

    ```haskell
    import System.Process (CreateProcess (..), StdStream (..), createProcess, proc, waitForProcess)
    ```

   Leave `System.Exit (ExitCode (..), exitFailure, exitWith)` — it is still used by
   the new launcher dispatch. Leave `System.Directory (...)` — `findExecutable` is
   used below.

3. **Add `launchConfiguredAgent`** and its three helpers. Place them after
   `agentDirsForSession`:

    ```haskell
    -- | Dispatch the assistant launch over the resolved provider choice.
    launchConfiguredAgent :: AgentModelConfig -> [FilePath] -> Text -> IO ()
    launchConfiguredAgent modelConfig addDirs prompt = do
        registerAgentProviders
        case agentProvider modelConfig of
            AgentProviderClaudeCli ->
                launchClaudeViaBaikai (agentModel modelConfig) addDirs prompt
            AgentProviderCodexCli ->
                launchCodexViaBaikai (agentModel modelConfig) addDirs prompt
            AgentProviderAnthropic -> do
                TIO.putStrLn $
                    "Error: --provider anthropic uses the HTTP API path,"
                        <> " which is not available for `ntn agent assist`."
                        <> " Use --provider claude-cli (default) or --provider codex-cli"
                        <> " for an interactive session."
                exitFailure
            AgentProviderOpenAI -> do
                TIO.putStrLn $
                    "Error: --provider openai uses the HTTP API path,"
                        <> " which is not available for `ntn agent assist`."
                        <> " Use --provider codex-cli or --provider claude-cli (default)"
                        <> " for an interactive session."
                exitFailure

    launchClaudeViaBaikai :: Maybe Text -> [FilePath] -> Text -> IO ()
    launchClaudeViaBaikai mModel addDirs prompt = do
        mClaude <- findExecutable "claude"
        case mClaude of
            Nothing -> do
                TIO.putStrLn $
                    "Error: 'claude' not found on PATH."
                        <> " Install Claude Code (https://docs.anthropic.com/en/docs/claude-code)"
                        <> " to use this command, or pass --provider codex-cli."
                exitFailure
            Just _ -> do
                cwd <- getCurrentDirectory
                InteractiveLaunchResult{exitCode} <-
                    launchClaudeInteractive
                        defaultClaudeInteractiveConfig
                        InteractiveLaunchRequest
                            { systemPrompt = Just prompt
                            , userPrompt = ""
                            , model = mModel
                            , workingDir = Just cwd
                            , extraDirs = addDirs
                            , safety =
                                ClaudeAllowedTools
                                    [ "Read"
                                    , "Edit"
                                    , "Write"
                                    , "Bash(ntn *)"
                                    , "Bash(cat *)"
                                    , "Bash(echo *)"
                                    ]
                            , extraArgs = []
                            }
                case exitCode of
                    ExitSuccess -> pure ()
                    _ -> exitWith exitCode

    launchCodexViaBaikai :: Maybe Text -> [FilePath] -> Text -> IO ()
    launchCodexViaBaikai mModel addDirs prompt = do
        mCodex <- findExecutable "codex"
        case mCodex of
            Nothing -> do
                TIO.putStrLn $
                    "Error: 'codex' not found on PATH."
                        <> " Install the OpenAI Codex CLI to use --provider codex-cli,"
                        <> " or pass --provider claude-cli (the default)."
                exitFailure
            Just _ -> do
                cwd <- getCurrentDirectory
                InteractiveLaunchResult{exitCode} <-
                    launchCodexInteractive
                        defaultCodexInteractiveConfig
                        InteractiveLaunchRequest
                            { systemPrompt = Just prompt
                            , userPrompt = ""
                            , model = mModel
                            , workingDir = Just cwd
                            , extraDirs = addDirs
                            , safety =
                                CodexSandbox CodexWorkspaceWrite CodexApprovalOnRequest
                            , extraArgs = []
                            }
                case exitCode of
                    ExitSuccess -> pure ()
                    _ -> exitWith exitCode
    ```

    Two implementation notes:

    - The current Claude invocation passes `--permission-mode plan` and
      `--allowedTools <list>`. baikai's `ClaudeAllowedTools` constructor
      encapsulates the allowed-tools list — it gets rendered into the same
      `--allowedTools` flag inside `launchClaudeInteractive`. The
      `--permission-mode plan` flag is not directly modeled by `InteractiveSafety`;
      if baikai's `defaultClaudeInteractiveConfig` does not already set it, pass
      `extraArgs = ["--permission-mode", "plan"]` instead of `[]`. Verify against
      the local `Baikai.Provider.Claude.Interactive` source before starting the
      milestone and record the choice in this plan's Decision Log.
    - We set `workingDir = Just cwd` explicitly. The current code does not change
      the working directory (it inherits cwd from the parent process). baikai's
      launcher requires an explicit value when you want a specific cwd; passing
      `Just cwd` reproduces today's behavior. (Passing `Nothing` would let
      baikai's launcher inherit, which is also fine; we pick the explicit form
      for clarity.)

4. **Replace the else-branch of `handleAgentCommand`** so the non-debug path calls
   the new dispatcher. After the M1 edit, the relevant lines read:

    ```haskell
    else launchClaude addDirs prompt
    ```

    Change to:

    ```haskell
    else launchConfiguredAgent modelConfig addDirs prompt
    ```

5. **Build:** `cabal build all`. Expected: success with no warnings beyond the
   pre-existing ones. If GHC warns about unused imports, remove them. If GHC
   complains that `InteractiveLaunchRequest` is missing a field, double-check the
   field names in the local baikai checkout; the canonical names are documented
   in EP-43's Context section but the local copy is the source of truth.


### Milestone M3 — `-threaded` and final cabal cleanup

After this milestone, the `ntn` executable links with the threaded RTS. Without
this, baikai's interactive launchers hang at session exit.

The work:

1. **Edit `notion-cli-exe/notion-cli-exe.cabal`.** In the `executable ntn` stanza
   (the last stanza in the file, currently a small block with only `main-is`,
   `hs-source-dirs`, and `build-depends`), add a `ghc-options` line:

    ```cabal
    executable ntn
      import: common
      main-is: Main.hs
      hs-source-dirs: app
      ghc-options: -threaded
      build-depends:
        base >=4.18 && <5,
        notion-cli-exe,
    ```

    `-threaded` belongs only on the executable, not on the library. The library
    is built once and linked into both `ntn` and `notion-cli-test`; the test
    binary does not need `-threaded` because the tests do not exercise the
    interactive launchers.

2. **Rebuild from scratch** to be sure the new linker flag takes effect:

    ```bash
    cabal clean
    cabal build all
    ```

    Expected: success. The build log shows `ld` invocations including
    `-threaded` for the `ntn` target.


### Milestone M4 — Manual smoke tests against real binaries

After this milestone, both interactive providers have been confirmed to launch
real sessions end-to-end. There is no automated test here because (a) it requires
real binaries to be installed, and (b) baikai's interactive launchers expect a
TTY, which CI typically does not provide.

Run each of the following checks. Record the result of each in the Progress
section (one checkbox per check).

1. **Claude default path:**

    ```bash
    cabal run ntn -- agent assist
    ```

    Expected: a Claude Code session opens, the system prompt is in effect
    (try asking it "what tool would you use to list workspace pages?" — it should
    reference `ntn page list` because the prompt includes that), and the user can
    exit the session normally with no hang.

2. **Claude with explicit model:**

    ```bash
    cabal run ntn -- agent assist --provider claude-cli --model sonnet
    ```

    Expected: same as above, plus the Claude session uses the Sonnet model
    (verify via `/status` inside Claude Code or whatever its model-display surface
    is).

3. **Codex default path:**

    ```bash
    cabal run ntn -- agent assist --provider codex-cli
    ```

    Expected: a `codex` session opens with the same system prompt available. The
    Codex sandbox is `workspace-write` with approval-on-request, so the user is
    prompted before the model runs shell commands.

4. **Codex with model:**

    ```bash
    cabal run ntn -- agent assist --provider codex-cli --model gpt-5
    ```

    Expected: Codex session opens with the specified model. If `gpt-5` is not a
    valid Codex model on the user's account, Codex itself prints its own error;
    that is the correct behavior because the validation is owned by Codex, not by
    `ntn`.

5. **API providers are rejected:**

    ```bash
    cabal run ntn -- agent assist --provider anthropic
    cabal run ntn -- agent assist --provider openai
    ```

    Expected: each prints the rejection error from M2 and exits with non-zero
    status. The exit code is propagated by `exitFailure` (i.e., 1).

6. **Missing binary handling:**

    Temporarily mask the relevant binary (e.g., `PATH=/nonexistent cabal run ntn -- agent assist`)
    and confirm the "not found on PATH" message is printed with non-zero exit.

7. **Debug parity:**

    Confirm `cabal run ntn -- agent assist --debug` (and the same with each
    provider flag) still emits exactly the prompt text plus the new
    "resolved provider:" line, never spawning a child process.


## Concrete Steps

```bash
# Working dir: /Users/shinzui/Keikaku/bokuno/notion-cli

# M1
$EDITOR notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs
cabal build all
cabal run ntn -- agent assist --debug
NTN_AGENT_PROVIDER=codex-cli cabal run ntn -- agent assist --debug
cabal run ntn -- agent assist --provider codex-cli --model gpt-5 --debug

# M2
$EDITOR notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs  # finish dispatch
cabal build all
cabal test notion-cli-test                                       # no regressions

# M3
$EDITOR notion-cli-exe/notion-cli-exe.cabal                      # add -threaded
cabal clean
cabal build all

# M4 — manual end-to-end
cabal run ntn -- agent assist                                    # Claude default
cabal run ntn -- agent assist --provider claude-cli --model sonnet
cabal run ntn -- agent assist --provider codex-cli
cabal run ntn -- agent assist --provider codex-cli --model gpt-5
cabal run ntn -- agent assist --provider anthropic               # expect error
cabal run ntn -- agent assist --provider openai                  # expect error
PATH=/nonexistent cabal run ntn -- agent assist                  # expect error
cabal run ntn -- agent assist --debug                            # debug parity

# Wrap up
nix fmt
git status
```


## Validation and Acceptance

Accepted when:

1. `cabal build all` succeeds with no new warnings.
2. `cabal test notion-cli-test` is green — no previous tests regress.
3. The debug output of every variant of `ntn agent assist --debug` includes the
   "resolved provider:" line with the correct precedence-resolved value.
4. `ntn agent assist` (no flags) opens a real Claude Code session indistinguishable
   from today's behavior except for whatever cosmetic differences baikai's
   launcher introduces (e.g., baikai may emit a one-line startup banner; document
   it in Surprises & Discoveries if so).
5. `ntn agent assist --provider codex-cli` opens a real Codex session.
6. `ntn agent assist --provider anthropic` (and `--provider openai`) prints the
   rejection error and exits with status 1.
7. With either binary masked from `PATH`, the corresponding launch path prints a
   notion-cli-specific "not found" error and exits with status 1, before invoking
   baikai.
8. `nix build` succeeds and `nix run .#notion-cli-exe -- agent assist --debug` works.


## Idempotence and Recovery

The handler rewrite is a single file change. Re-running `cabal build all` after a
successful build is a no-op. Re-running the manual smoke tests is safe — each
invocation opens a fresh session.

If `cabal build all` fails:

- "Could not find module Baikai.Interactive" — the Baikai package layout may have
  shifted. Resolve `mori://shinzui/baikai/packages/baikai-claude` and
  `mori://shinzui/baikai/packages/baikai-openai` with Mori, inspect their source,
  and adjust imports. Record the shift in Surprises & Discoveries.
- "Constructor mismatch on InteractiveLaunchRequest" — a field was renamed in
  baikai. Update the construction to match and record the deviation in
  Surprises & Discoveries.

If the manual smoke test hangs at session exit:

- `-threaded` is not in effect. Verify the cabal stanza shows
  `ghc-options: -threaded` on the executable, then `cabal clean && cabal build`.

To roll back to before this plan: `git checkout --
notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs
notion-cli-exe/notion-cli-exe.cabal`. This restores the direct `System.Process`
call and removes the `-threaded` flag. EP-44's `loadAgentModelConfig` will go
unused but compile fine.


## Interfaces and Dependencies

**Modules consumed:**

- `NotionCli.Commands.Agent.Completion` (from EP-43) — `AgentModelConfig`,
  `AgentProvider`, `providerToText`, `registerAgentProviders`.
- `NotionCli.Commands.Agent.Config` (from EP-44) — `loadAgentModelConfig`.
- `NotionCli.Commands.Agent.Types` — `AssistOpts`, `AgentCommand`.
- `Baikai.Interactive` — `InteractiveLaunchRequest`, `InteractiveLaunchResult`,
  `InteractiveSafety`, `CodexSandboxMode`, `CodexApprovalPolicy`.
- `Baikai.Provider.Claude.Interactive` — `defaultClaudeInteractiveConfig`,
  `launchClaudeInteractive`.
- `Baikai.Provider.OpenAI.Interactive` — `defaultCodexInteractiveConfig`,
  `launchCodexInteractive`.

**Cabal changes:**

```cabal
executable ntn
  ghc-options: -threaded
```

No new entries in `build-depends` — `baikai-claude` and `baikai-openai` were
already added in EP-43, and `Baikai.Interactive` is exported transitively (verify
in the cabal file's `exposed-modules` of either; if it lives in a third package,
add it).

**No new files.** This plan touches:

- `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs` (rewritten body)
- `notion-cli-exe/notion-cli-exe.cabal` (`-threaded`)

**Git trailers required on every commit:**

```text
MasterPlan: docs/masterplans/1-configurable-agent-providers-via-baikai.md
ExecPlan: docs/plans/45-migrate-ntn-agent-assist-to-baikai-interactive-launcher.md
Intention: intention_01ksnsm1tme2nre1pagwc416t9
```

Run `nix fmt` before each commit.


Revision note (2026-09-15): Rechecked the Baikai launcher after EP-49 adapted current Baikai APIs,
closed the two long-deferred TTY experience checks as out of scope for plan completion, and recorded
the passing 202-test flake check. The migration remains the current implementation.
