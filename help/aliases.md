ALIASES

  Aliases let you assign short, memorable names to Notion resource IDs
  (pages, databases, data sources, and views). Instead of copying UUIDs,
  you can refer to resources by alias in any command.

  Aliases are scoped per workspace, so the same alias name can point
  to different resources in different workspaces.

CREATING AN ALIAS

  With a known resource ID:

  notion-cli alias set KEY --page PAGE_ID
  notion-cli alias set KEY --database DATABASE_ID
  notion-cli alias set KEY --data-source DATA_SOURCE_ID
  notion-cli alias set KEY --view VIEW_ID

  Exactly one of --page, --database, --data-source, or --view must
  be provided.

  Add a description with -d or --description:

    notion-cli alias set tasks --database abc123 -d "Team tasks board"

  Setting an alias that already exists updates it.

CREATING AN ALIAS BY SEARCH

  You can search for a resource by name instead of providing a UUID:

    notion-cli alias set tasks --search "Team Tasks"

  If exactly one resource matches, the alias is created automatically.
  If multiple resources match, a numbered list is displayed:

    notion-cli alias set tasks --search "Tasks"
    Multiple matches for 'Tasks':

      1. Team Tasks Board  data-source  abc123def456...
      2. Personal Tasks    data-source  789012345678...

    Re-run with --pick N to select a result.

  To select from multiple results:

    notion-cli alias set tasks --search "Tasks" --pick 1

  When KEY is omitted, an alias key is auto-derived from the resource
  title by slugifying it (lowercasing and replacing spaces with hyphens):

    notion-cli alias set --search "Team Tasks Board"
    Alias 'team-tasks-board' set -> data-source abc123... (Team Tasks Board)

USING ALIASES

  Anywhere a page ID, database ID, or data source ID is accepted,
  you can use an alias instead:

    notion-cli page get weekly
    notion-cli page create --database tasks --title "New task"
    notion-cli comment list weekly

  Raw UUIDs continue to work as before. The CLI distinguishes aliases
  from UUIDs by format (UUIDs are 32 or 36 hex characters).

INTERACTIVE SELECTION WITH FZF

  If fzf is installed (https://github.com/junegunn/fzf), you can omit
  the resource ID argument entirely. An interactive picker appears
  showing aliases of the relevant type:

    notion-cli page get            # picks from page aliases
    notion-cli database get        # picks from database aliases
    notion-cli datasource query    # picks from data-source aliases
    notion-cli alias get           # picks from all aliases

  Type to fuzzy search, use arrow keys to navigate, and press Enter
  to select. Press Escape or Ctrl-C to cancel.

  Run 'notion-cli help fzf' for more details.

VIEWING ALIASES

  Show a single alias:

    notion-cli alias get KEY

  List all aliases for the current workspace:

    notion-cli alias list

REMOVING AN ALIAS

  notion-cli alias remove KEY

RENAMING AN ALIAS

  Rename an alias while preserving its resource binding and metadata:

    notion-cli alias rename OLD_KEY NEW_KEY

  The old key is removed and the new key is created atomically. The
  command fails if the old key does not exist or the new key is already
  taken.

EXPORTING AND IMPORTING ALIASES

  Export all aliases for the current workspace to JSON (default):

    notion-cli alias export > aliases.json

  Export in tab-separated format:

    notion-cli alias export --tsv > aliases.tsv

  Import aliases from a file:

    notion-cli alias import aliases.json

  Import from stdin:

    cat aliases.json | notion-cli alias import -

  Preview what would be imported without writing:

    notion-cli alias import aliases.json --dry-run

  Overwrite existing aliases instead of skipping them:

    notion-cli alias import aliases.json --overwrite

  The import format is auto-detected: JSON if the content starts with
  [, otherwise tab-separated.

WORKSPACE SCOPING

  Aliases are stored per workspace. Use the -w flag to manage aliases
  in a specific workspace:

    notion-cli -w work alias set tasks --database abc123
    notion-cli -w personal alias set tasks --database def456

  These are two separate aliases. When you run a command, the alias
  is resolved using the active workspace.

DATA DIRECTORY

  By default, the alias database is stored at:

    ~/.local/share/notion-cli/aliases.db

  You can override this per workspace or per project.

  In your user config (~/.config/notion-cli/config.kdl), add data-dir
  to a workspace:

    workspace "test" {
        token "ntn_xxx"
        data-dir "/tmp/notion-test"
    }

  In a project config (.notion-cli.kdl), add data-dir to use a
  project-local database:

    workspace "dev"
    data-dir ".notion-cli"

  Resolution priority:
    project config > workspace config > NOTION_CLI_DATA env > XDG default

  Relative paths are resolved against the config file's directory.

STATUS

  Use the status command to see which database is active and the
  current configuration:

    notion-cli alias status

  This shows config file paths, workspace, token source, data
  directory, database path, file size, and alias count.
