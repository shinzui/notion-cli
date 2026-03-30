PAGES

  The "page" command manages Notion pages. It supports fetching page
  content and creating new pages.

FETCHING A PAGE

  notion-cli page get PAGE_ID

  Retrieves a page and all its block content. The PAGE_ID is the UUID
  of the Notion page (found in the page URL).

  By default, output is human-readable with ANSI formatting for
  headings, lists, code blocks, and other block types.

  Use --json to get the raw API response as pretty-printed JSON:

    notion-cli page get PAGE_ID --json

  The JSON output includes the full page object and all blocks.

  Use --markdown to get the page content as Notion-flavored markdown:

    notion-cli page get PAGE_ID --markdown

  This calls the Notion markdown API directly and is useful for
  piping into other tools or saving to .md files.

CREATING A PAGE

  notion-cli page create --database DATABASE_ID --title "My Page"

  Creates a new page in the specified Notion database with the given
  title. On success, prints the page URL and ID.

  For multi-source databases, use --data-source instead of --database:

    notion-cli page create --data-source DATA_SOURCE_ID --title "My Page"

  To create a child page under an existing page, use --page:

    notion-cli page create --page PARENT_PAGE_ID --title "Child Page"

  Exactly one of --database, --data-source, or --page must be provided.

CREATING A PAGE FROM MARKDOWN

  Use the --markdown flag to populate the page body from a local
  markdown file:

    notion-cli page create --database DATABASE_ID --title "My Page" --markdown notes.md

  The file contents are sent directly to the Notion API, which
  supports headings, lists, code blocks, blockquotes, bold, italic,
  inline code, and other standard markdown syntax.

  The --markdown flag is optional. When omitted, a title-only page
  is created with no body content. The --title flag always sets the
  page title explicitly (it is not extracted from the markdown file).

  This works with any parent type:

    notion-cli page create --page PAGE_ID --title "Sub-page" --markdown doc.md

PARENT REFERENCES

  Pages are created inside a parent container. notion-cli supports
  three types of parent:

    --database DATABASE_ID       Standard Notion database
    --data-source DATA_SOURCE_ID Multi-source database
    --page PAGE_ID               Existing page (creates a child page)

  You can find database, data source, and page IDs in the Notion URL
  or via the Notion API.

WORKSPACE SELECTION

  All page commands use the resolved workspace configuration to
  determine which Notion account to use. See "notion-cli help config"
  for details on workspace resolution.

  Override the workspace for a single command with the -w flag:

    notion-cli -w work page get PAGE_ID
