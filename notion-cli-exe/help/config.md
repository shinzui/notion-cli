CONFIGURATION

  ntn uses a layered configuration system with KDL config files
  and environment variables.

CONFIG FILE LOCATIONS

  User config:     ~/.config/ntn/config.kdl
  Project config:  .ntn.kdl (searched up the directory tree)

  The user config path can be overridden with the NTN_CONFIG
  environment variable.

USER CONFIG FORMAT

  The user config file defines workspaces and an optional default:

    default-workspace "personal"

    workspace "personal" {
        token "ntn_xxx"
    }

    workspace "work" {
        token "ntn_yyy"
        base-url "https://api.notion.com/v1"
    }

  Each workspace must have a "token" field. The "base-url" field is
  optional and defaults to https://api.notion.com/v1.

  The token may be a personal access token (PAT) or integration token.
  Keep the workspace name when replacing a token to retain its aliases.
  There is no separate PAT setting.

  An optional workspace preference chooses new comments' visible label:

    workspace "personal" {
        token "REDACTED"
        comment-display-as "user"
    }

  Accepted values are "user" and "integration". The comment-add flag
  --display-as overrides this preference, including for Markdown, stdin,
  block comments and discussion replies. When both are unset, ntn omits
  display_name and uses Notion's default. This label does not override
  created_by or assign page authorship. Returned comment JSON preserves
  created_by and any supplied display_name metadata.

  An optional "agent" block selects the default AI provider and model for
  "ntn agent assist":

    agent {
        provider "claude-cli"
        model "sonnet"
    }

  Both fields are optional. Accepted "provider" values are "claude-cli"
  (default), "codex-cli", "anthropic", and "openai". The "anthropic" and
  "openai" choices are reserved for a future API-based subcommand and are
  rejected by today's "assist" command. See "ntn help agent" for the full
  precedence rules — CLI flags and NTN_AGENT_PROVIDER / NTN_AGENT_MODEL
  environment variables override these defaults.

PROJECT CONFIG FORMAT

  A project config file overrides the default workspace for a directory
  tree:

    default-workspace "work"

  Place a .ntn.kdl file in your project root. ntn walks
  up from the current directory to find it. The field is optional — a
  project config may also contain only a "data-dir" setting.

  The legacy field name "workspace" is also accepted for backward
  compatibility.

  Project config may also contain an "agent" block with the same schema
  as the user-level config. A project-level "agent" block overrides the
  user-level one for any field that is present.

RESOLUTION ORDER

  The active workspace is determined by checking, in order:

    1. --workspace / -w flag       (highest priority)
    2. .ntn.kdl file        (project config)
    3. default-workspace setting   (user config)
    4. "default"                   (fallback)

  The API token is looked up from the matching workspace in the user
  config. If the workspace is not found, ntn falls back to the
  NOTION_TOKEN environment variable. A configured workspace token wins
  over NOTION_TOKEN. Environment-only fallback has no comment preference.

ENVIRONMENT VARIABLES

  NOTION_TOKEN          API token (fallback when workspace not in config)
  NTN_CONFIG            Override user config file path
  NTN_AGENT_PROVIDER    Default agent provider for "ntn agent assist"
  NTN_AGENT_MODEL       Default agent model for "ntn agent assist"

VERIFYING YOUR SETUP

  Run "ntn config show" to see the resolved configuration,
  including which config files were found, available workspaces,
  the active workspace, where the token comes from, and the effective
  comment display preference (or "Notion default (unset)").

  "ntn user me --json" shows the token bot and its owner when supplied.
  PATs may not list users; page/comment display can use cached names or
  UUIDs. People-property emails need the directory: use known user UUIDs
  when it is unavailable. "user list" and cache refresh still report
  directory restrictions.
