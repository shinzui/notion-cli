GROUPS

  Groups bundle a set of Notion pages, databases, and data sources
  under a short, user-chosen name. Each group is an ordered list of
  members, where every member is either a *direct id* (a Notion
  resource identified by its UUID) or an *alias reference* (a pointer
  to an alias; see "ntn help aliases").

  Use groups to keep a curated list of related resources you return
  to often — a reading list, a sprint backlog, a set of dashboards —
  without having to remember UUIDs or scroll a sidebar.

  Groups are scoped per workspace, exactly like aliases. The same
  group name can refer to different resources in different
  workspaces.

CREATING A GROUP

  ntn group create NAME [-d DESCRIPTION]

  Examples:

    ntn group create reading-list
    ntn group create sprint-42 -d "Cards in flight this sprint"

  The command fails with exit status 1 if a group with that name
  already exists in the current workspace.

ADDING MEMBERS

  ntn group add NAME --page        ID_OR_ALIAS [--no-validate]
  ntn group add NAME --database    ID_OR_ALIAS [--no-validate]
  ntn group add NAME --data-source ID_OR_ALIAS [--no-validate]

  Exactly one of --page, --database, or --data-source must be given.
  The argument may be:

    * a 32-hex or hyphenated UUID,
    * a Notion share URL (the id is extracted automatically), or
    * an existing alias key (see "ntn help aliases").

  When the argument is a UUID or share URL, `add` calls Notion to
  confirm the resource exists and caches its title locally so
  `ntn group show` can render the title without a network round-
  trip. Pass --no-validate to skip the network call (useful for
  offline use or scripted setup); the title cache is left empty in
  that case until you run `ntn group refresh`.

  When the argument is an alias key, `add` stores only the alias
  key — not the alias's current id. If the alias is later
  repointed (`ntn alias set ...` to a different resource) or
  renamed, the group automatically follows the change. If the alias
  is deleted, `ntn group show` displays `(alias 'KEY' missing)` for
  that row.

  An alias reference's resource type must match the flag: an alias
  pointing at a database cannot be added with --page, and an alias
  pointing at a page cannot be added with --data-source, and so on.

  Adding the same member twice (same id-or-alias and same kind) is
  rejected with an error.

REMOVING MEMBERS

  Remove by 1-based position (as printed by `ntn group show`):

    ntn group remove NAME --at N

  Remove by alias key (only matches alias-reference members):

    ntn group remove NAME --alias KEY

  Removal does NOT renumber the remaining rows; positions are
  stable.

SHOWING A GROUP

  ntn group show NAME

  Prints the group header (name, member count, optional
  description) followed by one row per member:

    Group: reading-list   (3 members)
    Description: books to read

      1. page         Weekly Notes        33299d8a8dd8...   (direct id)
      2. page         Task Tracker        ab12cdef9876...   (alias: tasks)
      3. data-source  Engineering Tasks   e3f4a2b01111...   (alias: eng)

  When a member's title is not cached, the title field reads
  `(name not cached — run 'ntn group refresh NAME')`. When an
  alias-reference member's alias has been deleted, the title field
  reads `(alias 'KEY' missing)`.

REFRESHING CACHED TITLES

  ntn group refresh NAME

  Walks every member of the group, calls Notion to fetch the
  current title, and updates the local cache. Use this when you
  added members with --no-validate, when titles in Notion have
  changed, or when an alias has been repointed.

  Members whose alias is missing are skipped (no id to fetch).

LISTING AND RENAMING GROUPS

  List all groups for the current workspace:

    ntn group list

  Rename a group (preserves all members and descriptions):

    ntn group rename OLD_NAME NEW_NAME

  The rename runs in a SQLite transaction and is rejected if the
  new name is already taken.

DELETING A GROUP

  ntn group delete NAME

  Deletes the group and cascades to its members. Cached resource
  titles are left intact (they are shared with any other group
  that references the same resource).

WORKSPACE SCOPING

  Groups are stored per workspace. Use the -w flag to manage
  groups in a specific workspace:

    ntn -w work group create dashboards
    ntn -w personal group create reading-list

DATA DIRECTORY

  Groups are persisted in `groups.db` alongside `aliases.db` in
  the active data directory. By default this is:

    ~/.local/share/ntn/groups.db

  The data-directory resolution rules are the same as for
  aliases (project config > workspace config > NTN_DATA env >
  XDG default). See "ntn help aliases" for the configuration
  details.

RELATED

  ntn help aliases       Managing aliases for resource IDs
  ntn help databases     Working with databases and data sources
  ntn help fzf           Interactive selection with fzf
