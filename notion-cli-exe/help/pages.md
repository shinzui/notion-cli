PAGES

  The "page" command manages Notion pages. It fetches page content,
  creates and trashes pages, sets page properties, and edits existing page content
  in place with exact-match markdown edits.

FETCHING A PAGE

  ntn page get PAGE_ID_OR_ALIAS

  Retrieves a page and all its block content. You can use a full UUID
  or an alias (see "ntn help aliases"):

    ntn page get weekly
    ntn page get 33299d8a-8dd8-8145-99ba-f6670eaf100d

  By default, output is human-readable with ANSI formatting for
  headings, lists, code blocks, and other block types.

  Use --json to get JSON response data as pretty-printed JSON:

    ntn page get weekly --json

  The JSON output is a page/blocks object. Page properties retain their
  IDs, types, and supplied relation has_more flags. Unknown top-level
  response fields are not guaranteed to survive. has_more true means
  the relation references are incomplete; remaining references are not
  fetched automatically. An absent flag is not assumed false.

  Use --markdown to get the page content as Notion-flavored markdown:

    ntn page get weekly --markdown

  This calls the Notion markdown API directly and is useful for
  piping into other tools or saving to .md files.

  Notion may return incomplete markdown: it truncates very large pages
  and skips blocks it cannot render. When that happens, stdout still
  holds only the markdown, and ntn writes "warning:" lines to stderr
  saying whether the output was truncated and listing each unrendered
  block ID. Add --strict to also exit with status 3 in that case, so a
  script or agent never acts on a partial page:

    ntn page get weekly --markdown --strict

  Combine --markdown with --json to get the markdown response as one
  JSON object with id, markdown, truncated and unknown_block_ids:

    ntn page get weekly --markdown --json | jq '.truncated'

CREATING A PAGE

  ntn page create --database DATABASE_ID_OR_ALIAS --title "My Page"

  Creates a new page in the specified Notion database with the given
  title. On success, prints the page URL and ID.

  Add --json for one created-page object on stdout with id, url, and
  property response metadata:

    ntn page create --data-source tasks --title "JSON probe" --auto-alias --json | jq .id

  JSON is printed only after all block batches and alias work succeed.
  It is the create response; appended child blocks are not included.
  A later append or alias failure exits nonzero, prints the created
  page ID and URL on stderr for recovery, and leaves stdout empty.
  Do not repeat creation blindly after a partial failure.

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

  Mention tags become real mentions:
    <mention-user url="user://USER_UUID"/>
    <mention-page url="PAGE_URL_OR_UUID"/>
  UUIDs may be compact or hyphenated. Tags require exactly one quoted
  url attribute and a self-closing />; invalid tags remain literal.
  Plain newlines within paragraphs become spaces. For an explicit
  newline, end the source line with a backslash or two spaces.
  Code contents remain literal.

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

  The += and -= operators (append / remove for relation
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

EDITING PAGE CONTENT

  ntn page edit PAGE_ID_OR_ALIAS OPERATION

  Changes part of an existing page through Notion's page markdown
  update API. Notion locates the passage itself, and everything outside
  it (formatting, @mentions, block IDs, comments) is left alone. Block
  IDs and comments on the edited blocks survive too. Read the current
  markdown first with "ntn page get PAGE --markdown" and copy passages
  from it exactly.

  Choose exactly one operation:

    --replace OLD --with NEW   Replace the exact text OLD with NEW.
                               Repeat the pair to make several
                               replacements in one request; the i-th
                               --replace pairs with the i-th --with.
    --replace-file PATH        Replacements from a JSON file (- = stdin).
    --replace-range SELECTION  Replace the passage SELECTION matches
                               with --content.
    --insert-after SELECTION   Insert --content after the passage.
    --insert-start             Insert --content at the start of the page.
    --insert-end               Insert --content at the end of the page.

  SELECTION is a snippet of the page markdown; "start...end" selects
  from the first snippet through the second. The new markdown for the
  range and insert operations comes from --content MARKDOWN or
  --content-file PATH (- = stdin).

    ntn page edit weekly --replace "Status: draft" --with "Status: **ready**"
    ntn page edit weekly --insert-after "## Done" --content "- Shipped v2"
    ntn page edit weekly --insert-end --content-file notes.md

  Each OLD must match exactly once. If it occurs several times, the
  edit is refused unless you pass --replace-all, which replaces every
  occurrence. Because OLD must still be on the page, an edit never
  overwrites a passage someone changed in Notion after you read it: the
  edit is refused instead.

  --replace-file holds a JSON array, which is the easiest way to pass
  multi-line markdown or mention tags:

    [
      {"old_str": "Owner: @name",
       "new_str": "Owner: <mention-user url=\"user://USER_UUID\"/>"},
      {"old_str": "- [ ] todo", "new_str": "- [x] todo",
       "replace_all_matches": true}
    ]

  Mention tags such as <mention-user url="user://UUID"/> become real
  mentions, and markdown such as **bold** becomes formatted text. Only
  one of --replace-file and --content-file can read stdin.

  Notion refuses an edit that would remove a child page or database
  unless you pass --allow-deleting-content. Ordinary blocks can be
  removed without it. Whole-page replacement is deliberately not
  offered.

  On success, ntn prints the page markdown Notion returns (use --json
  for the full response). If Notion truncated it, a warning goes to
  stderr.

  Exit statuses:

    0  The edit was applied.
    1  Any other failure: authentication, page not found, network.
    2  Invalid flag combination or unreadable input; nothing was sent.
    3  The page content did not match (a search string or selection
       was missing or ambiguous, or Notion refused the edit), and the
       page was not changed. stderr names each failing search string.

  On exit 3, re-read the page with "ntn page get PAGE --markdown" and
  redraft the edit; do not retry it unchanged.

  When one edit carries several replacements, ntn first checks every
  search string against the current page and sends nothing if any is
  missing or ambiguous, because Notion itself would silently skip an
  unmatched string when another replacement in the same request
  applies. A person changing one of those passages in the moment
  between that check and the edit can still cause that one replacement
  to be skipped; their text is never overwritten.

DELETING A PAGE

  ntn page delete PAGE_ID_OR_ALIAS [--yes]

  Moves a page or database row to Notion's trash. This is reversible:
  restore it from Notion's trash UI to recover its content. This command
  does not permanently erase the page or remove its aliases.

  An explicit UUID, page alias, or share URL is required. In a terminal,
  the stderr prompt names the retrieved title and canonical ID. Answer
  y or yes (case-insensitive) to proceed. Any other answer, blank input,
  or EOF cancels without changing the page and exits 0.

    ntn page delete mistaken-row
    ntn page delete mistaken-row --yes < /dev/null

  Without --yes, nonterminal stdin is refused with exit 1. --yes skips
  the prompt and never reads stdin. A successful update prints:

    Trashed page: TITLE (ID)

  An already-trashed page prints "Page already in trash: TITLE (ID)"
  and exits 0 without another update. Failures exit 1 and never print a
  successful trash message. Aliases still work after restoration.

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

  Repeating --prop for one property applies the assignments in
  order, each to the result of the one before, and sends one value
  for that property. Two += add both IDs; += then -= adds one and
  removes the other:

    ntn page set my-task --prop 'Blocked by+=a' --prop 'Blocked by+=b'

  Supported property types:

    select / status    Value must match a valid option name
    checkbox           true, false, yes, no, 1, 0
    number             Any numeric value (integer or decimal)
    date               ISO 8601 date (YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS)
    url / email        Any text value
    phone_number       Any text value
    title / rich_text  Any text value
    multi_select       Comma-separated option names
    relation          Comma-separated UUIDs or aliases
    people            Comma-separated user emails, UUIDs, or a mixture

  Read-only properties (formula, rollup, created_time, created_by,
  last_edited_time, last_edited_by, unique_id, verification) cannot
  be set and will produce an error message.

  People inputs accept UUIDs with 32 hexadecimal digits or the usual
  8-4-4-4-12 form. Emails match case-insensitively against person users
  visible to the integration; bots and users without visible emails
  cannot be matched by email. Use a UUID from "ntn user list" instead.
  Spaces around comma-separated entries are ignored. Missing or
  ambiguous emails, malformed IDs, and empty entries inside a nonempty
  list fail locally, before any property write or file upload.
  An empty or whitespace-only value clears the people property:

    ntn page set my-task --prop 'Stakeholders='

  These people rules also apply to "page create". The += and -=
  operators are supported only for relation properties, and repeated
  ones on the same relation apply in order.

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

API ERRORS

  Rejected Notion API requests print "Error: ntn: CODE: MESSAGE"
  on one stderr line, with a request ID when available, and exit 1.
  Response headers, cookies, and exception backtraces are omitted.
  "page edit" retains its specific usage and mismatch exit codes,
  2 and 3, described above.

INLINE BLOCK AND COMMENT TEXT

  Block text is plain by default. Opt into inline Markdown:

    ntn block add PAGE_ID --markdown '**bold** and *italic* with `code`'
    ntn block update BLOCK_ID --markdown '[link](https://example.com)'
    ntn comment add PAGE_ID --markdown '**bold** and *italic* with `code`'

  Block --markdown accepts one paragraph with links, annotations and
  the mention tags above. Wrapped lines and explicit hard breaks are
  allowed; headings, lists, tables and code fences are rejected.
  Supported blocks: paragraph, heading1/2/3, bulleted_list_item,
  numbered_list_item, to_do, toggle, quote and callout. Code, equations,
  media and other nontext blocks reject --markdown. Captions stay plain.
  Comments use Notion's inline Markdown parser, including mention tags.
  Without --markdown, Markdown punctuation stays literal.
  Block update replaces the whole text; prefer page edit's exact-match
  operations when other people may have changed the page.
