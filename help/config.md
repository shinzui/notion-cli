CONFIGURATION

  notion-cli uses a layered configuration system with KDL config files
  and environment variables.

CONFIG FILE LOCATIONS

  User config:     ~/.config/notion-cli/config.kdl
  Project config:  .notion-cli.kdl (searched up the directory tree)

  The user config path can be overridden with the NOTION_CLI_CONFIG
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

PROJECT CONFIG FORMAT

  A project config file overrides the default workspace for a directory
  tree:

    default-workspace "work"

  Place a .notion-cli.kdl file in your project root. notion-cli walks
  up from the current directory to find it. The field is optional — a
  project config may also contain only a "data-dir" setting.

  The legacy field name "workspace" is also accepted for backward
  compatibility.

RESOLUTION ORDER

  The active workspace is determined by checking, in order:

    1. --workspace / -w flag       (highest priority)
    2. .notion-cli.kdl file        (project config)
    3. default-workspace setting   (user config)
    4. "default"                   (fallback)

  The API token is looked up from the matching workspace in the user
  config. If the workspace is not found, notion-cli falls back to the
  NOTION_TOKEN environment variable.

ENVIRONMENT VARIABLES

  NOTION_TOKEN        API token (fallback when workspace not in config)
  NOTION_CLI_CONFIG   Override user config file path

VERIFYING YOUR SETUP

  Run "notion-cli config show" to see the resolved configuration,
  including which config files were found, available workspaces,
  the active workspace, and where the token comes from.
