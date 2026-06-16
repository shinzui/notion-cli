PAGES

  The "page" command manages Notion pages. It supports fetching page
  content and creating new pages.

FETCHING A PAGE

  ntn page get PAGE_ID_OR_ALIAS

  Retrieves a page and all its block content. You can use a full UUID
  or an alias (see "ntn help aliases"):

    ntn page get weekly
    ntn page get 33299d8a-8dd8-8145-99ba-f6670eaf100d

  By default, output is human-readable with ANSI formatting for
  headings, lists, code blocks, and other block types.

  Use --json to get the raw API response as pretty-printed JSON:

    ntn page get weekly --json

  The JSON output includes the full page object and all blocks.

  Use --markdown to get the page content as Notion-flavored markdown:

    ntn page get weekly --markdown

  This calls the Notion markdown API directly and is useful for
  piping into other tools or saving to .md files.

CREATING A PAGE

  ntn page create --database DATABASE_ID_OR_ALIAS --title "My Page"

  Creates a new page in the specified Notion database with the given
  title. On success, prints the page URL and ID.

  All parent references accept aliases (see "ntn help aliases"):

    ntn page create --database tasks --title "New task"

  For multi-source databases, use --data-source instead of --database:

    ntn page create --data-source my-source --title "My Page"

  To create a child page under an existing page, use --page:

    ntn page create --page notes --title "Child Page"

  Exactly one of --database, --data-source, or --page must be provided.

CREATING A PAGE FROM MARKDOWN

  Use the --markdown flag to populate the page body from a local
  markdown file:

    ntn page create --database tasks --title "My Page" --markdown notes.md

  The file is parsed client-side with cmark-gfm (GitHub's CommonMark /
  GFM parser) and converted to typed Notion blocks before the API call.
  Supported constructs include headings (1–4), paragraphs, bulleted /
  numbered / nested lists, task lists ([ ] / [x]), fenced and indented
  code blocks with language hints, pipe tables, blockquotes (with
  GitHub-style admonition callouts: > [!NOTE] / TIP / WARNING /
  IMPORTANT / CAUTION), dividers, block-level images, and the usual
  inline annotations (bold, italic, strikethrough, inline code, links).

  The --markdown flag is optional. When omitted, a title-only page
  is created with no body content. The --title flag always sets the
  page title explicitly (it is not extracted from the markdown file).

  This works with any parent type:

    ntn page create --page notes --title "Sub-page" --markdown doc.md

  DEPRECATED: --markdown-raw FILE forwards the markdown verbatim to
  Notion's server-side parser (the pre-client-side-parser behaviour).
  It is kept as an escape hatch for documents that happen to render
  acceptably under the server parser and is scheduled for removal one
  release after the client-side parser ships. Using it prints a
  deprecation warning on stderr. --markdown and --markdown-raw are
  mutually exclusive.

CREATING A PAGE WITH PROPERTIES

  Use --prop NAME=VALUE to populate database properties on the new
  page in the same command that creates it. The flag is repeatable
  and uses the same parsing rules as "ntn page set":

    ntn page create --data-source tasks --title "Ship v2" \
      --prop 'Status=In Progress' \
      --prop 'Topics=release,launch'

    ntn page create --database crm --title "Intro call" \
      --prop 'Stakeholders=alice@example.com,bob@example.com' \
      --prop 'Reminder Date=2026-04-20'

  Use --file NAME=PATH to upload a local file and attach it to a
  files property on the new page:

    ntn page create --data-source docs --title "Spec" \
      --file 'Attachment=./spec.pdf'

  Values are parsed according to the parent database schema. See
  "ntn help filtering" for the full value-format reference by
  property type.

  The += and -= operators (append / remove for relation and people
  properties) are only supported by "ntn page set", not "page create":
  at create time there is no existing value to append to.

  --prop and --file require a database or data-source parent. Using
  them with --page (child-page parent) is an error, because a child
  page has no database schema.

PARENT REFERENCES

  Pages are created inside a parent container. ntn supports
  three types of parent:

    --database DATABASE_ID_OR_ALIAS       Standard Notion database
    --data-source DATA_SOURCE_ID_OR_ALIAS Multi-source database
    --page PAGE_ID_OR_ALIAS               Existing page (creates a child page)

  All parent options accept either a raw UUID or an alias. You can
  create aliases from a known ID or by searching for a resource by
  name. See "ntn help aliases" for details.

VIEWING PAGE PROPERTIES

  ntn page props PAGE_ID_OR_ALIAS

  Displays all properties on a page with their names, types, and
  current values. For select and status properties, also shows the
  valid options when the parent database schema is available:

    ntn page props my-task

  Use --json for raw JSON output of the properties:

    ntn page props my-task --json

SETTING PAGE PROPERTIES

  ntn page set PAGE_ID_OR_ALIAS --prop NAME=VALUE

  Updates one or more properties on a page. Use --prop for each
  property to set. The value is parsed according to the property's
  type in the parent database schema:

    ntn page set my-task --prop 'Status=Done'
    ntn page set my-task --prop 'Priority=High' --prop 'Status=In Progress'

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

  Use --create-missing-options to accept a select, multi_select, or
  status value that is not yet a defined option: Notion creates the
  option automatically when the page is updated, instead of the value
  being rejected:

    ntn page set my-task --prop 'Chapter=Sonoma-Napa CA' --create-missing-options

  Without the flag, behavior is unchanged (unknown values are rejected
  with the valid-options list). To add options to the schema without
  touching any page, use "ntn datasource add-option".

WORKSPACE SELECTION

  All page commands use the resolved workspace configuration to
  determine which Notion account to use. See "ntn help config"
  for details on workspace resolution.

  Override the workspace for a single command with the -w flag:

    ntn -w work page get weekly
