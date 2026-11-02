# ntn

A command-line interface for interacting with Notion workspaces.

## Features

- **Page management** -- get, create, update, and trash pages (including from Markdown)
- **Search and data sources** -- relevance search plus completeness-aware data-source queries
- **Comments** -- list page and inline discussions and create plain-text or inline-Markdown comments
- **Aliases** -- assign short names to Notion resource IDs so you never have to copy UUIDs
- **Multi-workspace support** -- configure multiple workspaces and switch with `-w`
- **Command aliases** -- define custom command shortcuts in your config
- **AI assistant** -- `ntn agent assist` launches Claude Code or OpenAI Codex with workspace context
- **Built-in help** -- `ntn help <topic>` for detailed guides

## Installation

```sh
nix build github:shinzui/notion-cli
./result/bin/ntn --help
```

Or run directly without installing:

```sh
nix run github:shinzui/notion-cli -- --help
```

## Setup

### 1. Obtain a Notion token

Use a Notion personal access token (PAT), or create an internal integration at
[notion.so/my-integrations](https://www.notion.so/my-integrations). Both use the same `token` setting.

### 2. Configure ntn

Create `~/.config/ntn/config.kdl`:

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

Alternatively, set `NOTION_TOKEN`. A matching workspace in the config takes precedence
over this environment variable. When replacing a token, keep the workspace name to retain
its aliases and cached names.

### 3. Verify

```sh
ntn config show
```

This shows which config files were found, the active workspace, and where the token comes from.
Use `ntn user me --json` to inspect the returned bot identity and its `owner` when supplied.
For a user owner, `owner.user.id` identifies the token owner; the bot name does not identify
the credential kind.

PATs may be unable to list users. Page/comment reads still work within their permissions;
display lookup falls back to cached names or UUIDs. For people properties, use known user
UUIDs when directory access is unavailable: email resolution fails before writes or uploads.
`user list` and `user cache refresh` still report the directory restriction.

To choose the visible author label for new comments, optionally configure:

```kdl
workspace "personal" {
    token "REDACTED"
    comment-display-as "user"
}
```

`ntn comment add PAGE "Looks good" --display-as integration` overrides that preference.
Choices are `user` and `integration`; leaving both unset preserves Notion’s default. This
applies to literal text, Markdown, stdin, block comments, and discussion replies. Comment
listing uses the server’s resolved author label; JSON retains both `display_name` (when
supplied) and the actual `created_by` ID. A display label does not override the server’s
`created_by` or assign page authorship.

## Usage

```
ntn [-w|--workspace NAME] COMMAND

Available commands:
  page       Manage Notion pages
  comment    Manage Notion comments
  alias      Manage aliases for Notion resource IDs
  agent      AI-assisted workspace operations
  config     Manage configuration
  help       Show help for commands and topics
```

### Pages

```sh
# Get a page
ntn page get 1234abcd-5678-efgh-ijkl-9012mnop3456

# Get page markdown; exit 3 if Notion truncated it or skipped blocks
ntn page get weekly --markdown --strict

# Markdown plus truncated and unknown_block_ids as JSON
ntn page get weekly --markdown --json | jq '.truncated'

# Create a page under a parent
ntn page create --parent PARENT_ID --title "Meeting notes"

# Move a page or database row to trash with terminal confirmation
ntn page delete mistaken-row

# Skip confirmation in scripts
ntn page delete mistaken-row --yes < /dev/null

# Create a page from a Markdown file
ntn page create --parent PARENT_ID --title "Notes" --markdown notes.md
```

### Markdown content

Page-create Markdown supports `<mention-user url="user://USER_UUID"/>` and
`<mention-page url="PAGE_URL_OR_UUID"/>` as real mentions. UUIDs may be compact or
hyphenated. Tags must be self-closing with exactly one quoted `url` attribute;
malformed tags remain literal. Wrapped paragraph lines join with spaces; a trailing
backslash or two spaces makes an explicit newline. Code remains literal.

Use `--markdown` for inline block or comment text:

```bash
ntn block add PAGE_ID --markdown '**bold** *italic* `code` [link](https://example.com)'
ntn block update BLOCK_ID --markdown '**Updated** with `code`'
ntn comment add PAGE_ID --markdown '**Approved** with `code`'
```

Block Markdown accepts one paragraph, including mention tags and line breaks, on
paragraph, heading, list-item, todo, toggle, quote and callout blocks. It rejects
headings, lists, tables and fences in the input, and rejects code, equation and media
block modes. Captions remain plain. Without the flag, text stays literal. Block
update replaces all text; use `page edit` for exact-match edits on shared pages.

### Aliases

Aliases let you use short names instead of UUIDs. They are scoped per workspace.

```sh
# Create an alias from a known ID
ntn alias set weekly --page 1234abcd-5678-efgh-ijkl-9012mnop3456

# Or search by name -- no UUID needed
ntn alias set tasks --search "Team Tasks"

# Auto-derive the alias key from the resource title
ntn alias set --search "Weekly Planning"
# -> creates alias 'weekly-planning'

# Use aliases anywhere an ID is expected
ntn page get weekly
ntn page create --database tasks --title "New task"
ntn comment list weekly

# Manage aliases
ntn alias list
ntn alias rename old-name new-name
ntn alias export > aliases.json
ntn alias import aliases.json
```

### Comments

```sh
# List page and nested inline discussions, grouped by discussion
ntn comment list weekly

# List only one block (no traversal)
ntn comment list weekly --block BLOCK_ID

# JSON includes parent and discussion_id for replying
ntn comment list weekly --json

# Add a comment
ntn comment add weekly "Looks good!"

# Use Notion's inline Markdown support
ntn comment add weekly --markdown "**Approved** with a [reference](https://example.com)"
```

Listing a page walks its blocks recursively, so large pages require additional requests.
Text headings identify each discussion and its page or block ID; JSON retains a flat
`comments` array. Child pages and databases are separate resources. A failed read stops
the command before it prints the collected comments.

### Search and data-source queries

```sh
# Search by relevance or last-edited time
ntn search "quarterly plan" --sort relevance

# Query every row, safely continuing past Notion's per-query result window
ntn datasource query tasks

# Ask for a bounded prefix with explicit sorting
ntn datasource query tasks --limit 20 --sort 'Due:asc'
```

Search and query output labels partial and future/unknown object shapes instead of dropping
them; JSON output preserves their available data. Unlimited data-source queries use the
client's all-row collector where possible. If an explicit sort or top-level OR prevents safe
windowing and Notion reports truncation, `ntn` exits with an incomplete-query error instead of
presenting a partial result as complete.

All API calls use a 60-second response-header timeout and retry rate limits and documented
transient service failures up to two times. API errors include Notion's typed error code and
request ID when available.

### AI assistant

Launch an interactive AI coding-assistant session that knows about your
Notion workspace. The default backend is Claude Code (`claude`); OpenAI
Codex (`codex`) is supported as an alternative.

```sh
ntn agent assist                                   # Claude Code (default)
ntn agent assist --provider codex-cli              # OpenAI Codex
ntn agent assist --provider codex-cli --model gpt-5
```

A persistent choice can be configured via `~/.config/ntn/config.kdl`,
`.ntn.kdl`, or the `NTN_AGENT_PROVIDER` / `NTN_AGENT_MODEL` environment
variables. See `ntn help agent` for the full precedence rules.

### Project config

Pin a workspace for a project by placing `.ntn.kdl` in the project root:

```kdl
workspace "work"
```

ntn walks up the directory tree to find this file, so it works from any subdirectory.

### Switching workspaces

```sh
# Use a specific workspace for one command
ntn -w work page get weekly
```

### Help topics

```sh
ntn help agent
ntn help aliases
ntn help config
ntn help pages
ntn help command-aliases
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
cabal run ntn -- page get weekly
```

Format code:

```sh
nix fmt
```

## License

MIT
