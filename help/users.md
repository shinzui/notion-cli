USERS

  The "user" command lists and retrieves Notion workspace members,
  including both person users and bot integrations.

LISTING ALL USERS

  notion-cli user list

  Lists every person and bot in the workspace. Each line shows the
  user type, name, email (for persons) or workspace name (for bots),
  and their UUID.

  Use --json to get the output as a JSON array:

    notion-cli user list --json

GETTING A SPECIFIC USER

  notion-cli user get USER_ID

  Retrieves details for a single user by their UUID. Shows their
  name, type, email or workspace name, and ID.

  Use --json for raw JSON output:

    notion-cli user get aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee --json

CURRENT BOT IDENTITY

  notion-cli user me

  Shows the identity of the integration bot associated with the
  current API token. Useful for verifying which bot account is
  in use.

  Use --json for raw JSON output:

    notion-cli user me --json
