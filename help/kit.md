# Kit — Manage Claude Code Skills and Subagents

The `kit` command installs, updates, and manages Claude Code skills and subagents
from the notion-kit repository. Installed content is automatically available in
`ntn agent assist` sessions.

## Commands

    ntn kit list                        List available skills and subagents
    ntn kit install <name>              Install to user scope (global)
    ntn kit install <name> --project    Install to project scope (local)
    ntn kit update                      Pull latest and re-install all
    ntn kit update <name>               Pull latest and re-install one
    ntn kit uninstall <name>            Remove from user scope
    ntn kit uninstall <name> --project  Remove from project scope
    ntn kit status                      Show installed items with scope

## Installation Scopes

**User scope** (default) installs to `~/.config/ntn/agents/`. Skills are available
across all projects.

**Project scope** (`--project`) installs to `.ntn/agents/` in the current directory.
Skills are scoped to that project and can be version-controlled.

## How It Works

On first use, `kit` clones the notion-kit repository to `~/.cache/ntn/kit/` using a
shallow clone. Subsequent operations pull the latest changes. If the network is
unavailable but the cache exists, commands continue with cached data.

Installed skills appear as slash commands in Claude Code sessions launched by
`ntn agent assist`. Subagents become available for the Agent tool.

## Cache Management

The cache at `~/.cache/ntn/kit/` is disposable. Delete it to force a fresh clone on
next use. Running `ntn kit update` pulls the latest changes and re-installs all
currently installed items.
