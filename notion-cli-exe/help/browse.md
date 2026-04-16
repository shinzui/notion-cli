BROWSE

  The "browse" command opens a Notion page or database in the Notion
  desktop app when installed, falling back to your default web browser
  otherwise.

OPENING A PAGE OR DATABASE

  ntn browse PAGE_OR_DATABASE

  The argument can be a page or database alias (see "ntn help
  aliases"), a full 32-hex UUID, a hyphenated UUID, or a Notion share
  URL. Pages and databases use the same URL form in Notion, so a
  single invocation handles either:

    ntn browse weekly                                   # page alias
    ntn browse tasks                                    # database alias
    ntn browse 33299d8a-8dd8-8145-99ba-f6670eaf100d     # raw UUID
    ntn browse https://www.notion.so/workspace/Weekly-33299d8a8dd8814599baf6670eaf100d

  The resolved URL is of the form

    notion://www.notion.so/<32-hex-id>

  The "notion://" scheme is registered by the Notion desktop app on
  install, so the resource opens natively when the app is present.
  When the app is not installed the platform falls back to the browser.
  No Notion API call is made; browse reads only the local alias
  database.

INTERACTIVE SELECTION

  ntn browse

  When you omit the argument and fzf is installed, an interactive menu
  of page and database aliases in the current workspace appears.
  Select one with Enter to open it. See "ntn help fzf" for the
  interactive selection reference.

  Without fzf, an argument is required.

WORKSPACE

  Browse uses the same workspace resolution as every other command and
  offers page and database aliases from that workspace. Use
  --workspace or -w to target a different workspace. Data-source and
  view aliases are not offered: data sources are internal to
  databases, and views require a ?v= query parameter that browse does
  not synthesize.

RELATED

  ntn help aliases       Managing aliases for resource IDs
  ntn help fzf           Interactive selection with fzf
  ntn page get           Fetch and render a page in the terminal
  ntn database get       Fetch a database's metadata and data sources
