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

ADVANCED FILTERING

  Use --where for schema-aware filtering across all property types.
  The format is PROPERTY:OPERATOR or PROPERTY:OPERATOR:VALUE.

  Text operators (title, rich_text, url, email, phone_number):

    --where 'Name:eq:Meeting Notes'
    --where 'Name:contains:meeting'
    --where 'Name:starts_with:Q1'
    --where 'Name:ends_with:report'
    --where 'Name:neq:Draft'
    --where 'Name:empty'
    --where 'Name:not_empty'

  Number operators:

    --where 'Score:gt:80'
    --where 'Score:gte:50'
    --where 'Score:lt:100'
    --where 'Score:eq:42.5'

  Date operators:

    --where 'Due:before:2026-04-01'
    --where 'Due:after:2026-01-01'
    --where 'Due:on_or_before:2026-03-31'
    --where 'Due:past_week'
    --where 'Due:this_week'
    --where 'Due:next_month'

  Checkbox operators:

    --where 'Active:eq:true'
    --where 'Active:eq:false'

  Select and status operators:

    --where 'Priority:eq:High'
    --where 'Status:neq:Done'
    --where 'Priority:empty'

  Multi-select operators:

    --where 'Tags:contains:urgent'
    --where 'Tags:not_contains:archived'

  Unique ID operators:

    --where 'TaskId:gt:100'
    --where 'TaskId:eq:42'

COMPOUND FILTER LOGIC

  By default, multiple filters are combined with AND. Use --filter-logic
  to switch to OR:

    notion-cli datasource query my-source \
      --where 'Status:eq:Done' --where 'Status:eq:Archived' \
      --filter-logic or

  Legacy --filter and --filter-status flags can be combined with --where:

    notion-cli datasource query my-source \
      --filter-status "In Progress" --where 'Priority:eq:High'

SORTING

  Use --sort to order results. The format is PROPERTY:asc or
  PROPERTY:desc. The flag is repeatable; the first --sort is the
  primary sort key:

    notion-cli datasource query my-source --sort 'Name:asc'
    notion-cli datasource query my-source --sort 'Priority:desc' --sort 'Name:asc'

  Sort by timestamp using the reserved names created_time and
  last_edited_time:

    notion-cli datasource query my-source --sort 'created_time:desc'
    notion-cli datasource query my-source --sort 'last_edited_time:asc'

  Sorting and filtering can be combined:

    notion-cli datasource query my-source \
      --where 'Status:neq:Done' --sort 'Due:asc'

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
