BROWSE

  The "browse" command opens a Notion page in your default web browser.

OPENING A PAGE

  ntn browse PAGE_ID_OR_ALIAS

  The argument can be a page alias (see "ntn help aliases"), a full
  32-hex UUID, a hyphenated UUID, or a Notion share URL:

    ntn browse weekly
    ntn browse 33299d8a-8dd8-8145-99ba-f6670eaf100d
    ntn browse https://www.notion.so/workspace/Weekly-33299d8a8dd8814599baf6670eaf100d

  The resolved URL is of the form

    notion://www.notion.so/<32-hex-id>

  The "notion://" scheme is registered by the Notion desktop app on
  install, so the page opens natively when the app is present. When
  the app is not installed the platform falls back to the browser
  (which is cheap because Notion registers the same path under
  https://www.notion.so/...). No Notion API call is made; browse reads
  only the local alias database.

INTERACTIVE SELECTION

  ntn browse

  When you omit the argument and fzf is installed, an interactive menu
  of page aliases in the current workspace appears. Select one with
  Enter to open it in the browser. See "ntn help fzf" for the
  interactive selection reference.

  Without fzf, an argument is required.

WORKSPACE

  Browse uses the same workspace resolution as every other command and
  only offers page-kind aliases from that workspace. Use --workspace
  or -w to target a different workspace.

RELATED

  ntn help aliases       Managing aliases for resource IDs
  ntn help fzf           Interactive selection with fzf
  ntn page get           Fetch and render a page in the terminal
