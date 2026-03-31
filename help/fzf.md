INTERACTIVE SELECTION WITH FZF

  When fzf (https://github.com/junegunn/fzf) is installed, notion-cli
  can present an interactive fuzzy finder for selecting resources. Any
  command that takes a resource ID or alias as a positional argument
  can be run without that argument — an fzf picker appears showing
  your configured aliases, and selecting one proceeds with the command.

INSTALLING FZF

  macOS:    brew install fzf
  Linux:    apt install fzf  (or your package manager)
  General:  https://github.com/junegunn/fzf#installation

  No configuration is needed. notion-cli detects fzf automatically.

SUPPORTED COMMANDS

  The following commands support interactive selection:

    notion-cli page get
    notion-cli database get
    notion-cli database datasources
    notion-cli datasource get
    notion-cli datasource query
    notion-cli datasource views
    notion-cli view get
    notion-cli view create
    notion-cli view update
    notion-cli view delete
    notion-cli comment list
    notion-cli alias get
    notion-cli alias remove

  Each command can still be used with an explicit ID or alias:

    notion-cli page get my-alias
    notion-cli page get abc123def456...

  The fzf picker only appears when the argument is omitted.

HOW IT WORKS

  When you omit the resource ID argument, notion-cli:

  1. Loads your configured aliases for the current workspace
  2. Filters them to the relevant resource type (e.g., page aliases
     for page commands, database aliases for database commands)
  3. Presents them in an fzf picker
  4. Uses your selection to proceed with the command

  For alias get and alias remove, all aliases are shown regardless
  of type.

CONTROLS

  Type to fuzzy search through aliases.
  Use arrow keys or Ctrl-J/K to navigate.
  Press Enter to select.
  Press Escape or Ctrl-C to cancel.

  If only one alias matches, it is auto-selected.

FALLBACK BEHAVIOR

  If fzf is not installed, omitting the resource ID argument prints
  an error message with usage instructions.

  If no aliases of the relevant type exist, the picker exits
  immediately with a message suggesting how to create an alias.

  All commands continue to work with explicit arguments regardless
  of whether fzf is installed.

PIPELINE SUPPORT

  fzf can read user input from /dev/tty even when stdin is piped,
  so interactive selection works inside shell pipelines.
