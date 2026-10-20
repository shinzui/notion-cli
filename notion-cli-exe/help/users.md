USERS

  The "user" command lists and retrieves Notion workspace members,
  including both person users and bot integrations.

LISTING ALL USERS

  ntn user list

  Requires access to the users directory; PATs may be denied this endpoint.
  Lists every visible person and bot in the workspace. Each line shows the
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

CURRENT TOKEN IDENTITY

  ntn user me

  Shows the bot associated with the current token, including PATs.
  When Notion supplies a user owner, human output includes its user ID;
  JSON includes owner: {"type":"user","user":{"id":"..."}} alongside
  the existing bot id, type, name and workspace_name. Workspace owners
  and unknown owner variants are also retained in JSON.
  This does not list users. The bot and its owner are distinct identities;
  the bot name does not distinguish PATs from public integrations.

  Use --json for raw JSON output:

    ntn user me --json

PEOPLE PROPERTY INPUTS

  "page create" and "page set" accept a comma-separated mixture of
  person emails and user UUIDs for people properties. Emails match
  case-insensitively against all users visible to the integration.
  Missing or ambiguous matches fail before writes or uploads. Bots
  and people with no visible email require UUID input instead.
  UUID-only and empty assignments do not request the users directory.
  If directory access is denied, email input fails with a clear error
  before writes or uploads; use a known user UUID instead. PAT holders
  should not rely on "user list" to obtain one.

DISPLAY NAMES AND PAT CONFIGURATION

  Use the existing workspace "token" setting for a PAT. A matching
  workspace token takes precedence over NOTION_TOKEN.
  Human page/comment display uses cached names or UUIDs when the
  directory is restricted. Explicit "user list" and "user cache refresh"
  continue to report that restriction.

  New comments accept --display-as user|integration, overriding optional
  workspace comment-display-as "user" (or "integration"). When both are
  unset, Notion selects the label. Comment listing prefers the server
  display_name.resolved_name, while JSON retains the actual created_by
  ID and supplied display_name. Selecting a label does not override
  created_by or assign page authorship.
