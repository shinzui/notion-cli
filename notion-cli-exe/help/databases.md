DATABASES AND DATA SOURCES

  The "database" and "datasource" commands manage Notion databases and
  their data sources. A database is a container that holds one or more
  data sources, which define the schema (property columns) and contain
  pages (rows).

COMMAND OVERVIEW

  Database commands:
    database get ID            Retrieve database metadata
    database datasources ID    List data sources in a database
    database create            Create a database under a parent page

  Data source commands:
    datasource get ID          Retrieve data source schema and metadata
    datasource query ID        List and filter pages in a data source
    datasource views ID        List saved views on a data source
    datasource search QUERY    Search workspace for data sources
    datasource add-prop ID       Add a property to the schema
    datasource add-option ID     Add options to a select/status property
    datasource update-option ID  Attempt and verify an option rename/recolor
    datasource remove-option ID  Remove option(s) from a property (--force)
    datasource remove-prop ID    Remove a property from the schema
    datasource rename-prop ID    Rename a property without affecting data

  Most data source commands (get, query, views, add-prop, add-option,
  update-option, remove-option, remove-prop, rename-prop) also accept a
  database ID or alias: a
  single-data-source database resolves to its one data source
  automatically. A multi-source database lists its data sources and
  exits so you can pick one.

  View commands:
    view get ID                Retrieve a view's details
    view create ID             Create a new view on a data source
    view update ID             Update an existing view
    view delete ID             Delete a view permanently

  All commands accept aliases in place of UUIDs and support --json for
  machine-readable output.

DATABASE COMMANDS

  ntn database get DATABASE_ID_OR_ALIAS

  Retrieves database metadata including title, URL, and data sources.
  Accepts a raw UUID or an alias:

    ntn database get my-tasks
    ntn database get 1a2b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d

  Use --json for raw JSON output:

    ntn database get my-tasks --json

  ntn database datasources DATABASE_ID_OR_ALIAS

  Lists the data sources within a database, showing each data source's
  name and ID. This is useful for finding data source IDs to use with
  the "datasource" commands below.

    ntn database datasources my-tasks

  ntn database create --page PAGE_ID_OR_ALIAS --title TITLE

  Creates a new database as a subpage of a parent page and prints the
  new database ID and its data-source ID. A title (primary) property
  named "Name" is created automatically; override the name with
  --title-prop:

    ntn database create --page my-page --title "Reconciliation Tasks"
    ntn database create --page my-page --title "Tasks" --title-prop "Task"

  Add initial schema columns with repeatable --prop NAME:TYPE specs.
  For select, multi_select, and status types, append comma-separated
  options as a third segment, NAME:TYPE:OPT1,OPT2,...:

    ntn database create --page my-page --title "Tasks" \
      --prop "Status:select:Todo,Doing,Done" \
      --prop "Owner:people" \
      --prop "Due:date"

  (Property types needing extra configuration — formula, relation, and
  number formats — are best added afterward with "datasource add-prop".)

  Create an alias for the new database with --alias KEY, or derive one
  from the title with --auto-alias:

    ntn database create --page my-page --title "Tasks" --auto-alias

  Use --json for the raw created-database object. Note: create is not
  idempotent — each run makes a new database.

DATA SOURCE COMMANDS

  ntn datasource get DATA_SOURCE_ID_OR_ALIAS

  Retrieves a data source's metadata, including title, URL, description,
  and a listing of all property schemas (columns with their types):

    ntn datasource get my-source

  Use --json for raw JSON output:

    ntn datasource get my-source --json

  This command also accepts a database ID or share URL. If the database
  has exactly one data source (the common case), its schema is shown. If
  the database has multiple data sources, the command lists them with
  their IDs and exits without picking one:

    ntn datasource get https://www.notion.so/2a701cd01a498032974cf6b1cf04202c

QUERYING A DATA SOURCE

  ntn datasource query DATA_SOURCE_ID_OR_ALIAS

  Lists every result in a data source. Page rows show title, status (if
  present), and URL; wiki-style queries can also return nested data
  sources. Partial objects are labeled instead of discarded:

    ntn datasource query my-source

  The argument may be a database ID or alias too; a single-data-source
  database resolves to its one data source automatically:

    ntn datasource query my-database-alias

  Use --json to preserve all available result data as JSON:

    ntn datasource query my-source --json

  Query JSON is an array of response data. Page properties retain id,
  type, and the supplied relation has_more flag. has_more true means
  a truncated relation; remaining references are not fetched
  automatically. Missing has_more is not assumed false. Unknown
  top-level response fields are outside the serialization guarantee.

  Without --limit or an explicit sort, ntn automatically continues past
  Notion's per-query result window. An unlimited query with an explicit
  sort or top-level OR cannot use that safe windowing strategy. If Notion
  reports such a query as incomplete, ntn exits with an error and suggests
  --limit, a narrower filter, or removing the incompatible condition; it
  never presents truncated output as complete.

  Filter by status property:

    ntn datasource query my-source --filter-status "Done"

  Filter by any select property (repeatable):

    ntn datasource query my-source --filter Priority=High
    ntn datasource query my-source --filter-status "In Progress" --filter Priority=High

  Multiple filters are combined with AND logic.

GROUPED FILTERS

  --filter-json FILE accepts a standalone UTF-8 Notion filter object
  with nested and/or groups (at most two compound levels). Use - for
  stdin. Do not wrap the object in a "filter" field:

    ntn datasource query my-source --filter-json filter.json --json
    cat filter.json | ntn datasource query my-source --filter-json - --limit 2

  It is exclusive with --where, --filter, --filter-status, and explicit
  --filter-logic. --sort and --limit still work. Invalid or unsupported
  shapes fail locally before any query. See "ntn help filtering" for
  a Status AND (A OR B) example and completeness behavior.

ADVANCED FILTERING

  Use --where for schema-aware filtering across all property types.
  The format is PROPERTY:OPERATOR or PROPERTY:OPERATOR:VALUE. The
  operator tokens are listed below (note: it is "eq"/"neq"/"not_empty",
  not "equals"/"is_not_empty"). An unrecognized operator prints the full
  list of valid tokens; the operators valid for a given property type are
  enforced when the filter is built.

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
    --where 'Score:lte:100'
    --where 'Score:eq:42.5'

  Date operators:

    --where 'Due:before:2026-04-01'
    --where 'Due:after:2026-01-01'
    --where 'Due:on_or_before:2026-03-31'
    --where 'Due:on_or_after:2026-01-01'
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

    ntn datasource query my-source \
      --where 'Status:eq:Done' --where 'Status:eq:Archived' \
      --filter-logic or

  Legacy --filter and --filter-status flags can be combined with --where:

    ntn datasource query my-source \
      --filter-status "In Progress" --where 'Priority:eq:High'

SORTING

  Use --sort to order results. The format is PROPERTY:asc or
  PROPERTY:desc. The flag is repeatable; the first --sort is the
  primary sort key:

    ntn datasource query my-source --sort 'Name:asc'
    ntn datasource query my-source --sort 'Priority:desc' --sort 'Name:asc'

  Sort by timestamp using the reserved names created_time and
  last_edited_time:

    ntn datasource query my-source --sort 'created_time:desc'
    ntn datasource query my-source --sort 'last_edited_time:asc'

  Sorting and filtering can be combined:

    ntn datasource query my-source \
      --where 'Status:neq:Done' --sort 'Due:asc'

SCHEMA MANAGEMENT

  ntn datasource add-prop DATA_SOURCE_ID_OR_ALIAS --name NAME --type TYPE

  Adds a new property (column) to a data source's schema. The --type
  flag specifies the property type:

    ntn datasource add-prop my-source --name "Notes" --type rich_text
    ntn datasource add-prop my-source --name "Done" --type checkbox
    ntn datasource add-prop my-source --name "Due Date" --type date

  For select and multi-select types, use --options to define initial
  choices:

    ntn datasource add-prop my-source \
      --name "Priority" --type select --options "High,Medium,Low"
    ntn datasource add-prop my-source \
      --name "Tags" --type multi_select --options "Frontend,Backend,Infra"

  Commas separate options, so an option name cannot itself contain a
  comma — Notion forbids commas in option names. To add an option whose
  name might look like it needs one (e.g. a city/state), add it
  individually with "datasource add-option" (below), which rejects a
  comma in a single option name with a clear error.

  For number types, use --number-format to set the display format
  (defaults to plain number):

    ntn datasource add-prop my-source \
      --name "Budget" --type number --number-format dollar
    ntn datasource add-prop my-source \
      --name "Progress" --type number --number-format percent

  For formula types, use --formula to provide the expression:

    ntn datasource add-prop my-source \
      --name "Full Name" --type formula --formula 'prop("First") + " " + prop("Last")'

  For relation types, use --related-ds to specify the target data
  source ID. Relations are one-way by default:

    ntn datasource add-prop my-source \
      --name "Tasks" --type relation --related-ds 1a2b3c4d-...

  Add --dual REVERSE_NAME to create a two-way relation. Notion creates
  the named reverse property on the target data source automatically:

    ntn datasource add-prop my-source \
      --name "Area" --type relation --related-ds 1a2b3c4d-... \
      --dual "Commitments"

  --dual requires --type relation, --related-ds, and a nonblank
  reverse property name. Quote names containing spaces. The integration
  must have access to both data sources. This option creates new
  relations; converting existing relations is not supported.

  Supported types: title, rich_text, number, select, multi_select,
  date, people, files, checkbox, url, email, phone_number, formula,
  relation, status.

  ntn datasource add-option DATA_SOURCE_ID_OR_ALIAS --prop NAME --option VALUE

  Adds one or more options to an existing select, multi_select, or
  status property WITHOUT destroying the column or its data. The
  --option flag is repeatable, and an optional :color suffix sets the
  option color (one of default, gray, brown, orange, yellow, green,
  blue, purple, pink, red):

    ntn datasource add-option my-source --prop Chapter --option "Austin TX"
    ntn datasource add-option my-source --prop Chapter \
      --option "San Francisco CA:blue" --option "Marin County CA:green"

  Adding an option that already exists is a no-op (options are deduped
  by name). An option name containing a comma is rejected:

    ntn datasource add-option my-source --prop Chapter --option "Marin County, CA"
    Error: select option names cannot contain commas (Notion restriction): Marin County, CA

  Prefer this over remove-prop + add-prop, which would delete every
  existing cell value in the column.

  ntn datasource update-option DATA_SOURCE_ID_OR_ALIAS --prop NAME --option OLD

  Attempts to rename and/or recolor a single existing option in place,
  then verifies the returned schema before reporting success. Match the
  option by its current name with
  --option, then pass --to for a new name and/or --color for a new
  color (one of default, gray, brown, orange, yellow, green, blue,
  purple, pink, red):

    ntn datasource update-option my-source --prop Chapter \
      --option "Austin TX" --to "Austin, Texas"
    ntn datasource update-option my-source --prop Chapter \
      --option "Austin, Texas" --color blue

  At least one of --to or --color is required. The current Notion API
  does not support changing an existing option's name or color: color
  changes are rejected, while name changes may be accepted but ignored.
  In either case ntn exits non-zero instead of reporting a false success.
  Use the Notion UI to rename or recolor an existing option.

  ntn datasource remove-option DATA_SOURCE_ID_OR_ALIAS --prop NAME --option VALUE --force

  Removes one or more options from a select, multi_select, or status
  property. This is DESTRUCTIVE: Notion clears the value on any page
  currently using a removed option, and it cannot be undone. The
  --option flag is repeatable. Without --force, the command refuses and
  explains; re-run with --force to proceed:

    ntn datasource remove-option my-source --prop Chapter --option "Austin, Texas"
    Refusing to remove option(s) Austin, Texas from Chapter: any page
    currently using them will lose the value. Re-run with --force to proceed.

    ntn datasource remove-option my-source --prop Chapter \
      --option "Austin, Texas" --force

  Requesting an option name that does not exist prints an error listing
  the available options and changes nothing.

  ntn datasource remove-prop DATA_SOURCE_ID_OR_ALIAS --name NAME

  Removes a property from the schema. WARNING: this permanently deletes
  the property's data across all pages and cannot be undone.

    ntn datasource remove-prop my-source --name "Notes"

  If the property does not exist, an error is printed listing the
  available property names.

  ntn datasource rename-prop DATA_SOURCE_ID_OR_ALIAS --name NAME --to NEW_NAME

  Renames a property without affecting its data or type:

    ntn datasource rename-prop my-source --name "Notes" --to "Description"

LISTING VIEWS

  ntn datasource views DATA_SOURCE_ID_OR_ALIAS

  Lists the saved views (table, board, list, calendar, etc.) defined
  on the data source's owning database:

    ntn datasource views my-source

  Use --json for JSON output:

    ntn datasource views my-source --json

  By default, views auto-created by linked_db blocks on other pages
  are filtered out. Pass --include-linked to include them (useful for
  auditing where a data source is embedded across the workspace):

    ntn datasource views my-source --include-linked

VIEW MANAGEMENT

  The "view" command manages individual views on Notion databases.
  Views control how data is displayed — as a table, board, calendar,
  gallery, list, timeline, form, chart, map, or dashboard.

  ntn view get VIEW_ID_OR_ALIAS

  Retrieves a view's details including name, type, data source,
  filter, sorts, and configuration:

    ntn view get 56c6d91a-f669-4658-ae1e-ce92f9e4790a

  Use --json for the full JSON representation:

    ntn view get my-view --json

  ntn view create DATA_SOURCE_ID_OR_ALIAS --database DB_ID --name NAME --type TYPE

  Creates a new view on a data source. Both the data source ID and
  the parent database ID are required:

    ntn view create my-source \
      --database my-db --name "Sprint Board" --type board

  Supported view types: table, board, list, calendar, timeline,
  gallery, form, chart, map, dashboard.

  Add sorts with the --sort flag (repeatable, first is primary):

    ntn view create my-source \
      --database my-db --name "By Date" --type table \
      --sort "Due:desc"

  Pass a raw JSON filter with --filter-json:

    ntn view create my-source \
      --database my-db --name "Done Items" --type table \
      --filter-json '{"property":"Status","status":{"equals":"Done"}}'

  Pass view-type-specific configuration with --config-json:

    ntn view create my-source \
      --database my-db --name "Custom" --type table \
      --config-json '{"type":"table"}'

  Use --json to get the full created view object:

    ntn view create my-source \
      --database my-db --name "API View" --type table --json

  ntn view update VIEW_ID_OR_ALIAS

  Updates an existing view. All fields are optional — only the
  provided flags are changed:

    ntn view update my-view --name "Renamed View"
    ntn view update my-view --sort "Status:asc" --sort "Name:desc"
    ntn view update my-view --filter-json '{"property":"Priority","select":{"equals":"High"}}'

  ntn view delete VIEW_ID_OR_ALIAS

  Deletes a view permanently:

    ntn view delete 56c6d91a-f669-4658-ae1e-ce92f9e4790a

SEARCHING FOR DATA SOURCES

  ntn datasource search QUERY

  Searches across the workspace for data sources matching the query
  text. Returns matching data source names and IDs:

    ntn datasource search "meeting notes"

  Use --json for JSON output:

    ntn datasource search "meeting notes" --json

ALIASES

  All database and data source commands accept aliases in place of
  UUIDs. Create aliases with a known ID:

    ntn alias set my-tasks --database 1a2b3c4d-...
    ntn alias set my-source --data-source 5e6f7a8b-...

  Or search for a resource by name:

    ntn alias set my-tasks --search "Team Tasks"

  See "ntn help aliases" for details on alias management.

WORKSPACE SELECTION

  All commands use the resolved workspace configuration. Override the
  workspace for a single command with the -w flag:

    ntn -w work database get my-tasks
    ntn -w work datasource query my-source
