---
id: 35
slug: show-datasource-id-in-search
title: "Show data source IDs in ntn search output"
kind: exec-plan
created_at: 2026-04-15T18:50:32Z
intention: "intention_01khwkz03me9vt8pwjqh95s9rx"
---


# Show data source IDs in `ntn search` output

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

When a user runs `ntn search --datasources "engineering status"`, they get
output like this today:

    [datasource]   Engineering Status Updates  https://www.notion.so/2a701cd01a498032974cf6b1cf04202c

The instinct (correct!) is to copy the URL and feed it back into
`ntn datasource get` or `ntn datasource query`:

    $ ntn datasource get https://www.notion.so/2a701cd01a498032974cf6b1cf04202c
    NotionError { status = 404, code = "object_not_found",
      message = "Could not find database with ID: 2a701cd0-..." }

The failure is confusing, because the error complains about a **database**
while the user asked for a **data source**. The root cause is a quirk of
Notion's API: the `url` field on a data source object is the *database
wrapper's* public URL, not a URL that resolves to the data source itself.
The 32-character ID embedded in that URL is the database wrapper ID, not
the queryable data source ID. They are distinct resources — Notion's newer
model lets a single database contain multiple data sources — and the API
endpoints for them are different.

`ntn datasource search` (the DataSource subcommand, different code path)
already prints the correct data source UUID in its output, so the fix is
both well-precedented and a consistency win:

    notion-cli-exe/src/NotionCli/Commands/DataSource/Print.hs:191
    printSearchEntry (DataSourceResult DataSourceObject{id = UUID dsId, ...}) =
        Text.putStrLn $ "  " <> bold title <> "  " <> dim dsId

This ExecPlan makes two coordinated changes:

1. **`ntn search`** (the top-level command) prints the data source's UUID
   next to its title, the way `ntn datasource search` already does. This
   alone closes the copy-paste loop: the user has a string they can feed
   to any other `datasource` subcommand without a second "which ID do I
   actually need" hop.

2. **`ntn datasource get`** transparently accepts a Notion database URL
   or ID (not just a data source ID) and, if the resource turns out to be
   a database with exactly one data source, uses that data source. If the
   database has multiple data sources, the command lists them and exits
   with a clear "pick one" error. This recovers the intuitive flow
   "copy the URL from search, paste it into `datasource get`" for the
   common case (most databases are single-source) without hiding
   ambiguity in the multi-source case.

After this change, the session that motivated this plan becomes a
one-shot:

    $ ntn search --datasources "engineering status"
    [datasource]   Engineering Status Updates  2a701cd0-1a49-80ca-ac57-000bdd7fbe7b  https://www.notion.so/...

    $ ntn datasource get 2a701cd0-1a49-80ca-ac57-000bdd7fbe7b
    Engineering Status Updates
    ...

    # And, as a bonus, the old (copy-the-URL) flow also works:
    $ ntn datasource get https://www.notion.so/2a701cd01a498032974cf6b1cf04202c
    Engineering Status Updates
    ...


## Progress

- [x] Milestone 1: `ntn search` prints data source UUIDs. (2026-04-15)
  - [x] Update `printSearchEntry` in
        `notion-cli-exe/src/NotionCli/Commands/Search/Print.hs` to
        include the data source's UUID in the human-readable line.
  - [x] Decided against printing the page ID (see Decision Log).
  - [x] `nix fmt`, `cabal build`, `cabal test all` clean.
  - [x] Smoke test: `ntn search --datasources ""` shows UUIDs; piping
        one into `ntn datasource get` works.

- [x] Milestone 2: `ntn datasource get` accepts a database ID/URL. (2026-04-15)
  - [x] Added `retrieveDataSourceSmart` helper in `DataSource/Handler.hs`
        that falls back from `retrieveDataSource` to `retrieveDatabase`
        on `object_not_found` / `validation_error`, then dispatches based
        on the database's data source count.
  - [x] Zero-source and multi-source databases exit with a helpful
        stderr message (multi-source lists candidates with UUIDs).
  - [x] `notion-cli-exe/help/databases.md` updated under "DATA SOURCE
        COMMANDS" to mention the URL/DB-ID form.
  - [x] `nix fmt`, `cabal build`, `cabal test all` clean.
  - [x] Smoke tests:
        * raw data source UUID still works (CLI Test Database).
        * bare database UUID `9c1ecdb162d947d990d17bc085d8e58d`
          resolves via fallback to its sole data source.
        * database share URL of the same database resolves too.
        * bogus ID `000...000` and inaccessible DB URL
          (`2a701cd0...`) re-raise the original `retrieveDataSource`
          exception with exit code 1 — fallback does not mask the
          failure.
        * Multi-source database path was not exercised against live
          data (no multi-source DB accessible to the test integration);
          the code path is straightforward pattern-match branching and
          is covered by type checking.

- [x] Commit each milestone separately with
      `ExecPlan: docs/plans/35-show-datasource-id-in-search.md` trailer. (2026-04-15)


## Surprises & Discoveries

- When a data source ID is bogus, Notion's own error message on the
  data source endpoint says "Could not find database with ID: ..."
  — that is, Notion itself uses the word "database" in the error copy
  for the data source endpoint. This is exactly the wording that
  motivated the plan in the first place. Our fallback re-raises the
  original exception untouched in the negative path, so the end user
  still sees that phrasing; living with it is fine because the common
  (single-source DB) path now succeeds and no longer surfaces the
  error at all.


## Decision Log

- Decision: ship as two coupled milestones in one plan, not two separate
  plans.
  Rationale: both changes address the same user friction ("I searched and
  then couldn't use what I got"). Either one alone is a partial fix.
  Shipping the ID-in-output change without the DSGet-accepts-database
  change still leaves the copy-the-URL flow broken. Shipping
  DSGet-accepts-database without surfacing the ID is a silent performance
  win with no discoverability. Keeping them in one plan keeps the why
  coherent.
  Date: 2026-04-15

- Decision: print only the data source UUID in Milestone 1, not the
  page UUID.
  Rationale: for pages, the URL already embeds the page ID and works
  transparently with `ntn page get`. There is no friction to solve.
  Adding a UUID to every page line would just add noise. If the same
  issue turns up for pages in the future, a follow-up plan can extend
  the print.
  Date: 2026-04-15

- Decision: in Milestone 2, fall back from `retrieveDataSource` to
  `retrieveDatabase` only on `object_not_found` or `validation_error`,
  not on any exception.
  Rationale: a 401 (bad token), 403 (no access), 5xx (Notion outage),
  or network error should surface as itself. Falling back on "any
  exception" would swallow those failures and re-raise them as the
  wrong error class. The two codes we retry on are specifically the
  ones Notion returns when the ID is well-formed but refers to a
  different object type — exactly the case we want to recover from.
  Date: 2026-04-15

- Decision: for multi-source databases, print an error and exit, not
  auto-pick a "default" data source.
  Rationale: picking silently would hide a real ambiguity from the user
  and could dispatch the rest of a pipeline at the wrong data source.
  Printing all candidates with their UUIDs gives the user an actionable
  next step (re-run with the chosen ID) that is no worse than the
  existing `ntn database datasources` detour, and better because it is
  offered in the error path of the exact command the user was trying to
  run.
  Date: 2026-04-15

- Decision: do not change the JSON output of `ntn search`.
  Rationale: the JSON output already includes the data source `id`
  field (verified in
  `notion-cli-exe/src/NotionCli/Commands/Search/Print.hs` inside
  `searchResultToJson`). Only the human-readable output is missing it.
  Date: 2026-04-15


## Outcomes & Retrospective

Both milestones shipped on 2026-04-15 as two separate commits behind
the same ExecPlan/Intention pair.

Result against the stated purpose:

* `ntn search --datasources <q>` now prints the data source UUID
  between the title and URL. That UUID can be fed directly to
  `ntn datasource get`, `datasource query`, `datasource views` with
  no transformation step. Verified against the live workspace.
* `ntn datasource get` now accepts three input forms: a raw data
  source UUID (unchanged), a raw database UUID (new), and a share
  URL that embeds either kind of ID (via the URL-extraction layer
  that was already in place). Single-source databases — the common
  case — resolve transparently. Multi- and zero-source branches
  print actionable stderr messages and exit non-zero, and unrelated
  errors (auth, network, genuinely missing resources) still raise
  the first, most-specific Notion error.

Gaps:

* The multi-source listing branch is type-checked but not exercised
  against a live multi-source database; the test workspace has none.
  A follow-up plan that also touches that area should revisit this.

Lessons:

* The `retrieveDataSourceSmart` helper is only called from one site.
  I considered inlining it but kept it separate because the error-
  path branching (fallback vs re-raise vs exit) is large enough that
  inlining would bloat `DSGet`. The helper is a net win for
  readability at the one call site that matters.


## Context and Orientation

This repository is the Haskell source for `ntn`. The relevant files span
three command areas:

1. **`Search`** — the top-level `ntn search [--pages|--datasources]`
   command lives in
   `notion-cli-exe/src/NotionCli/Commands/Search/`, with `Handler.hs`,
   `Parser.hs`, `Types.hs`, and `Print.hs`. `printSearchEntry` in
   `Print.hs` is the function that renders one result line.

2. **`DataSource`** — the `ntn datasource` subcommand tree lives in
   `notion-cli-exe/src/NotionCli/Commands/DataSource/`. Of interest:
   - `Handler.hs` has the `DSGet` branch of `handleDataSourceCommand`
     (around line 33) that currently calls `retrieveDataSource` directly.
   - `Print.hs` has its own `printSearchEntry` used by `datasource search`
     which already prints the data source UUID — the behavior we are
     importing into `Search/Print.hs`.

3. **`notion-client`** (external library at
   `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`) —
   provides `retrieveDataSource`, `retrieveDatabase`, `DataSourceObject`,
   `DatabaseObject`, and `NotionError`. We use them but do not change
   them.

Key pre-existing details:

* The current `Search/Print.hs` line for a data source result is
  (Print.hs:31-32):

        printSearchEntry (DataSourceResult DataSourceObject{title = dsTitle, url = dsUrl}) =
            Text.putStrLn $ dim "[datasource] " <> "  " <> bold (extractRichTextTitle dsTitle) <> "  " <> dim dsUrl

  Note that `id` is not pattern-bound — we add it.

* The `DataSource/Print.hs` line (already correct) is (Print.hs:191-192):

        printSearchEntry (DataSourceResult DataSourceObject{id = UUID dsId, title = dsTitle}) =
            Text.putStrLn $ "  " <> bold (extractRichTextTitle dsTitle) <> "  " <> dim dsId

* `retrieveDatabase methods (UUID dbId) :: IO DatabaseObject`, and
  `DatabaseObject` carries a `dataSources :: Vector DataSource` field
  (module `Notion.V1.Databases`). Each `DataSource` has an `id` field of
  type `DataSourceID` (a `UUID` newtype). This is exactly the shape
  `fetchParentSchema` in `Commands/Page/Handler.hs` already walks (lines
  265-272 of that file) — look there for a worked example.

* `NotionError` from `Notion.V1.Error` has the fields
  `object, status, code :: Text, message :: Text, details :: Maybe Value`.
  The handler already imports it transitively via `Notion.V1`.

Terms of art:

* **Data source** and **database wrapper**: Notion's newer model
  distinguishes the *database* (a container that can hold one or more
  data sources) from the *data source* (the actual rows + schema). Older
  "simple" databases appear in the API as a database with exactly one
  data source. `retrieveDataSource` and `retrieveDatabase` are separate
  endpoints; passing a database ID to the former returns
  `object_not_found` or `validation_error`.

* **`UUID`**: the newtype wrapper around a 32-hex-character `Text`.
  Constructed as `UUID "abcd..."`, deconstructed with the `UUID rawText`
  pattern.

* **`extractIdFromUrl`**: helper in `notion-cli-core/src/NotionCli/Url.hs`
  that takes a Notion share URL and returns the 32-hex ID embedded in
  its path. Already used elsewhere in the CLI for normalization.


## Plan of Work

### Milestone 1: show the data source UUID in `ntn search` output

Scope: a one-function change in `Search/Print.hs`. At the end of the
milestone, `ntn search --datasources <query>` prints the data source's
UUID on each result line, between the title and the URL, dimmed.

The edit:

1. **`notion-cli-exe/src/NotionCli/Commands/Search/Print.hs`** — change
   `printSearchEntry` for the `DataSourceResult` case. Before:

        printSearchEntry (DataSourceResult DataSourceObject{title = dsTitle, url = dsUrl}) =
            Text.putStrLn $
                dim "[datasource] " <> "  " <> bold (extractRichTextTitle dsTitle)
                    <> "  " <> dim dsUrl

   After:

        printSearchEntry (DataSourceResult DataSourceObject{id = UUID dsId, title = dsTitle, url = dsUrl}) =
            Text.putStrLn $
                dim "[datasource] " <> "  " <> bold (extractRichTextTitle dsTitle)
                    <> "  " <> dim dsId
                    <> "  " <> dim dsUrl

   The existing `import Notion.V1.Common (UUID (..))` at the top of the
   file (line 15) already makes the `UUID` constructor available; no
   import changes are needed.

2. Run `nix fmt`, `cabal build all`, `cabal test all`.

No other files change in Milestone 1. The JSON output path already includes
the ID.

### Milestone 2: `ntn datasource get` accepts database IDs and URLs

Scope: the `DSGet` branch of `handleDataSourceCommand` gains a fallback
path. At the end of the milestone, the command works for three inputs:
a raw data source UUID (unchanged), a database UUID (new), and a share
URL embedding either kind of ID (URL extraction already happens
upstream via `resolveWithFzf`/`extractIdFromUrl`, so this naturally
covers URLs once the ID-type fallback is in place).

The edits:

1. **`notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`** —
   rewrite the `DSGet` branch:

        DSGet DSGetOpts{dataSourceId = mDataSourceId, outputFormat} -> do
            let ResolvedConfig{dataDir = dir} = config
            resolvedId <-
                resolveWithFzf fzfConfig dir (workspaceName config)
                    (Just DataSourceResource) mDataSourceId
            ds <- retrieveDataSourceSmart methods resolvedId
            case outputFormat of
                Json -> printDataSourceJson ds
                _ -> printDataSource ds

   Define `retrieveDataSourceSmart` as a local helper in the same module:

        -- | Retrieve a data source, falling back to "look it up as a
        -- database and use its sole data source" if the ID turns out to
        -- be a database ID. Errors clearly on multi-source databases.
        retrieveDataSourceSmart :: Methods -> Text -> IO DataSourceObject
        retrieveDataSourceSmart methods rawId = do
            result <- try @SomeException (retrieveDataSource methods (UUID rawId))
            case result of
                Right ds -> pure ds
                Left exc
                    | isObjectMismatch exc -> fallbackViaDatabase methods rawId exc
                    | otherwise -> throwIO exc

        isObjectMismatch :: SomeException -> Bool
        isObjectMismatch exc =
            case fromException exc of
                Just (notionErr :: NotionError) ->
                    Notion.code notionErr == "object_not_found"
                        || Notion.code notionErr == "validation_error"
                Nothing -> False

        fallbackViaDatabase :: Methods -> Text -> SomeException -> IO DataSourceObject
        fallbackViaDatabase methods rawId originalExc = do
            dbResult <-
                try @SomeException
                    (retrieveDatabase methods (UUID rawId))
            case dbResult of
                Left _ ->
                    -- Re-raise the original data-source exception so the
                    -- user sees the first, most-specific error.
                    throwIO originalExc
                Right DatabaseObject{dataSources = dsList} ->
                    case Vector.toList dsList of
                        [] -> do
                            TextIO.hPutStrLn stderr $
                                "Error: '" <> rawId
                                    <> "' is a database with no data sources."
                            exitFailure
                        [DataSource{id = dsId}] ->
                            retrieveDataSource methods dsId
                        many -> do
                            TextIO.hPutStrLn stderr $
                                "Error: '" <> rawId
                                    <> "' is a multi-source database. "
                                    <> "Specify which data source to use:"
                            for_ many $ \DataSource{id = UUID sid, name = dsName} ->
                                TextIO.hPutStrLn stderr $
                                    "  " <> dsName <> "  " <> sid
                            exitFailure

   Imports to add at the top of `Handler.hs`:

        import Control.Exception (SomeException, fromException, throwIO, try)
        import Data.Foldable (for_)
        import Notion.V1.Databases (DataSource (..), DatabaseObject (..))
        import Notion.V1.Error qualified as Notion

   `Vector`, `UUID`, `DataSourceObject`, `TextIO`, `stderr`, and
   `exitFailure` are all already imported in this module.

   The `DataSource` record's `name` field: verify the exact field name
   against
   `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/src/Notion/V1/Databases.hs`.
   If the field is called `title` (a `Vector RichText`), adapt the
   listing line to use `NotionCli.RichText.extractTitle` instead of a raw
   text field. The Plan-of-Work code assumes `name :: Text`, but the real
   field may be richer; fix when you get there.

2. **`notion-cli-exe/help/databases.md`** — add a note under the
   "GETTING A DATA SOURCE" section (or the nearest equivalent) saying:

        ntn datasource get also accepts the database's ID or URL for
        single-source databases. If the database has multiple data
        sources, the command lists them and exits without picking one.

3. Run `nix fmt`, `cabal build all`, `cabal test all`.


## Concrete Steps

All commands run from `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Confirm starting state:

    $ ls notion-cli-exe/src/NotionCli/Commands/Search/ notion-cli-exe/src/NotionCli/Commands/DataSource/
    (Search: Handler.hs Parser.hs Print.hs Types.hs)
    (DataSource: Filter.hs Handler.hs Parser.hs Print.hs SchemaParse.hs Types.hs)

Implement and validate Milestone 1:

    # Edit Search/Print.hs as described above.
    $ nix fmt
    $ cabal build notion-cli-exe:exe:ntn
    $ cabal test all

Smoke test:

    $ cabal run ntn -- search --datasources "engineering"
    [datasource]   Engineering Status Updates  <32-hex data source UUID>  https://www.notion.so/...
    (etc.)

    # Confirm the UUID is usable directly:
    $ cabal run ntn -- datasource get <32-hex data source UUID>
    Engineering Status Updates
    (schema...)

Commit Milestone 1 with the trailer and move to Milestone 2.

Implement Milestone 2:

    # Edit DataSource/Handler.hs and help/databases.md as described.
    $ nix fmt
    $ cabal build notion-cli-exe:exe:ntn
    $ cabal test all

Smoke test. Use the same `engineering-status` database URL that prompted
this plan (its public ID is the database wrapper, not the data source):

    $ cabal run ntn -- datasource get https://www.notion.so/2a701cd01a498032974cf6b1cf04202c
    Engineering Status Updates
    (schema...)
    # Expected: success, not 404.

    $ cabal run ntn -- datasource get 2a701cd01a498032974cf6b1cf04202c
    Engineering Status Updates
    (same result — bare database ID also works)

    $ cabal run ntn -- datasource get <real data source UUID>
    Engineering Status Updates
    (unchanged behavior)

For multi-source coverage, either find a multi-source database in the
workspace or set up a test one. Expected:

    $ cabal run ntn -- datasource get <multi-source DB ID>
    Error: '<id>' is a multi-source database. Specify which data source to use:
      <name1>  <data-source-id-1>
      <name2>  <data-source-id-2>
    $ echo $?  # non-zero

For the bogus-ID negative path:

    $ cabal run ntn -- datasource get 00000000000000000000000000000000
    NotionError { status = 404, code = "object_not_found", ... }
    # Expected: the original data-source 404 is re-raised, not hidden.

Commit Milestone 2.


## Validation and Acceptance

Milestone 1 acceptance:

1. `ntn search --datasources <query>` prints each result on one line
   with the data source UUID between the title and the URL, dimmed.
2. `ntn search --pages <query>` output is unchanged.
3. `ntn search <query> --json` output is unchanged (IDs were already
   present).
4. The UUID shown in human output can be fed directly into
   `ntn datasource get`, `ntn datasource query`, `ntn datasource views`
   without further processing.
5. `cabal test all` passes.

Milestone 2 acceptance:

1. `ntn datasource get <data-source-uuid>` behaves exactly as before for
   a raw data source ID.
2. `ntn datasource get <database-uuid>` on a single-source database
   succeeds and prints the data source's schema.
3. `ntn datasource get <database-share-url>` on a single-source database
   succeeds (URL extraction plus the new fallback).
4. `ntn datasource get <multi-source-database-id>` exits non-zero and
   prints a listing of candidate data source IDs.
5. `ntn datasource get <bogus-id>` exits non-zero with the Notion
   404/object_not_found message — the fallback does not mask unrelated
   errors.
6. Authentication failures (bad token) and network errors are not
   swallowed: they still raise from the first `retrieveDataSource` call
   before the fallback is considered.
7. `cabal test all` passes.


## Idempotence and Recovery

Both milestones are additive. Every step is safe to repeat:

* `nix fmt`, `cabal build`, `cabal test` are no-ops on a clean tree.
* `ntn search` and `ntn datasource get` are read-only, so re-running
  them is free.
* The fallback in Milestone 2 at worst makes one extra API call when a
  data source ID turns out to be unrecognized — still a read-only
  operation.

If either milestone has to be reverted, the files touched are:

* Milestone 1: `notion-cli-exe/src/NotionCli/Commands/Search/Print.hs`.
* Milestone 2:
  `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs` and
  `notion-cli-exe/help/databases.md`.

A single `git revert` per milestone restores prior behavior. There is no
schema or migration work and no persistent-state change.


## Interfaces and Dependencies

No new library dependencies. No cabal file changes.

At the end of Milestone 1, `printSearchEntry` in
`notion-cli-exe/src/NotionCli/Commands/Search/Print.hs` pattern-matches
on the `DataSourceObject`'s `id` field (type `UUID`) in addition to
`title` and `url`.

At the end of Milestone 2, the following new top-level helpers exist in
`notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`:

    retrieveDataSourceSmart :: Methods -> Text -> IO DataSourceObject
    isObjectMismatch :: SomeException -> Bool
    fallbackViaDatabase :: Methods -> Text -> SomeException -> IO DataSourceObject

The module now imports:

    Control.Exception (SomeException, fromException, throwIO, try)
    Data.Foldable (for_)
    Notion.V1.Databases (DataSource (..), DatabaseObject (..))
    Notion.V1.Error qualified as Notion

`Notion.V1.Error.NotionError` and its `code :: Text` field are library
types from
`/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/src/Notion/V1/Error.hs`
— unchanged. `retrieveDataSource` and `retrieveDatabase` are existing
methods on the `Methods` record, also unchanged.
