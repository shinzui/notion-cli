# notion-cli

A command-line interface for interacting with Notion workspaces.

## Features

- **Page management** -- get, create, and update pages (including from Markdown)
- **Comments** -- list and create comments on pages
- **Aliases** -- assign short names to Notion resource IDs so you never have to copy UUIDs
- **Multi-workspace support** -- configure multiple workspaces and switch with `-w`
- **Command aliases** -- define custom command shortcuts in your config
- **Built-in help** -- `notion-cli help <topic>` for detailed guides

## Installation

```sh
nix build github:shinzui/notion-cli
./result/bin/notion-cli --help
```

Or run directly without installing:

```sh
nix run github:shinzui/notion-cli -- --help
```

## Setup

### 1. Create a Notion integration

Go to [notion.so/my-integrations](https://www.notion.so/my-integrations) and create an internal integration. Copy the token (starts with `ntn_`).

### 2. Configure notion-cli

Create `~/.config/notion-cli/config.kdl`:

```kdl
default-workspace "personal"

workspace "personal" {
    token "ntn_xxx"
}
```

You can define multiple workspaces:

```kdl
default-workspace "personal"

workspace "personal" {
    token "ntn_xxx"
}

workspace "work" {
    token "ntn_yyy"
}
```

Alternatively, set the `NOTION_TOKEN` environment variable.

### 3. Verify

```sh
notion-cli config show
```

This shows which config files were found, the active workspace, and where the token comes from.

## Usage

```
notion-cli [-w|--workspace NAME] COMMAND

Available commands:
  page       Manage Notion pages
  comment    Manage Notion comments
  alias      Manage aliases for Notion resource IDs
  config     Manage configuration
  help       Show help for commands and topics
```

### Pages

```sh
# Get a page
notion-cli page get 1234abcd-5678-efgh-ijkl-9012mnop3456

# Create a page under a parent
notion-cli page create --parent PARENT_ID --title "Meeting notes"

# Create a page from a Markdown file
notion-cli page create --parent PARENT_ID --title "Notes" --markdown notes.md
```

### Aliases

Aliases let you use short names instead of UUIDs. They are scoped per workspace.

```sh
# Create an alias from a known ID
notion-cli alias set weekly --page 1234abcd-5678-efgh-ijkl-9012mnop3456

# Or search by name -- no UUID needed
notion-cli alias set tasks --search "Team Tasks"

# Auto-derive the alias key from the resource title
notion-cli alias set --search "Weekly Planning"
# -> creates alias 'weekly-planning'

# Use aliases anywhere an ID is expected
notion-cli page get weekly
notion-cli page create --database tasks --title "New task"
notion-cli comment list weekly

# Manage aliases
notion-cli alias list
notion-cli alias rename old-name new-name
notion-cli alias export > aliases.json
notion-cli alias import aliases.json
```

### Comments

```sh
# List comments on a page
notion-cli comment list weekly

# Add a comment
notion-cli comment create weekly --body "Looks good!"
```

### Project config

Pin a workspace for a project by placing `.notion-cli.kdl` in the project root:

```kdl
workspace "work"
```

notion-cli walks up the directory tree to find this file, so it works from any subdirectory.

### Switching workspaces

```sh
# Use a specific workspace for one command
notion-cli -w work page get weekly
```

### Help topics

```sh
notion-cli help aliases
notion-cli help config
notion-cli help pages
notion-cli help command-aliases
```

## Development

Enter the development shell:

```sh
nix develop
```

This provides GHC 9.12.2, cabal-install, HLS, and pre-commit hooks.

Build and run during development:

```sh
cabal build
cabal run notion-cli -- page get weekly
```

Format code:

```sh
nix fmt
```

## License

MIT
