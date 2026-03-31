PAGES

  The "page" command manages Notion pages. It supports fetching page
  content and creating new pages.

FETCHING A PAGE

  notion-cli page get PAGE_ID_OR_ALIAS

  Retrieves a page and all its block content. You can use a full UUID
  or an alias (see "notion-cli help aliases"):

    notion-cli page get weekly
    notion-cli page get 33299d8a-8dd8-8145-99ba-f6670eaf100d

  By default, output is human-readable with ANSI formatting for
  headings, lists, code blocks, and other block types.

  Use --json to get the raw API response as pretty-printed JSON:

    notion-cli page get weekly --json

  The JSON output includes the full page object and all blocks.

  Use --markdown to get the page content as Notion-flavored markdown:

    notion-cli page get weekly --markdown

  This calls the Notion markdown API directly and is useful for
  piping into other tools or saving to .md files.

CREATING A PAGE

  notion-cli page create --database DATABASE_ID_OR_ALIAS --title "My Page"

  Creates a new page in the specified Notion database with the given
  title. On success, prints the page URL and ID.

  All parent references accept aliases (see "notion-cli help aliases"):

    notion-cli page create --database tasks --title "New task"

  For multi-source databases, use --data-source instead of --database:

    notion-cli page create --data-source my-source --title "My Page"

  To create a child page under an existing page, use --page:

    notion-cli page create --page notes --title "Child Page"

  Exactly one of --database, --data-source, or --page must be provided.

CREATING A PAGE FROM MARKDOWN

  Use the --markdown flag to populate the page body from a local
  markdown file:

    notion-cli page create --database tasks --title "My Page" --markdown notes.md

  The file contents are sent directly to the Notion API, which
  supports headings, lists, code blocks, blockquotes, bold, italic,
  inline code, and other standard markdown syntax.

  The --markdown flag is optional. When omitted, a title-only page
  is created with no body content. The --title flag always sets the
  page title explicitly (it is not extracted from the markdown file).

  This works with any parent type:

    notion-cli page create --page notes --title "Sub-page" --markdown doc.md

PARENT REFERENCES

  Pages are created inside a parent container. notion-cli supports
  three types of parent:

    --database DATABASE_ID_OR_ALIAS       Standard Notion database
    --data-source DATA_SOURCE_ID_OR_ALIAS Multi-source database
    --page PAGE_ID_OR_ALIAS               Existing page (creates a child page)

  All parent options accept either a raw UUID or an alias. You can
  create aliases from a known ID or by searching for a resource by
  name. See "notion-cli help aliases" for details.

VIEWING PAGE PROPERTIES

  notion-cli page props PAGE_ID_OR_ALIAS

  Displays all properties on a page with their names, types, and
  current values. For select and status properties, also shows the
  valid options when the parent database schema is available:

    notion-cli page props my-task

  Use --json for raw JSON output of the properties:

    notion-cli page props my-task --json

SETTING PAGE PROPERTIES

  notion-cli page set PAGE_ID_OR_ALIAS --prop NAME=VALUE

  Updates one or more properties on a page. Use --prop for each
  property to set. The value is parsed according to the property's
  type in the parent database schema:

    notion-cli page set my-task --prop 'Status=Done'
    notion-cli page set my-task --prop 'Priority=High' --prop 'Status=In Progress'

  Supported property types:

    select / status    Value must match a valid option name
    checkbox           true, false, yes, no, 1, 0
    number             Any numeric value (integer or decimal)
    date               ISO 8601 date (YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS)
    url / email        Any text value
    phone_number       Any text value
    title / rich_text  Any text value
    multi_select       Comma-separated option names
    relation / people  Comma-separated UUIDs

  Read-only properties (formula, rollup, created_time, created_by,
  last_edited_time, last_edited_by, unique_id, verification) cannot
  be set and will produce an error message.

  If an invalid property name is provided, the error message lists
  all available properties. If an invalid value is provided for a
  select or status property, the error lists valid options.

WORKSPACE SELECTION

  All page commands use the resolved workspace configuration to
  determine which Notion account to use. See "notion-cli help config"
  for details on workspace resolution.

  Override the workspace for a single command with the -w flag:

    notion-cli -w work page get weekly
