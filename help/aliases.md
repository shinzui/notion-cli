ALIASES

  Aliases let you assign short, memorable names to Notion resource IDs
  (pages, databases, and data sources). Instead of copying UUIDs, you
  can refer to resources by alias in any command.

  Aliases are scoped per workspace, so the same alias name can point
  to different resources in different workspaces.

CREATING AN ALIAS

  notion-cli alias set KEY --page PAGE_ID
  notion-cli alias set KEY --database DATABASE_ID
  notion-cli alias set KEY --data-source DATA_SOURCE_ID

  Exactly one of --page, --database, or --data-source must be provided.

  Add a description with -d or --description:

    notion-cli alias set tasks --database abc123 -d "Team tasks board"

  Setting an alias that already exists updates it.

USING ALIASES

  Anywhere a page ID, database ID, or data source ID is accepted,
  you can use an alias instead:

    notion-cli page get weekly
    notion-cli page create --database tasks --title "New task"
    notion-cli comment list weekly

  Raw UUIDs continue to work as before. The CLI distinguishes aliases
  from UUIDs by format (UUIDs are 32 or 36 hex characters).

VIEWING ALIASES

  Show a single alias:

    notion-cli alias get KEY

  List all aliases for the current workspace:

    notion-cli alias list

REMOVING AN ALIAS

  notion-cli alias remove KEY

WORKSPACE SCOPING

  Aliases are stored per workspace. Use the -w flag to manage aliases
  in a specific workspace:

    notion-cli -w work alias set tasks --database abc123
    notion-cli -w personal alias set tasks --database def456

  These are two separate aliases. When you run a command, the alias
  is resolved using the active workspace.

STORAGE

  Aliases are stored in a SQLite database at:

    ~/.local/share/notion-cli/aliases.db

  Override the location with the NOTION_CLI_DATA environment variable.
  Delete this file to reset all aliases.
