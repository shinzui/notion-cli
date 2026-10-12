USERS

  The "user" command lists and retrieves Notion workspace members,
  including both person users and bot integrations.

LISTING ALL USERS

  ntn user list

  Lists every person and bot in the workspace. Each line shows the
  user type, name, email (for persons) or workspace name (for bots),
  and their UUID.

  Use --json to get the output as a JSON array:

    ntn user list --json

GETTING A SPECIFIC USER

  ntn user get USER_ID

  Retrieves details for a single user by their UUID. Shows their
  name, type, email or workspace name, and ID.

  Use --json for raw JSON output:

    ntn user get aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee --json

CURRENT BOT IDENTITY

  ntn user me

  Shows the identity of the integration bot associated with the
  current API token. Useful for verifying which bot account is
  in use.

  Use --json for raw JSON output:

    ntn user me --json

PEOPLE PROPERTY INPUTS

  "page create" and "page set" accept a comma-separated mixture of
  person emails and user UUIDs for people properties. Emails match
  case-insensitively against all users visible to the integration.
  Missing or ambiguous matches fail before writes or uploads. Bots
  and people with no visible email require UUID input instead.
  UUID-only assignments do not request the users directory.
