ALIASES

  Aliases let you assign short, memorable names to Notion resource IDs
  (pages, databases, data sources, and views). Instead of copying UUIDs,
  you can refer to resources by alias in any command.

  Aliases are scoped per workspace, so the same alias name can point
  to different resources in different workspaces.

CREATING AN ALIAS

  With a known resource ID:

  ntn alias set KEY --page PAGE_ID
  ntn alias set KEY --database DATABASE_ID
  ntn alias set KEY --data-source DATA_SOURCE_ID
  ntn alias set KEY --view VIEW_ID

  Exactly one of --page, --database, --data-source, or --view must
  be provided.

  Add a description with -d or --description:

    ntn alias set tasks --database abc123 -d "Team tasks board"

  Setting an alias that already exists updates it.

  Before writing the alias, `ntn alias set` calls Notion to confirm the
  resource actually exists. If the lookup fails (wrong ID, wrong type,
  unreachable API, bad token), the command prints an error and does NOT
  write anything to the alias database. The success message includes the
  resolved title so you can sanity-check you pasted the right ID.

  To skip the validation call (offline use, scripted setup, recovery):

    ntn alias set weekly --page PAGE_ID --no-validate

  Share URLs are normalized to their canonical 32-hex ID before the alias
  is stored, so pasting a full notion.so URL works the same as pasting
  the bare ID.

CREATING AN ALIAS BY SEARCH

  You can search for a resource by name instead of providing a UUID:

    ntn alias set tasks --search "Team Tasks"

  Search-driven aliases are already implicitly validated because their
  IDs come straight from Notion's search results, so --no-validate has
  no effect in this mode.

  If exactly one resource matches, the alias is created automatically.
  If multiple resources match, a numbered list is displayed:

    ntn alias set tasks --search "Tasks"
    Multiple matches for 'Tasks':

      1. Team Tasks Board  data-source  abc123def456...
      2. Personal Tasks    data-source  789012345678...

    Re-run with --pick N to select a result.

  To select from multiple results:

    ntn alias set tasks --search "Tasks" --pick 1

  When KEY is omitted, an alias key is auto-derived from the resource
  title by slugifying it (lowercasing and replacing spaces with hyphens):

    ntn alias set --search "Team Tasks Board"
    Alias 'team-tasks-board' set -> data-source abc123... (Team Tasks Board)

USING ALIASES

  Anywhere a page ID, database ID, or data source ID is accepted,
  you can use an alias instead:

    ntn page get weekly
    ntn page create --database tasks --title "New task"
    ntn comment list weekly

  Raw UUIDs continue to work as before. The CLI distinguishes aliases
  from UUIDs by format (UUIDs are 32 or 36 hex characters).

INTERACTIVE SELECTION WITH FZF

  If fzf is installed (https://github.com/junegunn/fzf), you can omit
  the resource ID argument entirely. An interactive picker appears
  showing aliases of the relevant type:

    ntn page get            # picks from page aliases
    ntn database get        # picks from database aliases
    ntn datasource query    # picks from data-source aliases
    ntn alias get           # picks from all aliases

  Type to fuzzy search, use arrow keys to navigate, and press Enter
  to select. Press Escape or Ctrl-C to cancel.

  Run 'ntn help fzf' for more details.

VIEWING ALIASES

  Show a single alias:

    ntn alias get KEY

  List all aliases for the current workspace:

    ntn alias list

REMOVING AN ALIAS

  ntn alias remove KEY

RENAMING AN ALIAS

  Rename an alias while preserving its resource binding and metadata:

    ntn alias rename OLD_KEY NEW_KEY

  The old key is removed and the new key is created atomically. The
  command fails if the old key does not exist or the new key is already
  taken.

EXPORTING AND IMPORTING ALIASES

  Export all aliases for the current workspace to JSON (default):

    ntn alias export > aliases.json

  Export in tab-separated format:

    ntn alias export --tsv > aliases.tsv

  Import aliases from a file:

    ntn alias import aliases.json

  Import from stdin:

    cat aliases.json | ntn alias import -

  Preview what would be imported without writing:

    ntn alias import aliases.json --dry-run

  Overwrite existing aliases instead of skipping them:

    ntn alias import aliases.json --overwrite

  The import format is auto-detected: JSON if the content starts with
  [, otherwise tab-separated.

WORKSPACE SCOPING

  Aliases are stored per workspace. Use the -w flag to manage aliases
  in a specific workspace:

    ntn -w work alias set tasks --database abc123
    ntn -w personal alias set tasks --database def456

  These are two separate aliases. When you run a command, the alias
  is resolved using the active workspace.

DATA DIRECTORY

  By default, the alias database is stored at:

    ~/.local/share/ntn/aliases.db

  You can override this per workspace or per project.

  In your user config (~/.config/ntn/config.kdl), add data-dir
  to a workspace:

    workspace "test" {
        token "ntn_xxx"
        data-dir "/tmp/notion-test"
    }

  In a project config (.ntn.kdl), add data-dir to use a
  project-local database:

    workspace "dev"
    data-dir ".ntn"

  Resolution priority:
    project config > workspace config > NTN_DATA env > XDG default

  Relative paths are resolved against the config file's directory.

STATUS

  Use the status command to see which database is active and the
  current configuration:

    ntn alias status

  This shows config file paths, workspace, token source, data
  directory, database path, file size, and alias count.
