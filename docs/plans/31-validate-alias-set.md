---
id: 31
slug: validate-alias-set
title: "Validate resources when setting aliases"
kind: exec-plan
created_at: 2026-04-14T00:41:52Z
---


# Validate resources when setting aliases

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, `ntn alias set KEY --page <ID>` writes an entry to the local alias database
without ever asking Notion whether that resource exists. If the user pastes the
wrong ID, mixes up `--page` with `--database`, or drops a character, the alias is
stored anyway. The mistake is only discovered later — often much later — when some
downstream command like `ntn page get KEY` fails with a 404 from the API, and the
user has to guess whether the alias is wrong, the ID is wrong, or the token is
wrong.

After this change, `ntn alias set` with a direct resource flag (`--page`,
`--database`, `--data-source`) will first call the corresponding Notion retrieve
endpoint and only write the alias to the local database if the fetch succeeds.
Search-driven aliases (`--search`) are already implicitly validated because their
IDs come straight from search results, so they are left unchanged.

You can see the new behavior working with two short sessions against any Notion
workspace where `ntn` is configured:

    # A real page ID for a page you can see:
    $ ntn alias set weekly --page 1234abcd5678ef901234abcd5678ef90
    Alias 'weekly' set -> page 1234abcd5678... (Weekly Notes)

    # A made-up ID:
    $ ntn alias set bogus --page 00000000000000000000000000000000
    Error: Notion rejected the resource lookup for '00000000000000000000000000000000'.
    The API responded with: Could not find page with ID: ...
    Alias 'bogus' was not saved. Use --no-validate to skip this check.
    $ ntn alias get bogus
    Alias 'bogus' not found in workspace '<ws>'.

The second command exits non-zero and leaves the alias database untouched. The
existing aliases for the workspace are not affected. A `--no-validate` escape
hatch is added for users who need to stage aliases offline or who know the ID is
good (for example, when scripting imports).

As a small bonus, the success message for direct-flag aliases now includes the
resolved title, matching the format that search-driven aliases already print.
This is information we now have in hand from the validation call, and it lets
users see at a glance that they pasted the right ID.


## Progress

- [x] Milestone 1: validation for direct-flag aliases landed, URL inputs normalized,
      success message includes title, `--no-validate` flag in place, help text updated,
      `nix fmt` + `cabal build` + `cabal test` all green. (2026-04-13)
  - [x] Added `skipValidation :: !Bool` to `AliasSetOpts` in
        `src/NotionCli/Commands/Alias/Types.hs`.
  - [x] Added the `--no-validate` switch to `aliasSetParser` in
        `src/NotionCli/Commands/Alias/Parser.hs`.
  - [x] Rewrote the `DirectSource` branch of `handleSet` in
        `src/NotionCli/Commands/Alias/Handler.hs` to normalize share URLs,
        call `withNotionClient` and dispatch on `ResourceType`, then print
        an enriched success message that includes the resolved title.
  - [x] Added `normalizeDirectRef` and `validateDirectResource` helpers in
        the same module. `validateDirectResource` catches `SomeException`
        (mirroring `src/NotionCli/Commands/Page/Print.hs`), prints a single
        "Alias was not saved. Use --no-validate to skip this check." line
        on any failure, and exits. The obsolete `refToTypeAndId` helper
        was deleted.
  - [x] Updated `help/aliases.md` with validation behavior, the
        `--no-validate` flag, the URL-normalization note, and a clarifying
        paragraph in the `--search` section.
  - [x] `nix fmt` clean. `cabal build notion-cli ntn` succeeds.
        `cabal test notion-cli-test` — all 63 tests pass.
  - [x] Smoke-tested parser wiring via `ntn alias set --help`, which now
        lists `--no-validate`. End-to-end validation against a live
        workspace is left for the user to run per the Validation and
        Acceptance section; no destructive changes were made to the local
        alias database during implementation.
  - [ ] Commit with an `ExecPlan:` trailer (pending user request).


## Surprises & Discoveries

(None yet.)


## Decision Log

- Decision: only validate `DirectSource` (the `--page` / `--database` /
  `--data-source` paths); leave `SearchSource` alone.
  Rationale: search results come from `Notion.V1.Search.parseSearchResults`, which
  already guarantees the resource exists and that its type matches what the
  parser produced. An extra fetch round-trip there would be pure latency with
  no information gained.
  Date: 2026-04-13

- Decision: add a `--no-validate` escape hatch rather than making validation
  unconditional.
  Rationale: there are legitimate offline workflows — staging aliases before
  flying, scripted setup from a known-good ID list, recovery scenarios where
  the token is temporarily broken. The cost of the flag is one line of parser
  code and one conditional in the handler, and `ntn alias import` already takes
  the same no-network posture for imported entries, so this keeps the two code
  paths consistent.
  Date: 2026-04-13

- Decision: normalize URL inputs to 32-hex IDs as part of the validation path,
  not as a separate preceding change.
  Rationale: `help/aliases.md` and the parser help text both advertise that
  `--page`/`--database`/`--data-source` accept "a Notion page ID or share URL",
  but today `refToTypeAndId` in `src/NotionCli/Commands/Alias/Handler.hs` simply
  returns the raw text. A share URL gets stored verbatim and the alias silently
  becomes unusable. Validation is the first place that would actually notice —
  `retrievePage` on a URL returns a 404 — so handling normalization here both
  fixes the latent bug and avoids a second pass. The unrelated existing path
  through `resolveIdOrAlias` already has this logic for reads; the new helper
  mirrors it for writes.
  Date: 2026-04-13

- Decision: treat any validation failure (404, 401, 500, network) as fatal for
  the `set` operation instead of distinguishing "definitely missing" from
  "temporarily unreachable".
  Rationale: the user's intent with `alias set` is always "record this resource
  for later". If we cannot confirm the resource exists at the moment of the
  call, the safest default is to refuse and point the user at `--no-validate`.
  Trying to classify errors would introduce subtle branches and still leave
  uncertainty for the user.
  Date: 2026-04-13

- Decision: include the resolved title in the success message for direct-flag
  aliases, matching the format search-driven aliases already use.
  Rationale: validation calls return a full page/database/data-source object
  anyway, so we have the title for free. Showing it confirms to the user that
  the ID they pasted points at the thing they expected — a cheap sanity check
  that is already proven useful in the search path.
  Date: 2026-04-13


## Outcomes & Retrospective

Milestone 1 landed as a single focused edit across the three alias command
files plus `help/aliases.md`. The final shape matches the original plan
exactly — no scope drift — with two small implementation notes worth
recording for future contributors:

* `Control.Exception` is not re-exported from `NotionCli.Prelude`, so the
  handler imports `SomeException` and `try` directly, matching the
  precedent in `src/NotionCli/Commands/Page/Print.hs`. The plan assumed a
  prelude re-export; the code now uses the explicit import.
* `DatabaseObject` (from `Notion.V1.Databases`) and `DataSourceObject`
  (from `Notion.V1.DataSources`) both carry their title as
  `Vector RichText`, so the same `NotionCli.RichText.extractTitle` helper
  works for both. No `Maybe` unwrapping is needed on the `retrieve*`
  result type, only on the nested fields that this code does not touch.

The error message format chosen is:

    Error: Notion rejected the page lookup for '<id>'.
      <Haskell Show of the SomeException>
    Alias was not saved. Use --no-validate to skip this check.

This is intentionally verbose on the second line because the underlying
exception is usually a `ClientError` (Servant) or a `NotionError`, and
showing the raw `Show` instance gives the user enough to diagnose without
having to guess whether the failure was authentication, network, or a
genuine 404. If the `Show` output turns out to be too noisy in practice,
a future iteration can parse `NotionError` explicitly via
`Notion.V1.Error.parseNotionError` — the hook is already in the library.


## Context and Orientation

This repository is a Haskell command-line tool called `ntn` that talks to the
Notion API. It is built with Cabal, formatted with `nix fmt`, and the test suite
runs under `tasty`. The entry point is `app/Main.hs`, which dispatches to a
tree of per-command handlers under `src/NotionCli/Commands/<Area>/Handler.hs`.
Each handler module pairs with a parser module that builds an `optparse-applicative`
`Parser` and a types module that holds the plain option records.

Aliases are a local feature: the CLI keeps a SQLite database mapping a short
user-chosen key to a Notion resource ID (a page, database, data source, or view)
within a given workspace. The alias database lives in `~/.local/share/ntn/aliases.db`
by default and is managed through `NotionCli.Alias.Db` (file-based API over
`direct-sqlite`). Writing an alias is done by `setAlias`; reading by `getAlias`;
listing by `listAliases`. None of those database functions do any network I/O,
which is exactly the behavior we want to keep for everything that does not
explicitly opt into validation.

The files most relevant to this plan are:

* `src/NotionCli/Commands/Alias/Types.hs` — defines the `AliasSetOpts` record,
  the `ResourceRef` sum (`PageRef`, `DbRef`, `DsRef`), and the `ResourceSource`
  wrapper that separates `DirectSource` from `SearchSource`.
* `src/NotionCli/Commands/Alias/Parser.hs` — defines `aliasSetParser`, which
  builds `AliasSetOpts` from command-line flags. This is where the new
  `--no-validate` switch is added.
* `src/NotionCli/Commands/Alias/Handler.hs` — defines `handleSet`, which is the
  current un-validated write path for direct-flag aliases (lines 53-69 in the
  file as of this writing). `handleSetFromSearch` handles the search path and
  is left alone.
* `src/NotionCli/Commands/Alias/Handler.hs`, function `refToTypeAndId` — maps
  `PageRef`/`DbRef`/`DsRef` to a `(ResourceType, Text)` pair and is currently
  a trivial projection with no normalization.
* `src/NotionCli/Url.hs` — `looksLikeNotionUrl` and `extractIdFromUrl` are the
  existing helpers for recognizing and unwrapping share URLs. They are already
  used by `src/NotionCli/Alias/Resolve.hs` on the read path.
* `src/NotionCli/Config.hs` — defines `withNotionClient`, which takes a
  `ResolvedConfig` and a continuation `(Methods -> IO a)`. This is how all the
  other handlers get a `Methods` record to call the Notion API.

Terms of art:

* **`Methods`** — a record from the `notion-client` library (provided by
  `shinzui/notion-client`, source at
  `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`) whose fields
  are monomorphic `IO` actions that call specific Notion API endpoints. The
  fields relevant to this plan are `retrievePage :: PageID -> IO PageObject`,
  `retrieveDatabase :: DatabaseID -> IO DatabaseObject`, and
  `retrieveDataSource :: DataSourceID -> IO DataSourceObject`. Each ID type is
  a newtype over `UUID` (which in turn wraps `Text`), so you construct them
  with `UUID "1234..."`.
* **`NotionError`** — an exception type defined in
  `Notion.V1.Error` (library source at
  `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/src/Notion/V1/Error.hs`).
  It has `object`, `status`, `code`, `message`, and `details` fields, and is
  thrown from the retrieve methods on Notion API error responses. The existing
  codebase catches it with `try @SomeException` in
  `src/NotionCli/Commands/Page/Print.hs` at `fetchRelatedPageTitle`. We follow
  the same pattern.
* **`ResolvedConfig`** — the record built by `NotionCli.Config.resolveConfig`
  that holds the current workspace name, token, data directory, and base URL.
  `handleSet` already has one in scope.
* **`withAliasDb`** — opens the SQLite database at the computed path and runs
  a continuation with a connection. Used by `setAlias`.
* **"Direct-flag alias"** — throughout this plan, shorthand for an `ntn alias set`
  invocation that uses `--page`, `--database`, or `--data-source` (the
  `DirectSource` branch of `ResourceSource`), as opposed to `--search`.
* **"Validation"** — in this plan, specifically means "call the corresponding
  `retrieve*` method and check that it returns without throwing". It does not
  mean local syntactic validation of the ID (that already happens implicitly
  through UUID heuristics on the read path).

The plan touches exactly the alias command area. Nothing outside
`src/NotionCli/Commands/Alias/` and `help/aliases.md` needs to change.


## Plan of Work

The work is a single narrow milestone because the change is confined to one
command and has no migration or schema implications.

### Milestone 1: validate direct-flag alias set

The scope is the `handleSet` function in `src/NotionCli/Commands/Alias/Handler.hs`
and the two small support files for its types and parser. At the end of the
milestone, running `ntn alias set KEY --page <ID>` against a valid ID prints a
success message that includes the resource title, running it against an invalid
ID prints a descriptive error and leaves the alias database untouched, and
`ntn alias set KEY --page <ID> --no-validate` restores the old behavior so
offline workflows still work.

The edits, in order:

1. In `src/NotionCli/Commands/Alias/Types.hs`, add `skipValidation :: !Bool`
   as the last field of `AliasSetOpts`. The derived `Show` instance updates
   automatically. No changes are needed to any other record in that file; the
   `ResourceRef` and `ResourceSource` types are unchanged.

2. In `src/NotionCli/Commands/Alias/Parser.hs`, extend `aliasSetParser` with a
   `switch` for `--no-validate`. The existing parser is built with
   `AliasSetOpts <$> ... <*> resourceSourceParser <*> optional (...)`. Add a
   fourth applicative argument:

       <*> switch (long "no-validate" <> help "Skip the Notion API check that confirms the resource exists")

3. In `src/NotionCli/Commands/Alias/Handler.hs`, replace the body of the
   `DirectSource` branch of `handleSet` so that it:

   a. Unpacks `resourceRef` into a `(ResourceType, Text)` pair using a new
      helper `normalizeDirectRef :: ResourceRef -> (ResourceType, Text)` that
      extends `refToTypeAndId` with URL normalization: if the input passes
      `NotionCli.Url.looksLikeNotionUrl`, run `extractIdFromUrl` and fall back
      to the raw text (so we can emit a clear error if extraction fails
      downstream); otherwise use the raw text. The existing `refToTypeAndId`
      is either updated in place or replaced by `normalizeDirectRef` — prefer
      replacement to keep a single mapping.

   b. Checks the `KEY` argument requirement (same logic as today).

   c. If `skipValidation` is `False`, opens a Notion client with
      `withNotionClient config $ \methods -> ...` and dispatches on the
      `ResourceType`:

           PageResource ->
               validateAndFetchTitle methods "page" resId $ \pid -> do
                   page <- retrievePage methods pid
                   pure (pageTitleFromObject page)
           DatabaseResource -> ...
           DataSourceResource -> ...

      The `validateAndFetchTitle` helper catches `SomeException`, prints a
      specific error message referencing the resource ID and the underlying
      cause, and exits `exitFailure`. For `ViewResource` — which cannot be
      produced by any `ResourceRef` constructor today — add a `case` arm that
      raises a clear internal error, so that if the parser is ever extended
      without updating the handler the failure is loud and obvious. Use
      `PageID`, `DatabaseID`, `DataSourceID` from `Notion.V1.Common` (they
      are `type` aliases for `UUID`, so `UUID` wrapping is what the caller
      needs).

   d. Takes the `title` returned by validation and prints the enriched success
      message:

           Text.putStrLn $
               "Alias " <> bold ("'" <> k <> "'") <> " set -> "
               <> resourceTypeToText resType <> " "
               <> dim (Text.take 12 resId <> "...")
               <> " (" <> title <> ")"

      This mirrors the format already used by `handleSetFromSearch`.

   e. If `skipValidation` is `True`, skip the `withNotionClient` call and the
      title fetch entirely, then print the original, shorter success message:

           "Alias 'k' set for workspace 'ws'."

      so that the offline path is textually distinguishable and does not lie
      about a title it never fetched.

   f. In all cases, `setAlias` is called with the normalized `resId`, not the
      raw input.

4. Add a local helper `pageTitleFromObject :: PageObject -> Text` that reuses
   `extractPageTitleFromProps` (already in this module) — or, more simply,
   inline the call, since the function is only needed at one site.

5. Add or reuse a local helper to extract titles from `DatabaseObject` and
   `DataSourceObject`. For `DataSourceObject`, the existing code in
   `searchResultInfo` already demonstrates `DataSourceObject{title = dsTitle}`
   feeding `extractTitle`. For `DatabaseObject`, look at
   `src/NotionCli/Commands/Database/Print.hs` — `DatabaseObject{title = dbTitle}`
   also uses `extractTitle`. Both types expose a `title` field holding rich
   text.

6. Update `help/aliases.md`:

   * In the "CREATING AN ALIAS" section, add a short paragraph explaining that
     `alias set` now validates the resource by calling Notion before the alias
     is written, and that the command exits non-zero without writing on
     failure.
   * Document `--no-validate` as an escape hatch for offline or scripted use.
   * Clarify that `--search`-based aliases are already validated because they
     come from search results.

7. Run `nix fmt`, `cabal build all`, and `cabal test all`. All three must
   succeed with no warnings specific to the edited files. Fix any issues
   surfaced by the formatter or the compiler before committing.

8. Commit with a message that explains the user-visible change and include an
   `ExecPlan:` trailer pointing at `docs/plans/31-validate-alias-set.md`.


## Concrete Steps

All commands are run from the repository root,
`/Users/shinzui/Keikaku/bokuno/notion-cli`.

Read the current state of the three alias command files before editing:

    $ ls src/NotionCli/Commands/Alias/
    Handler.hs  Parser.hs  Types.hs

Make the edits described in the Plan of Work, then run the formatter and build:

    $ nix fmt
    $ cabal build all
    $ cabal test all

Expected output for the build is a successful `Linking .../ntn` line. Expected
test output ends with a tasty summary of the form `All N tests passed (0.0s)`.

Manual end-to-end check against a workspace. Replace `<REAL_PAGE_ID>` with the
32-hex UUID of a page you can access, `<REAL_DB_ID>` similarly, and
`<BOGUS_ID>` with `00000000000000000000000000000000`:

    $ cabal run ntn -- alias set valid-page --page <REAL_PAGE_ID>
    Alias 'valid-page' set -> page <first-12>... (<the page's title>)

    $ cabal run ntn -- alias set valid-db --database <REAL_DB_ID>
    Alias 'valid-db' set -> database <first-12>... (<the database's title>)

    $ cabal run ntn -- alias set invalid --page <BOGUS_ID>
    Error: Notion rejected the resource lookup for '<BOGUS_ID>'.
    ...
    Alias 'invalid' was not saved. Use --no-validate to skip this check.
    $ echo $?
    1

    $ cabal run ntn -- alias get invalid
    Alias 'invalid' not found in workspace '<ws>'.

Confirm the `--no-validate` escape hatch writes without calling the API by
temporarily setting `NOTION_TOKEN` to an invalid value (or simply trusting the
flag — the code path is unreachable to the network):

    $ NOTION_TOKEN=bogus cabal run ntn -- alias set staged --page <BOGUS_ID> --no-validate
    Alias 'staged' set for workspace '<ws>'.
    $ cabal run ntn -- alias remove staged

Also exercise URL normalization with a real share URL for a page you can
access. The URL form is `https://www.notion.so/Workspace/Title-Slug-<32-hex>`:

    $ cabal run ntn -- alias set from-url --page 'https://www.notion.so/Workspace/Some-Title-<REAL_PAGE_ID>'
    Alias 'from-url' set -> page <first-12>... (<the page's title>)
    $ cabal run ntn -- alias get from-url

The `alias get` output should show the 32-hex `Resource ID:` with no URL
fragments. Clean up the test aliases at the end:

    $ cabal run ntn -- alias remove valid-page
    $ cabal run ntn -- alias remove valid-db
    $ cabal run ntn -- alias remove from-url


## Validation and Acceptance

Acceptance is a set of behaviors a human can observe with the commands listed
in Concrete Steps:

1. `ntn alias set KEY --page <valid-id>` writes the alias and prints a success
   line that includes the resolved page title.
2. `ntn alias set KEY --page <invalid-id>` exits with a non-zero status, prints
   an error message that names both the ID and the underlying Notion error,
   and leaves the alias database unchanged (`ntn alias get KEY` immediately
   after reports the alias as missing).
3. `ntn alias set KEY --database <page-id>` — i.e., passing a page ID under the
   `--database` flag — fails for the same reason, because `retrieveDatabase`
   refuses a non-database UUID. This demonstrates that validation also guards
   against type confusion.
4. `ntn alias set KEY --page <valid-id> --no-validate` writes the alias with
   no API call, prints the legacy short success message, and succeeds even
   when `NOTION_TOKEN` is set to an invalid value.
5. `ntn alias set KEY --page <share-url>` resolves the URL to its 32-hex ID,
   validates it, writes the alias, and stores only the canonical ID (not the
   URL) in the database. `ntn alias get KEY` reports the 32-hex ID under
   `Resource ID:`.
6. `ntn alias set --search "Some Title"` continues to work exactly as before,
   including with `--pick`, and still does not make an additional retrieve
   call beyond the search request it already performs.

In addition, the automated test suite must continue to pass:

    $ cabal test all

The existing tests under `test/NotionCli/UrlTest.hs` and
`test/NotionCli/Commands/DataSource/FilterTest.hs` have nothing to do with the
alias handler and should be unaffected by this change. No new pure-Haskell
tests are strictly required because the new logic is a direct composition of
already-tested URL handling and already-tested Notion client methods; the
behavioral guarantees above are verified manually.


## Idempotence and Recovery

The edits are purely additive to the handler. Every step in Concrete Steps is
safe to repeat:

* Running `nix fmt` and `cabal build` repeatedly is a no-op once the code is
  in a good state.
* `ntn alias set KEY ...` is already defined to update an existing alias under
  the same key, so re-running it with the same inputs produces the same final
  state.
* If a validation fetch succeeds but `setAlias` then fails for some local
  reason (disk full, database locked), the database is unchanged — because the
  fetch is performed before `setAlias` is called, there is no partial write.
* If the implementation has to be reverted, the only files touched are
  `src/NotionCli/Commands/Alias/Handler.hs`,
  `src/NotionCli/Commands/Alias/Parser.hs`,
  `src/NotionCli/Commands/Alias/Types.hs`, and `help/aliases.md`. A single
  `git revert` of the implementing commit restores the previous behavior.
  There is no database schema change and no migration to undo.


## Interfaces and Dependencies

The change depends only on libraries and modules already in use by this
handler:

* `Notion.V1 (Methods (..))` — already imported in
  `src/NotionCli/Commands/Alias/Handler.hs`. The specific fields used are
  `retrievePage`, `retrieveDatabase`, and `retrieveDataSource`.
* `Notion.V1.Common (UUID (..))` — already imported. Used to construct the
  `PageID`, `DatabaseID`, and `DataSourceID` that the retrieve methods take.
* `Notion.V1.Pages (PageObject (..))` — already imported. Used to pattern-match
  on the result of `retrievePage`.
* `Notion.V1.DataSources (DataSourceObject (..))` — already imported. The
  `title` field is needed for the success message.
* `Notion.V1.Databases (DatabaseObject (..))` — **not yet** imported in this
  module. Add the import. The field required is `title` (rich text). See
  `src/NotionCli/Commands/Database/Print.hs` for an existing usage example.
* `Control.Exception (SomeException, try)` via `NotionCli.Prelude` — the
  `Prelude` re-exports these, as evidenced by
  `src/NotionCli/Commands/Page/Print.hs`, which uses `try @SomeException`.
* `NotionCli.Config (withNotionClient)` — already imported.
* `NotionCli.Url (extractIdFromUrl, looksLikeNotionUrl)` — **not yet** imported
  in this module. Add the import.
* `NotionCli.RichText (extractTitle)` — already imported. Reused for database
  and data-source titles.

At the end of the milestone, the following names and signatures must exist in
`src/NotionCli/Commands/Alias/Handler.hs`:

    normalizeDirectRef :: ResourceRef -> (ResourceType, Text)

    validateDirectResource
        :: Methods
        -> ResourceType
        -> Text        -- canonical (normalized) resource ID
        -> IO Text     -- returns the resolved title, or exits on failure

    handleSet :: FzfConfig -> ResolvedConfig -> AliasSetOpts -> IO ()

And in `src/NotionCli/Commands/Alias/Types.hs`:

    data AliasSetOpts = AliasSetOpts
        { key :: !(Maybe Text)
        , resourceSource :: !ResourceSource
        , description :: !(Maybe Text)
        , skipValidation :: !Bool
        }

And in `src/NotionCli/Commands/Alias/Parser.hs`, `aliasSetParser` must produce
an `AliasSetOpts` whose `skipValidation` field is controlled by a
`--no-validate` switch.

No new packages are added to `notion-cli.cabal`.
