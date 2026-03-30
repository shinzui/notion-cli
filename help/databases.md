DATABASES AND DATA SOURCES

  The "database" and "datasource" commands manage Notion databases and
  their data sources. A database is a container that holds one or more
  data sources, which define the schema (property columns) and contain
  pages (rows).

DATABASE COMMANDS

  notion-cli database get DATABASE_ID_OR_ALIAS

  Retrieves database metadata including title, URL, and data sources.
  Accepts a raw UUID or an alias:

    notion-cli database get my-tasks
    notion-cli database get 1a2b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d

  Use --json for raw JSON output:

    notion-cli database get my-tasks --json

  notion-cli database datasources DATABASE_ID_OR_ALIAS

  Lists the data sources within a database, showing each data source's
  name and ID. This is useful for finding data source IDs to use with
  the "datasource" commands below.

    notion-cli database datasources my-tasks

DATA SOURCE COMMANDS

  notion-cli datasource get DATA_SOURCE_ID_OR_ALIAS

  Retrieves a data source's metadata, including title, URL, description,
  and a listing of all property schemas (columns with their types):

    notion-cli datasource get my-source

  Use --json for raw JSON output:

    notion-cli datasource get my-source --json

QUERYING A DATA SOURCE

  notion-cli datasource query DATA_SOURCE_ID_OR_ALIAS

  Lists all pages in a data source. Each result shows the page title,
  status (if present), and URL:

    notion-cli datasource query my-source

  Use --json to get the full page objects as JSON:

    notion-cli datasource query my-source --json

  Filter by status property:

    notion-cli datasource query my-source --filter-status "Done"

  Filter by any select property (repeatable):

    notion-cli datasource query my-source --filter Priority=High
    notion-cli datasource query my-source --filter-status "In Progress" --filter Priority=High

  Multiple filters are combined with AND logic.

LISTING VIEWS

  notion-cli datasource views DATA_SOURCE_ID_OR_ALIAS

  Lists all saved views (table, board, list, calendar, etc.) on a
  data source:

    notion-cli datasource views my-source

  Use --json for JSON output:

    notion-cli datasource views my-source --json

SEARCHING FOR DATA SOURCES

  notion-cli datasource search QUERY

  Searches across the workspace for data sources matching the query
  text. Returns matching data source names and IDs:

    notion-cli datasource search "meeting notes"

  Use --json for JSON output:

    notion-cli datasource search "meeting notes" --json

ALIASES

  All database and data source commands accept aliases in place of
  UUIDs. Create aliases with a known ID:

    notion-cli alias set my-tasks --database 1a2b3c4d-...
    notion-cli alias set my-source --data-source 5e6f7a8b-...

  Or search for a resource by name:

    notion-cli alias set my-tasks --search "Team Tasks"

  See "notion-cli help aliases" for details on alias management.

WORKSPACE SELECTION

  All commands use the resolved workspace configuration. Override the
  workspace for a single command with the -w flag:

    notion-cli -w work database get my-tasks
    notion-cli -w work datasource query my-source
