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

## Acceptance Smoke Tests

The following transcripts document the behavior contract for
`ntn agent assist`. Re-run them to verify a build behaves as intended.
Interactive paths (#7 and #8 below) require the real `claude` / `codex`
binary on `$PATH` and a TTY.

### 1. Default Claude path debug

```text
$ ntn agent assist --debug
resolved provider: claude-cli (model: <default>)

# Notion CLI Assistant
...
```

### 2. Codex via CLI flag debug

```text
$ ntn agent assist --provider codex-cli --debug
resolved provider: codex-cli (model: <default>)

# Notion CLI Assistant
...
```

### 3. Model via environment variable

```text
$ NTN_AGENT_MODEL=sonnet ntn agent assist --debug
resolved provider: claude-cli (model: sonnet)

# Notion CLI Assistant
...
```

### 4. Project `.ntn.kdl` overrides the user-level default

```text
$ mkdir -p /tmp/ntn-agent-smoketest && cd /tmp/ntn-agent-smoketest
$ printf 'agent { provider "codex-cli" }\n' > .ntn.kdl
$ ntn agent assist --debug
resolved provider: codex-cli (model: <default>)

# Notion CLI Assistant
...
```

### 5. Bogus provider produces a useful error

```text
$ ntn agent assist --provider llama --debug
Error: Unknown agent provider: llama. Accepted values are: claude-cli, codex-cli, anthropic, openai.
$ echo $?
1
```

### 6. `anthropic` rejection at the dispatch layer

```text
$ ntn agent assist --provider anthropic
Error: --provider anthropic uses the HTTP API path, which is not available for `ntn agent assist`. Use --provider claude-cli (default) or --provider codex-cli for an interactive session.
$ echo $?
1
```

### 7. Real Claude session (interactive — skip if `claude` is not installed)

```text
$ ntn agent assist
# interactive Claude Code session opens; exit normally with no hang
```

### 8. Real Codex session (interactive — skip if `codex` is not installed)

```text
$ ntn agent assist --provider codex-cli
# interactive Codex session opens; exit normally with no hang
```
