COMMAND ALIASES

  Command aliases are user-defined shortcuts that expand before
  argument parsing. Define them in your config file and use them
  like built-in commands.

  This is separate from resource aliases (notion-cli alias), which
  map names to Notion resource IDs.

DEFINING COMMAND ALIASES

  Add a command-alias block to your config file
  (~/.config/notion-cli/config.kdl):

    command-alias {
        pl "page list"
        pg "page get"
        cc "comment create"
    }

  Each entry maps a short name to a command expansion. The name is
  the alias, and the string argument is what it expands to.

HOW EXPANSION WORKS

  Only the first CLI argument is checked. If it matches an alias,
  the expansion replaces it and any remaining arguments are appended.

    notion-cli pl --database-id abc123
    =>  notion-cli page list --database-id abc123

    notion-cli pg my-page --json
    =>  notion-cli page get my-page --json

  Expansion is single-pass: aliases do not chain. If "a" expands to
  "b ..." and "b" is also an alias, "b" will not be expanded again.

BUILT-IN COMMAND PROTECTION

  Built-in commands (page, comment, alias, config, help) cannot be
  shadowed. If you define an alias with the same name as a built-in
  command, the built-in command always takes precedence.

LISTING COMMAND ALIASES

  To see your configured command aliases:

    notion-cli config aliases
