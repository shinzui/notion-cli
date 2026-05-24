---
id: 21
slug: user-listing-and-retrieval
title: "Add User Listing and Retrieval Commands"
kind: exec-plan
created_at: 2026-04-01T14:26:59Z
intention: "intention_01kn294mdcekts9rjj4er55s9z"
---


# Add User Listing and Retrieval Commands

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users of notion-cli can list every person and bot in their Notion workspace, retrieve details about a specific user by ID, and inspect the identity of the integration bot itself. This enables workspace administration workflows — finding who has access, looking up email addresses, or verifying which bot account is in use — directly from the terminal.

A user will be able to run `notion-cli user list` to see every workspace member, `notion-cli user get USER_ID` to retrieve a single user, and `notion-cli user me` to see the current bot identity. Each subcommand supports `--json` for machine-readable output.


## Progress

- [x] Create `src/NotionCli/Commands/User/Types.hs` with command and options types. (2026-04-01)
- [x] Create `src/NotionCli/Commands/User/Parser.hs` with optparse-applicative parsers. (2026-04-01)
- [x] Create `src/NotionCli/Commands/User/Print.hs` with human-readable and JSON output. (2026-04-01)
- [x] Create `src/NotionCli/Commands/User/Handler.hs` with command dispatch and API calls. (2026-04-01)
- [x] Create `src/NotionCli/Commands/User.hs` facade module re-exporting public API. (2026-04-01)
- [x] Register the `user` command in `src/NotionCli/Cli.hs`. (2026-04-01)
- [x] Add all new modules to `notion-cli.cabal` exposed-modules list. (2026-04-01)
- [x] Verify the project builds with `cabal build`. (2026-04-01)
- [x] Run `nix fmt` to format all code. (2026-04-01)
- [x] Create `help/users.md` help guide and register it in the Help handler. (2026-04-01)
- [x] Manual acceptance testing: `user list`, `user get`, `user me`, `--json` variants. (2026-04-01)


## Surprises & Discoveries

- The `id` field from `UserObject(..)` conflicts with `Prelude.id` when `DuplicateRecordFields` is enabled. Fixed by using `fromMaybe` instead of `maybe "(unnamed)" id` for the `name` field extraction in Print.hs.


## Decision Log

- Decision: Scope to three subcommands — `list`, `get`, and `me` — matching the three Notion Users API endpoints.
  Rationale: The notion-client library already exposes `listUsers`, `retrieveUser`, and `retrieveMyUser` in the Methods record. This is a clean 1:1 mapping with no additional client work required.
  Date: 2026-03-31

- Decision: The `user` command receives `Methods` but does not need `FzfConfig` or `ResolvedConfig` since user IDs are not aliasable resources.
  Rationale: Users are looked up by UUID directly. There is no alias resolution, database lookup, or fzf selector involved. This keeps the handler signature simple, matching the pattern used by the `search` command.
  Date: 2026-03-31

- Decision: Display person users with their email and bot users with their workspace name in human-readable output.
  Rationale: These are the most useful distinguishing fields. The UserObject type from `Notion.V1.Users` carries `person :: Maybe PersonUser` (which has an `email` field) and `bot :: Maybe BotUser` (which has a `workspaceName` field).
  Date: 2026-03-31


## Outcomes & Retrospective

All three subcommands (`user list`, `user get`, `user me`) are implemented and working with both human-readable and `--json` output. The `help users` topic is registered and displays correctly. The implementation follows the established command module pattern (Types/Parser/Print/Handler/facade) with no new dependencies.

Delivered in a single milestone as planned. The only minor surprise was a `Prelude.id` vs `UserObject.id` field name collision caused by `DuplicateRecordFields`, resolved by using `fromMaybe` instead of `maybe ... id`.


## Context and Orientation

The notion-cli project is a Haskell command-line tool (built with Cabal and Nix) that wraps the Notion API. It uses the `notion-client` library (a local dependency at version 0.6.0.0) for type-safe API bindings.

Every CLI command follows a consistent module layout under `src/NotionCli/Commands/<Name>/`:

- `Types.hs` — Data types for the command and its option records. Each command group has a sum type (e.g., `SearchCommand`, `CommentCommand`) with one constructor per subcommand, and each constructor wraps an options record.
- `Parser.hs` — `optparse-applicative` parsers producing the command type.
- `Handler.hs` — IO actions that call the Notion API via the `Methods` record and delegate to Print for output.
- `Print.hs` — Functions that format results for human-readable or JSON output.
- A facade module (e.g., `src/NotionCli/Commands/Search.hs`) that re-exports the command type, parser, and handler.

The top-level CLI dispatcher lives in `src/NotionCli/Cli.hs`. It defines a `Command` sum type, a `commandsParser` that registers subcommands via `optparse-applicative`, and a `handleCommand` function that pattern-matches on the command and delegates. Commands that need API access receive a `Methods` record from `Notion.V1`; commands that don't (like `help`, `config`, `completions`) are dispatched earlier.

The `Methods` record (defined in the notion-client library at `Notion.V1`) already contains three user-related methods:

    retrieveUser  :: UserID -> IO UserObject
    listUsers     :: Maybe Natural -> Maybe Text -> IO (ListOf UserObject)
    retrieveMyUser :: IO UserObject

The types are defined in `Notion.V1.Users`:

- `UserObject` has fields: `id` (UUID), `name` (Maybe Text), `avatarUrl` (Maybe Text), `type_` (UserType — either Person or Bot), `person` (Maybe PersonUser with an `email` field), `bot` (Maybe BotUser with `owner` and `workspaceName` fields), and `object` (ObjectType).
- `UserID` is an alias for `UUID` (from `Notion.V1.Common`), a newtype over `Text`.
- `ListOf a` (from `Notion.V1.ListOf`) is the standard paginated response envelope with fields `results` (Vector a), `nextCursor` (Maybe Text), and `hasMore` (Bool).

Pagination is handled by `NotionCli.Pagination.fetchAll`, which takes a function `Maybe Text -> IO (ListOf a)` and accumulates all pages into a single `Vector a`. This is used throughout the codebase (e.g., in the comment and search handlers) and will be used for `user list`.

Pretty-printing helpers live in `NotionCli.Pretty` and provide `bold`, `dim`, `sectionHeader`, and `putDim`. JSON output uses `aeson-pretty` for human-readable JSON formatting.

The help system uses embedded files from the `help/` directory. Each topic is registered in `src/NotionCli/Commands/Help/Handler.hs` with a Template Haskell `embedStringFile` call and added to the `helpTopics` list.


## Plan of Work

The work is a single milestone since all subcommands follow established patterns and share the same module set.


### Milestone 1: User Command with List, Get, and Me Subcommands

This milestone delivers the full `notion-cli user` command group. At the end, running `notion-cli user list` prints a table of all workspace members, `notion-cli user get UUID` shows details for one user, and `notion-cli user me` shows the current bot identity. Each subcommand accepts `--json` for raw JSON output. A `help users` topic documents all commands.

Start by creating the Types module. The command type `UserCommand` is a sum with three constructors: `UserList !UserListOpts`, `UserGet !UserGetOpts`, and `UserMe !UserMeOpts`. Each options record contains a `jsonOutput :: !Bool` field. `UserGetOpts` additionally has a `userId :: !Text` field for the user UUID argument.

Next, create the Parser module. The parser uses `subparser` with three `command` entries: `list`, `get`, and `me`. The `get` subcommand takes a positional `USER_ID` argument. All three accept a `--json` switch.

Then create the Print module. It needs six functions: `printUsers` and `printUsersJson` for the list, `printUser` and `printUserJson` for a single user, and the same pair reused for the `me` command. Human-readable output for a single user shows their name, type (person or bot), email (for persons), workspace name (for bots), and ID. The list output shows one line per user in a compact format: type tag, name, email or workspace name, and ID. JSON output serializes the user object with `aeson-pretty`.

Create the Handler module. It imports `Methods (..)` from `Notion.V1`, destructures the three user methods, and dispatches on the command constructor. For `UserList`, call `fetchAll` with a partial application of `listUsers methods` to paginate through all users. For `UserGet`, parse the text into a `UUID` and call `retrieveUser`. For `UserMe`, call `retrieveMyUser`.

Create the facade module `src/NotionCli/Commands/User.hs` re-exporting `UserCommand`, `userCommandParser`, and `handleUserCommand`.

Wire the command into `src/NotionCli/Cli.hs`: add a `User !UserCommand` constructor to the `Command` type, add it to `commandsParser` with prog description "Manage Notion users", and add the `User` case to `handleCommand`. Since user commands don't need fzf or config, the handler only receives `Methods`.

Add all five new modules to the `exposed-modules` list in `notion-cli.cabal`, maintaining alphabetical order within the NotionCli.Commands section.

Finally, create `help/users.md` with documentation for all three subcommands and register it in the help handler.

Acceptance: after building, `notion-cli user list` returns workspace members, `notion-cli user get <id>` returns a specific user, `notion-cli user me` returns the bot, and `--json` produces valid JSON for each. `notion-cli help users` displays the help guide.


## Concrete Steps

All commands are run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Build the project after all source changes:

    cabal build

Expected output ends with a line like:

    Building executable 'notion-cli' for notion-cli-0.1.0.0..

Format all code before committing:

    nix fmt

Test manually (requires a configured workspace with a valid Notion API token):

    cabal run notion-cli -- user list
    cabal run notion-cli -- user list --json
    cabal run notion-cli -- user get <SOME_USER_ID>
    cabal run notion-cli -- user get <SOME_USER_ID> --json
    cabal run notion-cli -- user me
    cabal run notion-cli -- user me --json
    cabal run notion-cli -- help users

Each human-readable invocation should print formatted output. Each `--json` invocation should print a valid JSON document. The help command should display the users help guide.


## Validation and Acceptance

Run `notion-cli user list`. You should see one line per workspace member in the format:

    [person]  Alice Smith  alice@example.com  aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee
    [bot]     My Integration  My Workspace  ffffffff-gggg-hhhh-iiii-jjjjjjjjjjjj

Run `notion-cli user list --json`. The output must be valid JSON, an array of user objects with keys `id`, `name`, `type`, and type-specific fields (`email` for persons, `workspace_name` for bots).

Run `notion-cli user get <id>` with a known user ID from the list output. It should show a multi-line detail view:

    Name:  Alice Smith
    Type:  person
    Email: alice@example.com
    ID:    aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee

Run `notion-cli user me`. It should show the bot user detail view with the integration name and workspace.

Run `notion-cli user get --json <id>` and `notion-cli user me --json`. Both should produce valid pretty-printed JSON.

Run `notion-cli help users`. It should display the embedded help guide text.

Run `notion-cli --help` and confirm "Manage Notion users" appears in the command list.


## Idempotence and Recovery

All steps are additive — new files and new entries in existing files. Re-running `cabal build` after any edit is safe. If a file is created with incorrect content, simply overwrite it. No migrations, no destructive operations.

If the build fails after editing `notion-cli.cabal`, check that all five module names are spelled correctly and appear in the `exposed-modules` list. If the build fails due to import errors, verify the notion-client version provides `Notion.V1.Users` exports as described above.


## Interfaces and Dependencies

The only library dependency used is `notion-client` (already at version 0.6.0.0 in the cabal file). No new dependencies are introduced.

From `notion-client`, import:

    Notion.V1           (Methods(..))
    Notion.V1.Users     (UserObject(..), UserType(..), PersonUser(..), BotUser(..), UserID)
    Notion.V1.Common    (UUID(..))
    Notion.V1.ListOf    (ListOf(..))

From the notion-cli project itself:

    NotionCli.Prelude
    NotionCli.Pretty          (bold, dim)
    NotionCli.Pagination      (fetchAll)
    Options.Applicative

At the end of this milestone, the following modules and their public interfaces must exist:

In `src/NotionCli/Commands/User/Types.hs`:

    data UserCommand = UserList !UserListOpts | UserGet !UserGetOpts | UserMe !UserMeOpts
    data UserListOpts = UserListOpts { jsonOutput :: !Bool }
    data UserGetOpts = UserGetOpts { userId :: !Text, jsonOutput :: !Bool }
    data UserMeOpts = UserMeOpts { jsonOutput :: !Bool }

In `src/NotionCli/Commands/User/Parser.hs`:

    userCommandParser :: Parser UserCommand

In `src/NotionCli/Commands/User/Print.hs`:

    printUsers :: Vector UserObject -> IO ()
    printUsersJson :: Vector UserObject -> IO ()
    printUser :: UserObject -> IO ()
    printUserJson :: UserObject -> IO ()

In `src/NotionCli/Commands/User/Handler.hs`:

    handleUserCommand :: Methods -> UserCommand -> IO ()

In `src/NotionCli/Commands/User.hs`:

    -- re-exports UserCommand, userCommandParser, handleUserCommand
