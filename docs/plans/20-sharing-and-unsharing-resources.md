---
id: 20
slug: sharing-and-unsharing-resources
title: "Add sharing and unsharing of resources"
kind: exec-plan
created_at: 2026-03-31T15:26:45Z
intention: "intention_01kn278w8mef8agyxnfx4v8cj3"
provenance:
  revisions:
    - model: "gpt-5.6-sol"
      harness: "codex-cli"
      at: 2026-09-15T18:36:03Z
      mode: "update"
      note: "Retired the plan after rechecking the current official Notion API surface and notion-client 0.8."
---


# Add sharing and unsharing of resources

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, a user can share a Notion page or database with other workspace members directly from the command line, and revoke that access just as easily. They can also list who currently has access to a resource and at what level. The commands look like this:

    notion-cli share add PAGE_ID --user USER_ID --role editor
    notion-cli share remove PAGE_ID --user USER_ID
    notion-cli share list PAGE_ID

The user can also toggle public link sharing on a resource:

    notion-cli share public PAGE_ID --enable
    notion-cli share public PAGE_ID --disable

These commands accept aliases and Notion URLs in place of raw IDs, and support FZF-based interactive selection when no ID is provided, consistent with every other resource command in the CLI.


## Blocker: Notion API Does Not Expose Sharing Endpoints

As rechecked on 2026-09-15, the Notion REST API does not expose endpoints for programmatically
managing page or database permissions. There is no supported call to share a resource with a user,
revoke access, list resource permissions, or toggle public sharing. The current official API index
does expose Admin API permission-group management, but those endpoints manage workspace groups and
do not grant content access. The only content-sharing signal on page and database objects remains
the read-only `public_url` field.

The official capability documentation describes what an integration may do with content it can
access; it does not provide content-sharing operations. Workspace members still grant an
integration access through Notion rather than through a public content-permission endpoint.

The plan is retired rather than left indefinitely active. If Notion adds content-permission
endpoints, create a fresh ExecPlan from the released API contract; the speculative endpoint and
request shapes below must not be treated as an implementation contract.

Evidence refreshed on 2026-09-15:
- The official [API reference index](https://developers.notion.com/llms.txt) lists no page or database content-sharing, permission, or access-control endpoints.
- The official [page object reference](https://developers.notion.com/reference/page) documents `public_url` as response data rather than a writable sharing operation.
- The official [integration capabilities reference](https://developers.notion.com/reference/capabilities) covers read, update, insert, and user-information capabilities without adding content-permission management.
- The released `mori://shinzui/notion-client/packages/notion-client` 0.8.0.0 source has no sharing-related modules or methods in its `Methods` record.


## Progress

- [-] Research and speculative design closed with no implementation. {disposition=declined}
- [-] Waiting for an API announcement is not repository work and should not keep an ExecPlan active. {disposition=out-of-scope}
- [-] notion-client sharing bindings cannot be implemented without released endpoints. {disposition=out-of-scope}
- [-] The `share` command group cannot be implemented without released endpoints. {disposition=out-of-scope}
- [-] Help, completions, and end-to-end validation are closed with the unavailable feature. {disposition=out-of-scope}


## Surprises & Discoveries

- The Notion API has no page or database content-sharing endpoints as of the 2026-09-15 refresh. The webhook model does expose access-related response data, but the public API still provides no corresponding writable permission operation.
- The `publicUrl` field on `PageObject`, `DatabaseObject`, and `DataSourceObject` is read-only. There is no API to create or revoke public links.
- The `UserReference` type in notion-client only has `id` and `object` fields (no email). The `PersonUser` type has `email` but is only available via the full `UserObject` from the Users API. Sharing by email may require a user lookup step.


## Decision Log

- Decision: Create this plan as a forward-looking design document, blocked on Notion API support.
  Rationale: The user confirmed this approach. Rather than building workarounds (property-based access tracking, moving pages to shared spaces), we document the ideal design and wait for proper API support. This avoids building fragile abstractions that would be replaced.
  Date: 2026-03-31

- Decision: Model sharing as a top-level `share` command group (not a subcommand of `page` or `database`).
  Rationale: Sharing applies to multiple resource types (pages, databases, data sources). A dedicated `share` command group with a resource ID argument is more consistent than duplicating share subcommands under each resource type. The resource type can be inferred from the API response or specified explicitly if needed.
  Date: 2026-03-31

- Decision: Support four subcommands: `add`, `remove`, `list`, `public`.
  Rationale: These map cleanly to the expected API operations (grant access, revoke access, enumerate access, toggle public sharing). The names are short and verb-oriented, consistent with the CLI's existing style (e.g., `page get`, `page create`, `block append`).
  Date: 2026-03-31

- Decision: Use `--role` flag with values `viewer`, `commenter`, `editor` for the `add` subcommand.
  Rationale: These are the three permission levels Notion supports in its UI. The flag defaults to `viewer` to follow the principle of least privilege.
  Date: 2026-03-31


## Outcomes & Retrospective

No product behavior shipped because the required Notion content-permission API does not exist.
The 2026-09-15 refresh checked both the live official API index and released notion-client 0.8.0.0
source and found the same blocker. Keeping speculative request types active would invite an
implementation against invented contracts, so this plan is abandoned. A future API release should
start a new plan grounded in its actual endpoint, authorization, and idempotence semantics.


## Context and Orientation

The notion-cli project is a Haskell command-line tool that interacts with the Notion REST API. It lives at `/Users/shinzui/Keikaku/bokuno/notion-cli`. The project depends on the type-safe Servant bindings in `mori://shinzui/notion-client/packages/notion-client`.

Every command group in the CLI follows the same four-file pattern:

- `src/NotionCli/Commands/{Name}/Types.hs` defines a sum type for the command variants and option records for each variant. All fields use strict annotations (`!`). The command sum type is the public interface.
- `src/NotionCli/Commands/{Name}/Parser.hs` defines an optparse-applicative parser that produces the command sum type. The top-level parser uses `subparser` with one `command` per variant.
- `src/NotionCli/Commands/{Name}/Handler.hs` implements the IO actions. The handler function takes `FzfConfig`, `ResolvedConfig`, `Methods`, and the command type, then pattern-matches on each variant. It resolves IDs through `resolveWithFzf`, calls Notion API methods, and prints results.
- `src/NotionCli/Commands/{Name}.hs` is the module aggregator that re-exports the command type, parser, and handler.

The command is wired into the CLI at `src/NotionCli/Cli.hs` by adding a constructor to the `Command` sum type, a `command` entry in `commandsParser`, a case branch in `handleCommand`, and an import.

The alias system (`NotionCli.Alias`) maps short names to Notion UUIDs. The FZF integration (`NotionCli.Fzf.AliasSelector`) provides interactive selection when no ID is given on the command line. The `resolveWithFzf` function handles three cases: an explicit ID, alias lookup, or interactive FZF selection. The `ResourceType` enum in `NotionCli.Alias.Types` currently has four values: `PageResource`, `DatabaseResource`, `DataSourceResource`, `ViewResource`.

The notion-client library exposes a `Methods` record in `Notion.V1` containing all API methods. Each API resource has its own module under `Notion.V1.*` with types, JSON instances, and a Servant API type. Adding a new API resource means creating a new module, defining its types, defining the Servant routes, and wiring them into the composite API type and `Methods` record.


## Plan of Work

The work splits into two phases: adding sharing support to the notion-client library, then building the CLI commands on top.


### Milestone 1: Add sharing types and endpoints to notion-client

This milestone adds a new module `Notion.V1.Sharing` to the notion-client library. The exact types and endpoint shapes are speculative and must be verified against the actual Notion API documentation when sharing endpoints are released. The design below is based on the patterns of the existing Notion API and the three permission levels visible in the Notion UI.

At the end of this milestone, the notion-client library exposes sharing methods in its `Methods` record that the CLI can call. The milestone is independently verifiable: the new methods compile, the JSON serialization round-trips correctly, and a manual test against the live API succeeds.

Create `src/Notion/V1/Sharing.hs` in the notion-client library. This module defines the following types:

`Role` is a sum type with three constructors: `Viewer`, `Commenter`, and `Editor`. It represents the access level granted to a user. It derives `FromJSON` and `ToJSON` using lowercase constructor mapping.

`ShareRequest` is a record with two fields: `userId` of type `UserID` (from `Notion.V1.Users`) and `role` of type `Role`. It has a `ToJSON` instance. This is the request body for the "share resource" endpoint.

`Permission` is a record with fields: `userId` of type `UserID`, `role` of type `Role`, `userObject` of type `Maybe UserObject` (the full user info if the API returns it), and `sharedAt` of type `Maybe POSIXTime`. It has a `FromJSON` instance. This represents one entry in the list of who has access.

`PublicSharingUpdate` is a record with a single field `enabled` of type `Bool`. It has a `ToJSON` instance. This is the request body for toggling public sharing.

The Servant API type specifies four endpoint groups, all under the path prefix corresponding to the resource type. The exact paths depend on what Notion ships, but the expected shape is:

- `POST /v1/pages/:page_id/sharing` with a `ShareRequest` body, returning a `Permission`.
- `DELETE /v1/pages/:page_id/sharing/:user_id`, returning a success response.
- `GET /v1/pages/:page_id/sharing` with pagination parameters, returning a `ListOf Permission`.
- `PATCH /v1/pages/:page_id/sharing/public` with a `PublicSharingUpdate` body.

Wire these into the composite API type in `Notion/V1.hs` and add four new methods to the `Methods` record:

    sharePage :: PageID -> ShareRequest -> IO Permission
    unsharePage :: PageID -> UserID -> IO ()
    listPageSharing :: PageID -> Maybe Text -> Maybe Natural -> IO (ListOf Permission)
    updatePublicSharing :: PageID -> PublicSharingUpdate -> IO ()

If the API also supports sharing databases and data sources, add analogous methods. The speculative design assumes pages are the primary target, with databases following the same pattern.


### Milestone 2: Add `share` command group to notion-cli

This milestone creates the `src/NotionCli/Commands/Share/` directory with four files following the standard command pattern. At the end of this milestone, running `notion-cli share --help` shows the four subcommands, and each subcommand calls the corresponding notion-client method.

Create `src/NotionCli/Commands/Share/Types.hs` with the following types:

    data ShareCommand
        = ShareAdd !ShareAddOpts
        | ShareRemove !ShareRemoveOpts
        | ShareList !ShareListOpts
        | SharePublic !SharePublicOpts
        deriving stock (Show)

    data ShareAddOpts = ShareAddOpts
        { resourceId :: !(Maybe Text)
        , userId :: !Text
        , role :: !ShareRole
        }
        deriving stock (Show, Generic)

    data ShareRemoveOpts = ShareRemoveOpts
        { resourceId :: !(Maybe Text)
        , userId :: !Text
        }
        deriving stock (Show, Generic)

    data ShareListOpts = ShareListOpts
        { resourceId :: !(Maybe Text)
        , jsonOutput :: !Bool
        }
        deriving stock (Show, Generic)

    data SharePublicOpts = SharePublicOpts
        { resourceId :: !(Maybe Text)
        , enable :: !Bool
        }
        deriving stock (Show, Generic)

    data ShareRole = RoleViewer | RoleCommenter | RoleEditor
        deriving stock (Show)

Create `src/NotionCli/Commands/Share/Parser.hs` with a `shareCommandParser :: Parser ShareCommand` that defines four subcommands: `add`, `remove`, `list`, `public`. The `add` parser takes an optional positional resource ID, a required `--user` option, and an optional `--role` option defaulting to `viewer`. The `remove` parser takes an optional positional resource ID and a required `--user` option. The `list` parser takes an optional positional resource ID and a `--json` flag. The `public` parser takes an optional positional resource ID and mutually exclusive `--enable`/`--disable` flags.

Create `src/NotionCli/Commands/Share/Handler.hs` with a `handleShareCommand :: FzfConfig -> ResolvedConfig -> Methods -> ShareCommand -> IO ()` function. For the `add` subcommand, resolve the resource ID via `resolveWithFzf`, convert the `ShareRole` to the notion-client `Role` type, call `sharePage`, and print the result. For `remove`, resolve and call `unsharePage`. For `list`, resolve and call `listPageSharing` with pagination via `fetchAll`, then print in human or JSON format. For `public`, resolve and call `updatePublicSharing`.

Create `src/NotionCli/Commands/Share/Print.hs` with functions to format the permission list for human-readable output, showing each user's name (or ID if name unavailable), role, and shared-at timestamp.

Create `src/NotionCli/Commands/Share.hs` as the module aggregator re-exporting `ShareCommand`, `shareCommandParser`, and `handleShareCommand`.

Wire into `src/NotionCli/Cli.hs`: add `Share !ShareCommand` to the `Command` type, add a `command "share"` entry in `commandsParser` with progDesc "Manage sharing and permissions", add a `Share shareCmd -> handleShareCommand ...` branch in `handleCommand`, and add the import.

Register the new modules in `notion-cli.cabal` under the library's `exposed-modules` list:

    NotionCli.Commands.Share
    NotionCli.Commands.Share.Handler
    NotionCli.Commands.Share.Parser
    NotionCli.Commands.Share.Print
    NotionCli.Commands.Share.Types


### Milestone 3: Add help guide and shell completions

Create `help/sharing.md` with usage examples covering each subcommand, common workflows (share a page with a colleague, revoke access after a project ends, check who can see a page, make a page public for external review), and notes on permission levels.

Register the help topic in `src/NotionCli/Commands/Help/Handler.hs` so that `notion-cli help sharing` displays the guide.

Shell completions should work automatically through optparse-applicative's completion machinery once the parser is registered, but verify by running `notion-cli completions bash` and confirming the `share` subcommand and its children appear.


## Concrete Steps

All steps below are blocked on the Notion API adding sharing endpoints. When the blocker is lifted, verify the actual API shape and adjust the types and endpoints in Milestone 1 before proceeding.

Build and test after each milestone from the project root:

    cd /Users/shinzui/Keikaku/bokuno/notion-cli
    nix build

Run the test suite:

    nix build .#checks.aarch64-darwin.notion-cli-test

Format before committing:

    nix fmt

Expected output for help after Milestone 2:

    $ notion-cli share --help
    Usage: notion-cli share COMMAND
      Manage sharing and permissions

    Available commands:
      add                    Share a resource with a user
      remove                 Revoke a user's access to a resource
      list                   List who has access to a resource
      public                 Toggle public link sharing


## Validation and Acceptance

Because this plan is blocked on API availability, validation is speculative. When the API is available, the following scenarios must pass:

Scenario 1 (share and verify): Run `notion-cli share add PAGE_ID --user USER_ID --role editor`. Then run `notion-cli share list PAGE_ID`. The output must include the user with role "editor".

Scenario 2 (unshare and verify): Run `notion-cli share remove PAGE_ID --user USER_ID`. Then run `notion-cli share list PAGE_ID`. The user must no longer appear.

Scenario 3 (public toggle): Run `notion-cli share public PAGE_ID --enable`. Retrieve the page with `notion-cli page get PAGE_ID --json` and verify the `publicUrl` field is populated. Run `notion-cli share public PAGE_ID --disable` and verify `publicUrl` is null.

Scenario 4 (alias and FZF support): Run `notion-cli share list my-page-alias`. Verify it resolves the alias and lists sharing info. Run `notion-cli share list` with no argument and verify FZF opens for interactive selection.

Scenario 5 (default role): Run `notion-cli share add PAGE_ID --user USER_ID` without `--role`. Verify the user is added as "viewer" (the default).


## Idempotence and Recovery

The `share add` command should be idempotent: sharing a resource with a user who already has access at the same role should succeed without error (or update if the role differs). The `share remove` command should be idempotent: removing a user who does not have access should succeed without error (or return a clear message). The `share public` commands are inherently idempotent (enabling an already-enabled public link is a no-op).

If a sharing operation fails partway (e.g., network error), simply re-running the command should recover. No local state is mutated by sharing operations.


## Interfaces and Dependencies

The retired design would have required changes in `mori://shinzui/notion-client/packages/notion-client` before changing notion-cli. Any future replacement plan must re-check the latest released notion-client version and dependency bound rather than reuse the historical constraint from this plan.

In `src/Notion/V1/Sharing.hs`, define:

    data Role = Viewer | Commenter | Editor
    data ShareRequest = ShareRequest { userId :: UserID, role :: Role }
    data Permission = Permission { userId :: UserID, role :: Role, userObject :: Maybe UserObject, sharedAt :: Maybe POSIXTime }
    data PublicSharingUpdate = PublicSharingUpdate { enabled :: Bool }

In `src/Notion/V1.hs`, the speculative design proposed adding to `Methods`:

    sharePage :: PageID -> ShareRequest -> IO Permission
    unsharePage :: PageID -> UserID -> IO ()
    listPageSharing :: PageID -> Maybe Text -> Maybe Natural -> IO (ListOf Permission)
    updatePublicSharing :: PageID -> PublicSharingUpdate -> IO ()

In `src/NotionCli/Commands/Share/Handler.hs`, define:

    handleShareCommand :: FzfConfig -> ResolvedConfig -> Methods -> ShareCommand -> IO ()

In `src/NotionCli/Commands/Share/Print.hs`, define:

    printPermissions :: Vector Permission -> IO ()
    printPermissionsJson :: Vector Permission -> IO ()


Revision note (2026-09-15): Rechecked the official Notion API index and
`mori://shinzui/notion-client/packages/notion-client` 0.8.0.0. Retired the plan because content
sharing endpoints still do not exist, marked every proposed milestone closed with an explicit
disposition, and clarified that the endpoint shapes below are historical speculation only.
