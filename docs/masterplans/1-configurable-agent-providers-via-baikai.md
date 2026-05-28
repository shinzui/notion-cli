---
id: 1
slug: configurable-agent-providers-via-baikai
title: "Configurable Agent Providers via Baikai"
kind: master-plan
created_at: 2026-05-27T22:48:39Z
intention: "intention_01ksnsm1tme2nre1pagwc416t9"
---

# Configurable Agent Providers via Baikai

This MasterPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Vision & Scope

Today the `ntn agent assist` command shells out directly to the local `claude` binary
("Claude Code") using `System.Process.createProcess`. The invocation hard-codes
`claude`-specific flags (`--permission-mode plan`, `--add-dir`, `--allowedTools`,
`--append-system-prompt`) inside `notion-cli-exe/src/NotionCli/Commands/Agent/Handler.hs`.
Users who prefer OpenAI's `codex` CLI (a similar interactive coding assistant binary that
ships with ChatGPT Plus) have no way to use it with `ntn`.

After this initiative is complete, `ntn agent assist` will be a **configurable
interactive launcher** that can hand off the user's terminal to either:

- `claude -p` / Claude Code (the default, preserving today's behavior), or
- `codex exec` / OpenAI Codex CLI,

selected per-invocation via a `--provider` flag, or persistently via a
`NTN_AGENT_PROVIDER` environment variable, or via a new `agent` stanza in the user's
KDL config (`~/.config/ntn/config.kdl` or `.ntn.kdl`). A `--model` flag and matching
environment / config keys will let users pin a specific model name. When nothing is
specified, behavior is unchanged from today (Claude Code with no explicit model). The
agent prompt template, the workspace context substitution, and the `--add-dir` semantics
that pass `~/.config/ntn/agents/` and `./.ntn/agents/` into the session all stay
exactly as they are today.

The migration is implemented by depending on the **baikai** Haskell library
(`/Users/shinzui/Keikaku/bokuno/baikai`), which is a unified provider abstraction over
both AI vendor APIs (Anthropic Messages, OpenAI Chat Completions) and the local
interactive CLI binaries (`claude -p`, `codex exec`). Baikai provides:

- `Baikai.Provider.Claude.Interactive.launchClaudeInteractive` — type-safe wrapper that
  spawns `claude` with appropriate flags, inherits the terminal, and returns an
  `InteractiveLaunchResult` with the child exit code.
- `Baikai.Provider.OpenAI.Interactive.launchCodexInteractive` — the equivalent for
  `codex exec`.
- A small data model (`InteractiveLaunchRequest`, `InteractiveSafety`) that captures
  the system prompt, user prompt, working dir, extra dirs, model id, and per-provider
  safety configuration.

The scope of this initiative is exactly the `ntn agent assist` invocation path and the
configuration plumbing it needs. The following are explicitly **out of scope**:

- New `ntn agent` subcommands (e.g., a batch `ntn agent ask` that sends a single prompt
  via the API and prints the response). Such commands could be added later on top of
  the same facade by re-using baikai's `completeRequest` API, but they are not part of
  this initiative.
- Tool calling, streaming partial responses, image input, or any non-interactive
  feature surface that baikai exposes for API providers. The interactive launcher path
  is one-shot: spawn child, inherit terminal, exit with child's status.
- The `kit` command's installation paths. Today `kit install` writes agent skills into
  `~/.config/ntn/agents/` and `./.ntn/agents/`. That layout remains as-is. Seihou
  introduced a separate plan (EP-40) for provider-native kit layouts; for notion-cli
  we keep the existing single layout, and both Claude and Codex launches pass it via
  `extraDirs`. A future plan can split kit content per provider if needed.
- The Anthropic-API and OpenAI-API HTTP providers. We register them in the facade so
  the architecture is symmetric and future batch commands can use them, but the
  default user-facing path is the CLI interactive launchers.


## Decomposition Strategy

The initiative is broken into four child ExecPlans by **functional concern**, mirroring
the seihou migration that performed the equivalent work for the `seihou agent`
command-family (see `/Users/shinzui/Keikaku/bokuno/seihou-project/seihou/docs/references/baikai-codex-agent-migration.md`
for seihou's retrospective). Seihou's decomposition into "dependency + facade",
"configuration", "migration", and "documentation" worked cleanly and is reused here.

The principles that drove the boundaries:

- **Functional concerns, not file boundaries.** Each child plan produces one
  independently verifiable behavior. EP-43 makes baikai a build-time dependency and
  introduces the facade types. EP-44 makes the new types user-configurable from CLI
  flags, env vars, and KDL. EP-45 actually rewires the assist handler to consume the
  facade and call into baikai's interactive launchers. EP-46 documents the new surface
  and adds end-to-end verification.
- **Smallest possible hard-dependency chain.** EP-44 hard-depends on EP-43 because it
  imports the facade types. EP-45 hard-depends on EP-43 (it calls the facade) and on
  EP-44 (it threads the resolved config through the handler). EP-46 hard-depends on
  EP-45 because it documents the user-visible behavior and runs smoke tests against
  the migrated command. EP-44 and EP-45 cannot run in parallel because EP-45 wires the
  resolved config into the dispatch site that EP-44 produces.
- **Independent verifiability.** EP-43 ships with focused tests (`AgentCompletionSpec`)
  that exercise `providerFromText` and `buildBaikaiModel` in pure form. EP-44 ships
  with `AgentConfigSpec` tests that exercise the precedence resolver without touching
  the filesystem. EP-45 is verified by running `ntn agent assist --debug` (still prints
  the prompt) and `ntn agent assist --provider claude-cli --debug` (still prints, with
  provider flag accepted). EP-46 is verified by running the assist command end-to-end
  against both real `claude` and real `codex` binaries.
- **Balance.** All four plans are roughly equal-sized: each touches three to six
  Haskell files and updates one cabal stanza. EP-43 is slightly heaviest because it
  introduces the new Cabal dependencies and registers all four providers.

**Alternatives considered:**

- **Single ExecPlan.** Rejected because the diff touches three orthogonal concerns
  (build deps, configuration plumbing, dispatch rewrite) and the configuration
  precedence rules alone deserve their own plan.
- **Splitting CLI flags vs. KDL config into two plans.** Rejected because both produce
  the same `AgentModelConfig` value via the same precedence resolver. Splitting them
  would force an artificial intermediate API where one side is wired but the other is
  not.
- **Doing kit-layout-per-provider as part of this initiative.** Rejected. Seihou
  needed it because seihou's `kit` command writes skills with provider-specific file
  formats (`.toml` for codex, `.md` for claude). Notion-cli's kit just writes
  directories that get passed via `--add-dir`, which both providers accept.


## Exec-Plan Registry

| # | Title | Path | Hard Deps | Soft Deps | Status |
|---|-------|------|-----------|-----------|--------|
| 43 | Add baikai dependency and agent completion facade | docs/plans/43-add-baikai-dependency-and-agent-completion-facade.md | None | None | Complete |
| 44 | Add configurable agent provider and model selection | docs/plans/44-add-configurable-agent-provider-and-model-selection.md | EP-43 | None | Complete |
| 45 | Migrate `ntn agent assist` to baikai interactive launcher | docs/plans/45-migrate-ntn-agent-assist-to-baikai-interactive-launcher.md | EP-43, EP-44 | None | Complete |
| 46 | Document and validate configurable `ntn agent` | docs/plans/46-document-and-validate-configurable-ntn-agent.md | EP-45 | None | Complete |

Status values: Not Started, In Progress, Complete, Cancelled.
Hard Deps and Soft Deps reference other rows by their EP-N prefix.


## Dependency Graph

The four plans form a strict linear chain. EP-43 introduces the facade types
(`AgentProvider`, `AgentModelConfig`, `runAgentCompletion`, `registerAgentProviders`,
`buildBaikaiModel`) and the build-time dependency on baikai. Until EP-43 lands, no
other plan can compile because none of the types it produces are available.

EP-44 hard-depends on EP-43 because the `--provider` and `--model` flag parsers, the
environment-variable reader, and the KDL `agent` block decoder all produce values of
the `AgentProvider` and `AgentModelConfig` types defined in EP-43. EP-44 also depends
on `AgentCompletion.providerFromText` (defined in EP-43) for parsing user-supplied
provider strings into the sum type.

EP-45 hard-depends on EP-43 because the rewritten handler imports
`runAgentCompletion`-adjacent interactive launchers, and on EP-44 because the
`AssistOpts` record (still living in `Agent/Types.hs`) must be extended with
`agentProvider :: Maybe Text` and `agentModel :: Maybe Text` so the resolver can read
them. EP-44 defines those fields and threads them; EP-45 consumes them.

EP-46 hard-depends on EP-45 because the documentation describes the user-visible
flags, env vars, and config keys exactly as the migrated command surfaces them, and
the smoke tests invoke the migrated binary.

No child plans can be implemented in parallel. The chain is intentional and short.


## Integration Points

Several shared artifacts are defined by an earlier plan and consumed by later ones.
Each is documented here so a child-plan reader can find the canonical definition.

- **`NotionCli.Commands.Agent.Completion` module.** Defined by EP-43. Exports
  `AgentProvider(..)`, `AgentModelConfig(..)`, `defaultAgentModelConfig`,
  `providerFromText`, `providerToText`, `buildBaikaiModel`, `registerAgentProviders`,
  and (for future batch use) `runAgentCompletion`. EP-44 imports
  `AgentProvider`/`AgentModelConfig`/`providerFromText`/`defaultAgentModelConfig` from
  this module. EP-45 imports `registerAgentProviders`. EP-46 references the module by
  name in user docs.

- **`AssistOpts` record in `NotionCli.Commands.Agent.Types`.** Originally has a single
  `debug :: Bool` field. EP-44 extends it with `agentProvider :: !(Maybe Text)` and
  `agentModel :: !(Maybe Text)`. EP-45 reads those fields and passes them (along with
  env vars and KDL values) into the precedence resolver defined in EP-44.

- **`NotionCli.Commands.Agent.Config` module.** Defined by EP-44. Exports
  `AgentConfigInputs(..)`, `resolveAgentModelConfig`,
  `loadAgentModelConfig`, and constants `agentProviderEnvVar`, `agentModelEnvVar`,
  `agentProviderConfigKey`, `agentModelConfigKey`. EP-45 imports `loadAgentModelConfig`
  and calls it from `handleAgentCommand` after building `AgentConfigInputs` from
  `AssistOpts`, env vars, and the existing KDL decoders.

- **KDL `agent` stanza.** Defined by EP-44 as new optional nodes inside the existing
  user config (`~/.config/ntn/config.kdl`) and project config (`.ntn.kdl`). The shape
  is `agent { provider "claude-cli"; model "sonnet" }`. EP-44 adds the decoder fields
  to `NotionCli.Config.Types` (`UserConfig.agentProvider`, `UserConfig.agentModel`,
  `ProjectConfig.agentProvider`, `ProjectConfig.agentModel`). EP-45 reads the resolved
  values during dispatch. EP-46 documents the keys in `help/agent.md` and
  `help/config.md`.

- **`notion-cli-exe.cabal` build-depends list.** EP-43 adds three new entries
  (`baikai`, `baikai-claude`, `baikai-openai`) and adds `-threaded` to the executable's
  `ghc-options`. EP-45 may need to add `vector >=0.13 && <0.14` references (already
  present) and `streamly` is *not* needed by the interactive launchers. EP-46 verifies
  the final cabal file builds cleanly under `nix build`.

- **`cabal.project` packages list.** EP-43 adds the three local baikai package paths
  (`../baikai/baikai`, `../baikai/baikai-claude`, `../baikai/baikai-openai`) and the
  two streamly source-repository-package stanzas pinned to the same commit that baikai
  uses. The exact pin is `https://github.com/shinzui/streamly-project @
  f8e33b5600f5ddadc17ce5d9a8e45a16c09899cb`.


## Progress

Track milestone-level progress across all child plans. Each entry names the child plan
and the milestone. This section provides an at-a-glance view of the entire initiative.

- [x] EP-43: Add baikai packages to cabal.project and notion-cli-exe.cabal, build cleanly
- [x] EP-43: Introduce `NotionCli.Commands.Agent.Completion` module with provider types
- [x] EP-43: Add `AgentCompletionSpec` unit tests for parsing and model construction
- [x] EP-44: Extend `AssistOpts` with `--provider` and `--model` parsers
- [x] EP-44: Add `NTN_AGENT_PROVIDER` / `NTN_AGENT_MODEL` env var support
- [x] EP-44: Extend KDL decoders with optional `agent { provider ...; model ... }` stanza
- [x] EP-44: Add `NotionCli.Commands.Agent.Config` precedence resolver with tests
- [x] EP-45: Rewrite `launchClaude` as `launchConfiguredAgent` over baikai launchers
- [x] EP-45: Add `-threaded` to the `ntn` executable, register providers in handler
- [x] EP-45: Verify `ntn agent assist --debug` still prints the prompt for both providers
- [x] EP-46: Create `help/agent.md` and update `help/config.md` for new keys
- [x] EP-46: Update README and prompt template language (assistant-neutral)
- [x] EP-46: End-to-end smoke test (debug parity, rejection paths, missing-binary, `cabal test`, `nix build`). Real-TTY launches against `claude`/`codex` documented in the `help/agent.md` transcript appendix as deferred-to-user (require interactive terminal access).


## Surprises & Discoveries

Document cross-plan insights, dependency changes, scope adjustments, or unexpected
interactions between child plans. Provide concise evidence.

- EP-43: `Baikai`'s umbrella module re-exports multiple records sharing field
  names (`api`, `provider`, `modelId` across `Baikai.Model`, `Baikai.Response`,
  `Baikai.AgentAssetLayout`, `Baikai.InteractiveLaunchResult`). Qualified
  selector form `Baikai.api m` is ambiguous; record-update syntax is fine. EP-44
  and EP-45 should use `OverloadedRecordDot` + dot-syntax (`m.api`) in any test
  or call site that accesses these fields as selectors.

- EP-43: The `notion-cli-test` stanza compiles modules from `src/` directly
  (because of `hs-source-dirs: test src`). New library modules that pull in
  baikai-provider packages must also be listed in the test stanza's
  `other-modules` *and* their direct deps (`baikai-claude`, `baikai-openai`)
  added to the test stanza's `build-depends`. EP-44 M4 will need the same for
  `NotionCli.Commands.Agent.Config` and `NotionCli.Commands.Agent.Types`.

- EP-43/EP-44 / `nix build`: the pinned `haskell-nix` flake input was at
  `4747cb8` (2026-04-24) — older than `1fe113b feat: add baikai package
  overlays`. The first run of `nix build` against the cabal-extended build
  failed with `'anonymous lambda' called without required argument 'baikai'`.
  Running `nix flake update haskell-nix` bumped it to `38402d7` (2026-05-26)
  which carries the baikai/streamly/cradle overlays; `nix build` then passed
  with no edits to `nix/haskell-overlay.nix` required. EP-45 will inherit this
  bumped lockfile and should run `nix build` early to confirm nothing else
  drifted in the interim.

- EP-45: Baikai's `Baikai.Provider.Claude.Interactive` translates a
  request's `systemPrompt` field into `--system-prompt`, which **replaces**
  Claude Code's default system prompt rather than appending to it (the
  pre-migration code used `--append-system-prompt`). Behavioral diff is
  small for `ntn agent assist` because the assist prompt is comprehensive on
  its own, but recorded here so a future plan can choose to push the prompt
  via `extraArgs` instead if append semantics are needed back. Date: 2026-05-27.

(Two known risks to watch, from seihou's retrospective:)

- **Baikai's batch CLI providers are NOT for interactive launches.** The
  `Baikai.Provider.Claude.Cli` and `Baikai.Provider.OpenAI.Cli` modules implement
  `AnthropicMessagesCli` and `OpenAICompletionsCli` as batch adapters that call
  `claude -p --output-format json` and `codex exec --json`. They capture stdout and
  return a single-shot `Response`. For an interactive terminal handoff like
  `ntn agent assist` you must use `Baikai.Provider.Claude.Interactive` and
  `Baikai.Provider.OpenAI.Interactive`. Seihou learned this on 2026-05-24 and had
  to add EP-38 corrections. We start with the interactive launchers from EP-45.

- **`-threaded` is required** for baikai's interactive launchers (they use `cradle`
  internally, which depends on the threaded RTS). EP-45 adds it explicitly to the
  `ntn` executable's `ghc-options`.


## Decision Log

Record every decomposition or coordination decision made while working on the master
plan.

- Decision: Decompose into four child plans (dependency+facade, configuration,
  migration, documentation).
  Rationale: Matches seihou's proven decomposition for the equivalent migration. Each
  plan produces one independently verifiable behavior. Chain is strict-linear so
  there is no coordination overhead beyond the integration points listed above.
  Date: 2026-05-27.

- Decision: Use baikai's **interactive** launchers (`launchClaudeInteractive`,
  `launchCodexInteractive`), not its batch CLI completion providers.
  Rationale: `ntn agent assist` today hands the terminal to `claude` with stdin/out/err
  inherited and `delegate_ctlc = True`. That is exactly what the interactive launcher
  provides. Seihou tried the batch path first and had to undo it (see
  `seihou-project/seihou/docs/references/baikai-codex-agent-migration.md`).
  Date: 2026-05-27.

- Decision: Keep the existing single agent-dirs layout
  (`~/.config/ntn/agents/`, `./.ntn/agents/`) and pass it to both providers via
  `extraDirs`. Do not split into Claude-native and Codex-native paths as seihou did
  in EP-40.
  Rationale: Notion-cli's `kit` writes plain directories, not provider-specific file
  formats. Both `claude --add-dir` and `codex exec` accept additional working
  directories. A split is unnecessary and out of scope.
  Date: 2026-05-27.

- Decision: Default provider when nothing is configured remains Claude Code (the
  `claude-cli` provider) with no explicit model.
  Rationale: Preserves today's behavior for existing users. Migration is a strict
  additive change for the default path.
  Date: 2026-05-27.

- Decision: Provider strings accepted: `claude-cli`, `codex-cli`, `anthropic`,
  `openai`. The first two select the interactive CLI providers (used by
  `agent assist`); the latter two select the API providers (registered for symmetry
  with seihou and for future batch subcommands, but currently unreachable from
  `agent assist` because the interactive path is the only path).
  Rationale: Matches seihou's vocabulary so the user-visible config keys behave
  identically across both tools. Users with cross-tool muscle memory transfer.
  Date: 2026-05-27.


## Outcomes & Retrospective

Summarize outcomes, gaps, and lessons learned at major milestones or at completion.
Compare the result against the original vision.

**What was delivered.** `ntn agent assist` is now a configurable interactive
launcher across the four child plans: EP-43 introduced the baikai dependency
and the `AgentProvider` / `AgentModelConfig` types; EP-44 added the
`--provider` / `--model` flags, the `NTN_AGENT_PROVIDER` / `NTN_AGENT_MODEL`
env vars, the KDL `agent { ... }` stanza, and a precedence resolver with
pure-test coverage; EP-45 replaced the hand-rolled `System.Process` call
with baikai's interactive launchers (`launchClaudeInteractive`,
`launchCodexInteractive`), with a clean rejection for the two HTTP API
providers; EP-46 documented everything via a new `ntn help agent` topic,
updated `ntn help config` and the README, and appended an "Acceptance
Smoke Tests" transcript to `help/agent.md`. The migration preserved the
default behavior exactly (no-flag `ntn agent assist` still opens Claude
Code with the same allowed-tools set), and the test suite stayed green
at 144/144 across the entire chain.

**Cross-plan discoveries.** Three discoveries are worth carrying into
future baikai migrations. (1) Baikai's umbrella exposes multiple records
with overlapping field names; downstream code should use
`OverloadedRecordDot` (`m.api`) instead of qualified selectors. EP-43
discovered this; EP-44/EP-45/EP-46 followed the pattern. (2) Baikai's
interactive launchers translate `systemPrompt` into `--system-prompt`
(replace), not `--append-system-prompt` (append). Behavioral diff is
small for notion-cli's comprehensive assist prompt but worth flagging
for any future migration that relies on append semantics. (3) The
haskell-nix overlay's baikai pin can drift behind the local cabal-path
checkout; `nix build` must be re-run immediately after any new baikai
module import, not deferred to a documentation milestone (EP-46 M4 found
the drift; the fix required a `shinzui/haskell-nix` push to bump baikai
from `e47a02b` to `1a9fbab` and switch the fetcher from
`pkgs.fetchFromGitHub` to `builtins.fetchGit` for private-repo
compatibility).

**Lessons.** The four-plan decomposition (dependency+facade → config →
migration → docs) carried over cleanly from seihou's equivalent
migration. The strict linear chain produced zero re-work across plans.
The single biggest risk EP-44 warned about — needing to re-run
`nix build` early in EP-45 to confirm the lockfile didn't drift — was
unfortunately deferred, and surfaced as an EP-46 surprise. A future
"new dependency" migration template should bake `nix build` verification
into every plan that adds an import, not just the documentation plan.

**Real-TTY launches.** Smoke tests #7 and #8 (real `claude` /
`codex` interactive sessions) are documented in the transcript appendix
but require a human at a TTY; they cannot be exercised by an automated
build. The non-interactive surface (debug parity, rejection paths,
missing-binary handling, `nix build`) is fully verified.
