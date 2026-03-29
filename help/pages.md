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

CREATING A PAGE

  notion-cli page create --database DATABASE_ID --title "My Page"

  Creates a new page in the specified Notion database with the given
  title. On success, prints the page URL and ID.

  For multi-source databases, use --data-source instead of --database:

    notion-cli page create --data-source DATA_SOURCE_ID --title "My Page"

  Exactly one of --database or --data-source must be provided.

PARENT REFERENCES

  Pages are created inside a parent container. notion-cli supports
  two types of parent:

    --database DATABASE_ID       Standard Notion database
    --data-source DATA_SOURCE_ID Multi-source database

  You can find database and data source IDs in the Notion URL or
  via the Notion API.

WORKSPACE SELECTION

  All page commands use the resolved workspace configuration to
  determine which Notion account to use. See "notion-cli help config"
  for details on workspace resolution.

  Override the workspace for a single command with the -w flag:

    notion-cli -w work page get PAGE_ID
