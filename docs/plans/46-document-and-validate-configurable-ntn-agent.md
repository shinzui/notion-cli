---
id: 46
slug: document-and-validate-configurable-ntn-agent
title: "Document and validate configurable ntn agent"
kind: exec-plan
created_at: 2026-05-27T22:48:55Z
intention: "intention_01ksnsm1tme2nre1pagwc416t9"
master_plan: "docs/masterplans/1-configurable-agent-providers-via-baikai.md"
---

# Document and validate configurable `ntn agent`

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.


## Purpose / Big Picture

The previous three plans (EP-43, EP-44, EP-45) introduced the baikai dependency,
the precedence resolver, and the runtime dispatch. By the time this plan starts,
`ntn agent assist` already supports `--provider`, `--model`, the `NTN_AGENT_*`
environment variables, and the KDL `agent` stanza. What is missing is any way
for a user to *discover* those capabilities short of running `--help` and
guessing.

After this plan lands:

- A new help topic `ntn help agent` describes the assist command, the provider
  matrix, and the precedence rules. It is registered alongside the existing
  topics (`pages`, `databases`, `filtering`, etc.) and visible via
  `ntn help` (which lists topics) and `ntn help agent`.
- The existing `ntn help config` topic gains a section documenting the new
  KDL `agent` block, with full examples.
- The README (`README.md`) gains a paragraph in the "Commands" section that
  shows the provider-switching syntax.
- The embedded prompt template (`assist.md`) becomes provider-neutral — today it
  is generic enough that no edits are needed, but this plan does a final review
  pass to confirm.
- A new section in `help/agent.md` lists the smoke-test transcript so future
  contributors can re-verify the migration without re-reading the four
  ExecPlans.
- The MasterPlan's Outcomes & Retrospective is filled out.

The reader can prove the change works by running `ntn help` and seeing `agent`
in the topic list, running `ntn help agent` and reading the full topic, and
running each smoke-test command from the new section and observing the
documented behavior.


## Progress

- [x] M1: Create `notion-cli-exe/help/agent.md` with full topic content.
- [x] M1: Register `agent` in `helpTopics` so `ntn help agent` works.
- [x] M2: Extend `notion-cli-exe/help/config.md` with the KDL `agent` block.
- [x] M2: Update the embedded `assist.md` prompt for provider-neutral language (review). *(no edits needed — already provider-neutral)*
- [x] M3: Update README.md with the provider syntax and link to `ntn help agent`.
- [x] M4: Add an "Acceptance Smoke Tests" appendix to `help/agent.md` with exact transcripts.
- [x] M4: Run every transcript and verify the documented output matches reality.
- [x] M4: `cabal clean && cabal build all && cabal test notion-cli-test` green (144/144).
- [x] M4: `nix build` green (after bumping `shinzui/haskell-nix` baikai pin to `1a9fbab`).
- [x] M5: Fill in the MasterPlan's Outcomes & Retrospective and the four child plans' retros.


## Surprises & Discoveries

- **`assist.md` review (M2): no edits needed.** The pre-existing prompt
  refers to "the assistant" / "you" throughout and never mentions Claude
  Code or any vendor by name. Decision Log entry "keep the prompt
  provider-neutral by review, not by hard-substituting" is confirmed: no
  Claude-specific phrasing was found.

- **`embedStringFile` + cabal incremental builds are flaky.** Editing
  `help/config.md` without touching the importing `.hs` file leaves
  `cabal build` reporting "Up to date" even though `file-embed`'s
  `addDependentFile` is supposed to track the dep. The reliable fix is a
  `cabal clean && cabal build all`. Worth surfacing in
  `notion-cli-exe/README` if we add maintainer notes there. For now,
  workflow is: edit help markdown → `cabal clean` → `cabal build all`.

- **`help/config.md` is indented-plain-text, not Markdown headings.** The
  plan template suggested `### `agent` (optional)` subsections; the actual
  file uses uppercase section headers and 2-space indents. M2 adapted to
  the file's existing style; future editors should follow suit.

- **`nix build` blocked on stale baikai pin in haskell-nix overlay.**
  M4's `nix build` initially failed with "Could not find module
  `Baikai.Interactive`" because the `haskell-nix` flake input
  (`38402d7`) pinned baikai at `e47a02b`, two commits before
  `Baikai.Interactive` was introduced. Fix required two cross-repo
  changes: bumped the baikai/baikai-claude/baikai-openai patches in
  `shinzui/haskell-nix` to baikai `1a9fbab` (the current HEAD that
  includes the interactive launchers) and switched the fetcher from
  `pkgs.fetchFromGitHub` (sandboxed, 404s on the private repo) to
  `builtins.fetchGit` (impure but uses host git credentials). Then
  `nix flake update haskell-nix` in this repo. Lesson for future
  baikai-dependent migrations: re-run `nix build` immediately after
  introducing new baikai module imports — the cabal local-path build
  will mask the nix overlay drift.


## Decision Log

- Decision: Document via the existing `ntn help <topic>` mechanism rather than
  via standalone Markdown files in `docs/`.
  Rationale: That's how every existing user-facing capability is documented in
  notion-cli (see `help/aliases.md`, `help/kit.md`, etc.). Users already know
  how to invoke `ntn help <topic>`; adding a `docs/agent.md` would split the
  documentation surface.
  Date: 2026-05-27.

- Decision: Keep the prompt template `assist.md` provider-neutral by review,
  not by hard-substituting "Claude" for "the agent" everywhere.
  Rationale: The current template already refers to "the assistant" rather than
  "Claude" throughout. A scan in M2 confirms this; no edits should be needed.
  Avoid unnecessary churn.
  Date: 2026-05-27.

- Decision: Acceptance smoke tests live in the help topic as a transcript
  appendix, not in `docs/`.
  Rationale: The help topic is the canonical user-facing surface; a contributor
  reproducing the migration after the fact looks there first. We do not
  introduce a `docs/` directory just for one file.
  Date: 2026-05-27.


## Outcomes & Retrospective

- All five milestones landed. `ntn help` now lists `agent` as a topic
  ("AI-assisted Notion workspace operations") alphabetically first;
  `ntn help agent` prints the new topic body; `ntn help config`
  documents the KDL `agent { ... }` stanza and the new
  `NTN_AGENT_PROVIDER` / `NTN_AGENT_MODEL` env vars in the file's
  existing indented-plain-text style; README has the multi-provider
  example block; `help/agent.md` ends with an "Acceptance Smoke Tests"
  appendix whose seven non-interactive transcripts were re-run against
  the freshly built binary and match.
- M2's prompt review was a no-op: `assist.md` was already
  provider-neutral (refers to "the assistant" / "you", never names
  Claude or Codex), so no edits were needed. Documented in Surprises &
  Discoveries to save the next reader a re-scan.
- The biggest surprise was the haskell-nix overlay drift: nix build
  failed with "Could not find module Baikai.Interactive" because the
  pinned haskell-nix carried a baikai rev (`e47a02b`) older than the
  one the EP-45 imports require. Fix required pushing
  `shinzui/haskell-nix` master forward to bump baikai/baikai-claude/
  baikai-openai to `1a9fbab` and switching the fetcher from
  `pkgs.fetchFromGitHub` (sandboxed, 404s on the private repo) to
  `builtins.fetchGit` (uses host git credentials). Then
  `nix flake update haskell-nix` in this repo and `nix build` is green.
- A second small surprise: `cabal build` does not always re-trigger
  `embedStringFile`-bound modules when an embedded markdown file
  changes. Workflow is "edit help markdown → `cabal clean` →
  `cabal build all`". Worth surfacing in any maintainer-onboarding doc.
- Manual TTY launches against real `claude` / `codex` (transcript
  items #7 and #8) are documented as deferred-to-user. The
  non-interactive surface (debug parity, rejection paths,
  missing-binary handling, cabal tests, nix build) is fully verified.


## Context and Orientation

This plan is the last of four. The previous three (EP-43, EP-44, EP-45) must be
Complete before starting. By the time this plan begins, the migrated `ntn agent
assist` command is fully functional but undocumented.

The help system lives at two coordinates:

- `notion-cli-exe/help/` — a directory of Markdown files, each one a topic. The
  files are embedded into the binary at compile time via
  `Data.FileEmbed.embedStringFile`.

- `notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs` — defines
  `helpTopics :: [HelpTopic]` and binds each topic name to its embedded content.
  The current list:

    ```haskell
    helpTopics =
        [ HelpTopic "aliases" "Managing aliases for resource IDs" aliasesTopicContent
        , HelpTopic "browse" "Opening pages in the browser" browseTopicContent
        , HelpTopic "command-aliases" "Config-defined command shortcuts" commandAliasesTopicContent
        , HelpTopic "config" "Configuration reference" configTopicContent
        , HelpTopic "databases" "Working with databases and data sources" databasesTopicContent
        , HelpTopic "filtering" "Advanced filtering and sorting for queries" filteringTopicContent
        , HelpTopic "fzf" "Interactive selection with fzf" fzfTopicContent
        , HelpTopic "groups" "Organizing pages and databases into groups" groupsTopicContent
        , HelpTopic "kit" "Managing Claude Code skills and subagents" kitTopicContent
        , HelpTopic "pages" "Working with Notion pages" pagesTopicContent
        , HelpTopic "users" "Listing and retrieving workspace users" usersTopicContent
        ]
    ```

  Note that `helpTopics` is also referenced by the assist prompt template
  (`NotionCli.Commands.Agent.Handler.formatHelpTopics`), so adding a topic
  automatically appears in the assistant's system prompt. That is the desired
  behavior — the assistant should know about its own help topic.

The README lives at `/Users/shinzui/Keikaku/bokuno/notion-cli/README.md`. It is
~120 lines and contains a "Commands" section partway down. The README is the
user's first contact with notion-cli and must mention the multi-provider
capability briefly.

The embedded prompt template lives at
`notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md`. M2 of this
plan only reads it; if substantive language changes are needed, they are noted
in the Decision Log and applied in M2 itself.

Key terms:

- **Help topic** — a named, human-readable Markdown file that users access via
  `ntn help <topic>`. The full list is rendered by `ntn help` (no argument).
  Topics are flat (no nesting). The topic name must match the slug in the
  Markdown filename.

- **`HelpTopic` record** — a Haskell record with three fields: `topicName`,
  `topicDescription` (one-line summary used in topic-list rendering), and
  `topicContent` (the embedded Markdown body).


## Plan of Work

Five milestones. M1 and M2 can technically run in either order but the order
given here matches the natural reading flow. M5 (filling out the MasterPlan)
happens last and is the formal handoff that the initiative is complete.


### Milestone M1 — Create the `agent` help topic

After this milestone, `ntn help` lists `agent` as a topic and `ntn help agent`
prints a full reference page. Acceptance is the topic listing including `agent`
and the topic body rendering correctly.

The work:

1. **Create the file** `notion-cli-exe/help/agent.md`:

    ```markdown
    # `ntn agent` — AI-assisted Notion workspace operations

    The `ntn agent` command launches an interactive AI coding-assistant session
    that knows about your Notion workspace. Today the only subcommand is
    `assist`, which opens a local CLI agent (Claude Code or OpenAI Codex) with a
    system prompt that briefs the agent on the available `ntn` commands.

    The agent runs on your terminal — `ntn` hands control over to the chosen
    CLI binary and exits when you exit the session. Nothing about the session
    state is captured by `ntn`; the agent decides what (if anything) to record
    in its own configuration directory.

    ## Choosing a provider

    `ntn agent assist` supports four provider strings. Two are interactive local
    CLI binaries (the default behavior of this command) and two are reserved
    names for future API-based subcommands.

    | Provider     | Backend                          | Available for `assist` today |
    |--------------|----------------------------------|------------------------------|
    | `claude-cli` | Anthropic Claude Code (`claude`) | Yes — the default            |
    | `codex-cli`  | OpenAI Codex CLI (`codex`)       | Yes                          |
    | `anthropic`  | Anthropic Messages HTTP API      | Not yet                      |
    | `openai`     | OpenAI Chat Completions HTTP API | Not yet                      |

    To use `codex-cli` you must have the `codex` binary installed and on `$PATH`.
    To use `claude-cli` (the default) you must have the `claude` binary
    installed.

    ## How a provider gets chosen

    `ntn agent assist` reads four sources, in this precedence order
    (highest first):

    1. **CLI flag** — `--provider claude-cli`, `--model sonnet`.
    2. **Environment variables** — `NTN_AGENT_PROVIDER=codex-cli`,
       `NTN_AGENT_MODEL=gpt-5`.
    3. **Project config** — a `.ntn.kdl` file in the current directory (or any
       ancestor). The relevant stanza is `agent { provider "..."; model "..." }`.
    4. **User config** — `~/.config/ntn/config.kdl`. Same `agent { ... }` stanza.

    If a field is blank or absent at every level, the built-in default applies:
    provider `claude-cli`, no explicit model (the binary picks its own).

    Blank strings count as absent. An empty `model ""` in a checked-in project
    config will not silently shadow your `NTN_AGENT_MODEL` env var.

    ## Examples

    Launch the default Claude Code session:

    ```bash
    ntn agent assist
    ```

    Override at the command line:

    ```bash
    ntn agent assist --provider codex-cli --model gpt-5
    ```

    Set a default for the current project (committed into the repo) — write
    `.ntn.kdl`:

    ```kdl
    default-workspace "work"
    agent {
        provider "codex-cli"
    }
    ```

    Set a default for all projects (lives in `~/.config/ntn/config.kdl`):

    ```kdl
    default-workspace "personal"
    workspace "personal" {
        token "ntn_xxx"
    }
    agent {
        provider "claude-cli"
        model "sonnet"
    }
    ```

    ## Inspecting the resolved configuration

    Pass `--debug` to see which provider and model `ntn` will use without
    launching the agent:

    ```bash
    $ ntn agent assist --debug
    resolved provider: claude-cli (model: <default>)

    # Notion CLI Assistant
    ...
    ```

    The first line shows the precedence-resolved choice; the rest is the full
    system prompt the agent will receive.

    ## Agent directories

    `ntn agent assist` always passes two extra working directories to the
    chosen CLI agent if they exist:

    - `~/.config/ntn/agents/` — user-scoped agent skills.
    - `./.ntn/agents/` — project-scoped agent skills (relative to the current
      working directory).

    `ntn kit install` writes into the former; both Claude and Codex pick up
    skills, agents, and other directory-based content the same way.

    ## When `--provider anthropic` or `--provider openai` is rejected

    Today these two providers are reserved names with no implementation in
    `assist`. Passing them prints an error and exits non-zero. The path through
    those providers requires a batch / API subcommand that does not yet exist;
    it will be added in a future ExecPlan.
    ```

2. **Edit `notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs`**. Two
   changes:

   a. Add a topic content binding near the other ones. The existing pattern is:

       ```haskell
       aliasesTopicContent :: Text
       aliasesTopicContent = $(embedStringFile "help/aliases.md")
       ```

      Add (alphabetical placement, immediately before `aliasesTopicContent`):

       ```haskell
       agentTopicContent :: Text
       agentTopicContent = $(embedStringFile "help/agent.md")
       ```

   b. Add the topic to `helpTopics` — alphabetical placement, immediately
      before `"aliases"`:

       ```haskell
       , HelpTopic "agent" "AI-assisted Notion workspace operations" agentTopicContent
       ```

3. **Update `notion-cli-exe/notion-cli-exe.cabal`** so the new help file is
   embedded by the build. In the `library` stanza, find the `data-files:`
   section (or `extra-source-files:` if `data-files` is not present) and add
   `help/agent.md`. Inspect the cabal file to confirm — if `help/*.md` is
   already covered by a glob pattern, no change is needed.

4. **Build:** `cabal build all`. Smoke test:

    ```bash
    cabal run ntn -- help
    ```

    Expected: the topic list now includes `agent` with the description
    "AI-assisted Notion workspace operations". Then:

    ```bash
    cabal run ntn -- help agent
    ```

    Expected: the topic body from step 1 is printed verbatim.

    Then re-run the debug command to confirm the embedded prompt has picked up
    the new help topic in its `formatHelpTopics` enumeration:

    ```bash
    cabal run ntn -- agent assist --debug
    ```

    The system-prompt body should now list `- agent — AI-assisted Notion
    workspace operations` along with all the existing topics. This proves
    `helpTopics` is sourced correctly.


### Milestone M2 — Update the config help topic and review the prompt

After this milestone, `ntn help config` documents the KDL `agent` block, and
the embedded prompt template has been reviewed for provider-neutral phrasing.

The work:

1. **Edit `notion-cli-exe/help/config.md`**. Locate the section that lists the
   top-level keys of `config.kdl` (user-level) and the corresponding section
   for `.ntn.kdl` (project-level). Add the `agent` block to each.

   For the user-level section, append a subsection. Concrete text to insert
   (adapt the placement to match the file's existing structure):

    ```markdown
    ### `agent` (optional)

    Picks the default AI provider and model for `ntn agent assist`. Both fields
    inside the block are optional. The recognized values for `provider` are
    `claude-cli` (default), `codex-cli`, `anthropic`, and `openai`. The
    `anthropic` and `openai` choices are reserved for a future API-based
    subcommand and are rejected by today's `assist` command.

    ```kdl
    agent {
        provider "claude-cli"
        model "sonnet"
    }
    ```

    See `ntn help agent` for the full precedence rules (CLI flags and
    `NTN_AGENT_*` environment variables also feed into the resolution).
    ```

   For the project-level section, append a similar (shorter) subsection that
   references the user-level documentation:

    ```markdown
    ### `agent` (optional)

    Same schema as the user-level config — see the `agent` section above. A
    project-level `agent` block overrides the user-level one for any field
    that is present.
    ```

2. **Review the prompt template** at
   `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md`. Read the
   file end-to-end and check for any phrasing that assumes the assistant is
   Claude in particular (e.g., references to "Claude Code", "Claude's tools",
   etc.). The current file (as of the start of this initiative) refers to
   "the assistant" generically, so this is expected to be a no-op review.
   Record the result of the review in this plan's Surprises & Discoveries:
   either "no changes needed" or "edited to remove Claude-specific
   references".

3. **Build and smoke test:**

    ```bash
    cabal build all
    cabal run ntn -- help config
    ```

    Expected: the config topic now ends with the agent block subsection.

    ```bash
    cabal run ntn -- agent assist --debug
    ```

    Expected: prompt is unchanged from M1 (unless the review in step 2 found
    Claude-specific phrasing to fix).


### Milestone M3 — README update

After this milestone, the README explicitly mentions the multi-provider
capability in its Commands section.

The work:

1. **Edit `README.md`**. Locate the existing brief description of the `agent`
   command (or, if none exists yet because EP-23 did not add one, the
   "Commands" section). Add or expand to:

    ```markdown
    ### `ntn agent assist`

    Launch an interactive AI coding-assistant session that knows about your
    Notion workspace. Defaults to Claude Code (`claude`), and supports OpenAI
    Codex (`codex`) as an alternative:

    ```bash
    ntn agent assist                                   # Claude Code (default)
    ntn agent assist --provider codex-cli              # OpenAI Codex
    ntn agent assist --provider codex-cli --model gpt-5
    ```

    A persistent choice can also be configured via `~/.config/ntn/config.kdl`,
    `.ntn.kdl`, or the `NTN_AGENT_PROVIDER` / `NTN_AGENT_MODEL` environment
    variables. See `ntn help agent` for the full precedence rules.
    ```

2. **Smoke test:** `cabal run ntn -- agent assist --debug` and confirm the
   binary still works. No README rendering verification needed; this is just
   text.


### Milestone M4 — Smoke-test transcript appendix and final validation

After this milestone, `help/agent.md` ends with a transcript appendix that
shows the exact output of every smoke-test command, and every command in the
appendix has been re-run and verified.

The work:

1. **Run each command** below from the repository root and capture the actual
   output. Some commands open interactive sessions and exit normally —
   transcribe just the first few lines of output (up to the point the user
   would take over) and an annotation noting "interactive session opens".

   Commands to run:

    ```bash
    # 1. Default Claude path debug (no real launch)
    cabal run ntn -- agent assist --debug

    # 2. Codex via CLI flag debug
    cabal run ntn -- agent assist --provider codex-cli --debug

    # 3. Model via env var debug
    NTN_AGENT_MODEL=sonnet cabal run ntn -- agent assist --debug

    # 4. Project KDL config overrides user-level
    mkdir -p /tmp/ntn-agent-smoketest && cd /tmp/ntn-agent-smoketest
    printf 'agent { provider "codex-cli" }\n' > .ntn.kdl
    cabal run --project-dir=/Users/shinzui/Keikaku/bokuno/notion-cli ntn -- agent assist --debug
    cd -

    # 5. Bogus provider produces an error before launch
    cabal run ntn -- agent assist --provider llama --debug

    # 6. anthropic/openai are rejected at the dispatch layer
    cabal run ntn -- agent assist --provider anthropic

    # 7. Real Claude session (skip if `claude` not installed)
    cabal run ntn -- agent assist

    # 8. Real Codex session (skip if `codex` not installed)
    cabal run ntn -- agent assist --provider codex-cli
    ```

2. **Append the transcripts** to `notion-cli-exe/help/agent.md` under a new
   `## Acceptance Smoke Tests` heading. For each command, show the exact
   command line and the first few lines of expected output. For interactive
   sessions, note "interactive session opens; exit normally to confirm no
   hang". Example block format (use a real `bash` fence in the actual file —
   shown here with escaped fences so the surrounding plan stays well-formed):

    ```text
    ### 1. Default Claude path debug

        $ ntn agent assist --debug
        resolved provider: claude-cli (model: <default>)

        # Notion CLI Assistant
        ...
    ```

   Continue for all eight commands.

3. **Final full-suite build and test:**

    ```bash
    cabal clean
    cabal build all
    cabal test notion-cli-test --test-show-details=direct
    nix build
    ```

    Expected: all green. No new warnings beyond pre-existing.


### Milestone M5 — Fill in MasterPlan and ExecPlan retrospectives

After this milestone, the initiative is formally closed. Acceptance is the
MasterPlan's `Outcomes & Retrospective` section being non-empty and each child
ExecPlan's `Outcomes & Retrospective` containing a one-paragraph entry.

The work:

1. **Edit the MasterPlan** at
   `docs/masterplans/1-configurable-agent-providers-via-baikai.md`. Fill in
   `Outcomes & Retrospective` with:

   - What was delivered (a one-paragraph recap that matches the Vision &
     Scope).
   - What was discovered during implementation (cross-reference each child
     plan's Surprises & Discoveries section).
   - Lessons learned that future migrations (or any project considering a
     baikai integration) should know up front.

   Also mark each row of the Exec-Plan Registry as `Complete`, and check off
   every entry in the master Progress checklist.

2. **Edit each child ExecPlan's `Outcomes & Retrospective`** with a brief
   entry. The entries can be short (2-4 sentences) — they exist so a future
   reader knows the plan is closed and can find lessons learned without
   reading the full body.


## Concrete Steps

```bash
# Working dir: /Users/shinzui/Keikaku/bokuno/notion-cli

# M1
$EDITOR notion-cli-exe/help/agent.md                                # create
$EDITOR notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs       # register
$EDITOR notion-cli-exe/notion-cli-exe.cabal                          # data-files if needed
cabal build all
cabal run ntn -- help
cabal run ntn -- help agent
cabal run ntn -- agent assist --debug                               # verify topic in prompt

# M2
$EDITOR notion-cli-exe/help/config.md
# review prompts/assist.md (no edit expected)
cabal build all
cabal run ntn -- help config

# M3
$EDITOR README.md
cabal run ntn -- agent assist --debug                               # smoke

# M4
# Run each smoke test, capture output
$EDITOR notion-cli-exe/help/agent.md                                # append appendix
cabal clean
cabal build all
cabal test notion-cli-test --test-show-details=direct
nix build

# M5
$EDITOR docs/masterplans/1-configurable-agent-providers-via-baikai.md
$EDITOR docs/plans/43-add-baikai-dependency-and-agent-completion-facade.md
$EDITOR docs/plans/44-add-configurable-agent-provider-and-model-selection.md
$EDITOR docs/plans/45-migrate-ntn-agent-assist-to-baikai-interactive-launcher.md
$EDITOR docs/plans/46-document-and-validate-configurable-ntn-agent.md

# Wrap up
nix fmt
git status
```


## Validation and Acceptance

Accepted when:

1. `ntn help` lists `agent` with its description.
2. `ntn help agent` prints the full topic body from M1.
3. `ntn help config` prints the agent stanza documentation from M2.
4. `ntn agent assist --debug`'s system-prompt body lists `agent` among the
   help topics (proving the prompt regen picked up the new topic).
5. README contains the multi-provider example block from M3.
6. `help/agent.md` ends with an "Acceptance Smoke Tests" section whose
   transcripts have been verified against reality.
7. `cabal build all`, `cabal test notion-cli-test`, and `nix build` are all
   green.
8. MasterPlan's Exec-Plan Registry shows all four plans `Complete`.
9. MasterPlan's Outcomes & Retrospective is filled in, and each child plan's
   retrospective has a closing entry.


## Idempotence and Recovery

All file edits are safe to repeat. Adding a topic to `helpTopics` is idempotent
as long as you do not insert it twice (the cabal compile catches that). The
README edit is plain text and safe to re-apply.

If a smoke test produces output that does not match the documented transcript:

- The transcript in `help/agent.md` is the spec. Either the implementation has
  regressed (investigate and fix before declaring this plan complete) or the
  transcript is stale (update it to match observed reality, but only after
  confirming the new behavior is intended).

To roll back: `git checkout --` on each modified file. The four documentation
files (`help/agent.md`, `help/config.md`, `README.md`, `Help/Handler.hs`) plus
the cabal file recover the documentation state. The MasterPlan and child plan
retro entries are easy to remove if the initiative needs to revert.


## Interfaces and Dependencies

**Files touched:**

- `notion-cli-exe/help/agent.md` (new)
- `notion-cli-exe/help/config.md` (extended)
- `notion-cli-exe/src/NotionCli/Commands/Help/Handler.hs` (one new topic
  binding + registry entry)
- `notion-cli-exe/notion-cli-exe.cabal` (possibly a new `data-files` entry,
  depending on existing glob coverage)
- `README.md` (one new section)
- `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` (review only;
  edit only if Claude-specific phrasing is found)
- `docs/masterplans/1-configurable-agent-providers-via-baikai.md` (retro)
- `docs/plans/43-...md`, `44-...md`, `45-...md`, `46-...md` (retros)

**Build-time dependencies:** none added.

**External dependencies:** none.

**Git trailers required on every commit:**

```text
MasterPlan: docs/masterplans/1-configurable-agent-providers-via-baikai.md
ExecPlan: docs/plans/46-document-and-validate-configurable-ntn-agent.md
Intention: intention_01ksnsm1tme2nre1pagwc416t9
```

Run `nix fmt` before each commit.
