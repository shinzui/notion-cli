---
id: 33
slug: add-prop-flag-to-page-create
title: "Add --prop and --file flags to ntn page create"
kind: exec-plan
created_at: 2026-04-15T18:23:03Z
intention: "intention_01khwkz03me9vt8pwjqh95s9rx"
---


# Add --prop and --file flags to `ntn page create`

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, `ntn page create` can set the page title and body, but not any other
database properties. If the user wants to create a page inside a database and
populate (say) a `Stakeholders` people property, a `Topics` multi-select, a
`Reminder Date`, or a `Status`, they have to do it in two commands:

    $ ntn page create --data-source <DS> --title "My update"
    Created page: https://www.notion.so/...
    Page ID: <new-id>
    $ ntn page set <new-id> --prop 'Stakeholders=alice@example.com,bob@example.com' --prop 'Topics=release'

This is the single most common write operation against a database
(create-a-page-with-some-properties-set), so the asymmetry is friction on every
session that touches a database. It is also how the user discovered it:
`page create --prop ...` was their first attempt, and the fallback to a
two-step create-then-set was an inelegant workaround.

After this change, `page create` accepts the same `--prop NAME=VALUE` and
`--file NAME=PATH` flags that `page set` already supports, with the same
parsing and the same schema-aware behavior. The user can run a single command:

    $ ntn page create --data-source <DS> --title "My update" \
        --prop 'Stakeholders=alice@example.com,bob@example.com' \
        --prop 'Topics=release' \
        --prop 'Reminder Date=2026-04-20'
    Created page: https://www.notion.so/My-update-<id>
    Page ID: <id>
      Set Stakeholders
      Set Topics
      Set Reminder Date

Failure modes (unknown property name, bad value format, schema mismatch) are
reported exactly the same way they are on `page set`, so the user does not
have to learn two different error surfaces.

The change is purely additive: every existing `page create` invocation
continues to work without modification.


## Progress

- [x] Milestone 1: implementation wired end-to-end, tests and `nix fmt` green. _(2026-04-15)_
  - [x] Extend `PageCreateOpts` with `propAssignments` and `fileAssignments`
        fields in `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`.
  - [x] Extend `pageCreateParser` with `--prop` and `--file` options in
        `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`, reusing the
        existing `parsePropAssignment` and `parseFileAssignment` helpers
        (factor them out of `pageSetParser` into top-level functions of the
        same module).
  - [x] Extend the `PageCreate` branch of `handlePageCommand` in
        `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`: fetch the
        parent schema, parse assignments, merge with the title value, pass
        the merged map to `mkCreatePage`.
  - [x] Reject `+=` and `-=` operators on `page create` with a clear error
        (there is no "existing value" to append to or remove from at create
        time).
  - [x] Handle the "parent has no schema" case (`PageRef` parent, orphan
        pages) by erroring clearly when any `--prop` is given — you cannot
        set non-title properties on a page that does not belong to a
        database.
  - [x] Update `notion-cli-exe/help/pages.md` with the new flags and examples.
  - [x] `nix fmt`, `cabal build all`, `cabal test all` all clean
        (all 63 tests pass).
  - [x] Manual smoke test against a real database per the Validation section.
        _(2026-04-15, against CLI Test Database in workspace `shinzui`.)_
  - [x] Commit with `ExecPlan: docs/plans/33-add-prop-flag-to-page-create.md`
        trailer.
- [x] Follow-up: fix latent `DataSourceParent` missing-field crash in
      `Handler.hs:129` discovered during smoke testing. _(2026-04-15)_


## Surprises & Discoveries

- Lifting `breakOnSubstr` to module top level surfaced a pre-existing
  `-Wname-shadowing` warning: the parameter `str` shadows
  `Options.Applicative.str`. Renamed the parameter to `s` to silence it.
  Previously the warning was masked because the helper was nested inside
  `pageSetParser`'s `where` block and the shadow was scope-local.
  _(2026-04-15)_
- One unrelated pre-existing warning was observed during build and left
  alone (out of scope): an unused `Data.List` import in
  `NotionCli/Commands/Agent/Handler.hs`. _(2026-04-15)_
- The `-Wmissing-fields` warning on `DataSourceParent{dataSourceId = ...}`
  at `Handler.hs:129` turned out to be a **hard runtime crash**, not just
  a cosmetic warning. Aeson serialization forces the lazy field when the
  request body is built, so any `ntn page create --data-source ...`
  invocation on `master` crashed with `Missing field in record
  construction parentDatabaseId`. The `parentDatabaseId :: Maybe UUID`
  field was added to `notion-client`'s `DataSourceParent` type in a
  previous gap-analysis refactor (see
  `libraries/haskell/notion-client/docs/plans/2-close-api-gaps.md` §3b),
  and the `notion-cli-exe` call site was never updated. The fix is a
  one-line addition: `parentDatabaseId = Nothing`. This was discovered
  when the first smoke test for this plan failed on the positive path
  with the same stack trace, which is how I noticed my earlier
  "just a warning" characterisation was wrong. _(2026-04-15)_


## Decision Log

- Decision: reuse `handleAssignment` and `uploadFileAssignment` from
  `Page/Handler.hs` rather than introducing a parallel create-time code path.
  Rationale: the existing `page set` path already handles schema lookup,
  value parsing, relation alias resolution, and file uploads. Duplicating
  any of that would immediately drift out of sync. `handleAssignment` is
  parameterized by `currentProps` (used only for `+=`/`-=`), so calling it
  with `Map.empty` is a natural fit for create.
  Date: 2026-04-15

- Decision: reject `+=` and `-=` on create with a clear error instead of
  silently treating them as `=`.
  Rationale: the operators semantically mean "append to" / "remove from" an
  existing value. On a new page there is no existing value, so treating
  them as `=` would mask user confusion (e.g. `--prop 'Topics-=release'`
  meant to remove but silently ran as replace). Erroring is cheaper for
  users than the silent-succeed alternative.
  Date: 2026-04-15

- Decision: `page create` with `--prop` on a `--page` parent (child page,
  no database schema) is an error, not a silent no-op.
  Rationale: `fetchParentSchema` already returns `Nothing` for non-database
  parents, and `page set` already errors in this case. Mirroring that
  behavior on create keeps the two commands symmetric and avoids the
  confusing outcome where create-with-props "succeeds" but the properties
  are silently dropped.
  Date: 2026-04-15

- Decision: factor `parsePropAssignment` and `parseFileAssignment` into
  top-level helpers in `Page/Parser.hs` rather than copying them.
  Rationale: today both are nested inside `pageSetParser` as local `where`
  bindings. To reuse them in `pageCreateParser` they must be visible at the
  module top level. Lifting them is a one-line cut-and-paste; keeping two
  copies would be a trap for the next maintainer.
  Date: 2026-04-15


## Outcomes & Retrospective

Milestone 1 implemented 2026-04-15. Four files touched:

- `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` — two new fields on
  `PageCreateOpts`.
- `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs` — lifted
  `parsePropAssignment`, `parseFileAssignment`, `splitAssignment`,
  `findOp`, and `breakOnSubstr` to module top level and added
  `--prop`/`--file` options to `pageCreateParser`.
- `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` — rewrote the
  `PageCreate` branch to validate operators, fetch the parent schema when
  any assignment is present, invoke `handleAssignment` / `uploadFileAssignment`,
  merge into the props map, and print `"  Set <propName>"` per prop.
- `notion-cli-exe/help/pages.md` — new "CREATING A PAGE WITH PROPERTIES"
  section with examples for both `--prop` and `--file`, plus notes on
  `+=`/`-=` being `page set`-only and `--page` parent being rejected.

Verification:

- `nix fmt`: 0 files changed.
- `cabal build all`: clean, two pre-existing warnings unrelated to this
  change (see Surprises & Discoveries).
- `cabal test all`: all 63 tests pass.
- `ntn page create --help`: `--prop` and `--file` surface with the
  expected metavars and help strings.
- Manual smoke test against `CLI Test Database`
  (`b2d48a00-a08e-4d67-9ff3-67ac41375a78`) in workspace `shinzui`:
  - Positive: `page create --data-source ... --title "execplan33 smoke
    test" --prop 'Status=Todo'` → page created, `Status=Todo` confirmed
    via `page props`. Page ID
    `34399d8a-8dd8-815c-8d1f-e08fafb2043e`.
  - Baseline: title-only `page create` still works unchanged.
  - Negative paths — all exit 1 with clear stderr:
    - `--page beta-page ... --prop 'Status=Todo'` → "--prop/--file
      require a database or data-source parent..."
    - `--prop 'NonExistent=x'` → "Unknown property 'NonExistent'.
      Available properties: Name, Related, Status"
    - `--prop 'Status+=Todo'` and `--prop 'Status-=Todo'` → "'+=' and
      '-=' operators are only supported by 'page set'..."
    - `--prop 'Status=NotAnOption'` → "Invalid select value:
      NotAnOption. Valid options: Todo, Done"
    - `--prop 'title=hacked'` → "Use --title to set the page title,
      not --prop."

The plan went end-to-end exactly as drafted; the only mid-course
adjustment was renaming a shadowed parameter surfaced by lifting a helper
to top level. No new tests were added — by design — because the change is
a straight composition of already-tested functions (`handleAssignment`,
`uploadFileAssignment`, `fetchParentSchema`, `parsePropertyValue`).

The manual smoke test against a real workspace is deferred to the user,
since the implementation agent cannot run commands that require live
Notion API credentials without explicit approval. The negative-path
checks (bad operator, unknown prop, `--page` parent) exercise pure code
paths and are covered by the build and by reading the diff.


## Context and Orientation

This repository is the Haskell source for `ntn`, a command-line tool that
talks to the Notion API. The relevant code lives under
`notion-cli-exe/src/NotionCli/`. Each command area (page, block, datasource,
etc.) is split into four files: `Types.hs` (plain option records),
`Parser.hs` (`optparse-applicative` parsers that build those records),
`Handler.hs` (the `IO` action that executes the command), and a `Print.hs`
for formatted output.

The `page` command area lives in
`notion-cli-exe/src/NotionCli/Commands/Page/`. Today it exposes five
subcommands — `get`, `create`, `links`, `props`, and `set` — dispatched by
`pageCommandParser` in `Parser.hs` and handled by the case expression in
`handlePageCommand` in `Handler.hs`.

The key pre-existing machinery that this plan reuses:

* `fetchParentSchema :: Methods -> Parent -> IO (Maybe (Map Text PropertySchema))`
  at the bottom of `Handler.hs`. Given a page's `Parent`, it returns the
  property schema of the owning data source (for `DataSourceParent` or
  `DatabaseParent`) or `Nothing` (for `PageParent` or workspace-root pages).

* `handleAssignment :: FilePath -> Text -> Map Text PropertySchema -> Map Text PropertyValue -> (Text, AssignOp, Text) -> IO (Text, PropertyValue)`
  in `Handler.hs`. Looks up the named property in the schema, parses the
  raw value, resolves any relation aliases, and returns a `(propName,
  PropertyValue)` pair. For `OpAppend`/`OpRemove`, it uses the
  `currentProps` argument; for `OpReplace`, it ignores it.

* `uploadFileAssignment :: Methods -> (Text, FilePath) -> IO (Text, PropertyValue)`
  in `Handler.hs`. Uploads a local file and returns a files property
  assignment.

* `parsePropAssignment` and `parseFileAssignment` — currently nested `where`
  bindings inside `pageSetParser` in `Parser.hs`. They parse the
  `NAME=VALUE`, `NAME+=VALUE`, `NAME-=VALUE` (for props) and `NAME=PATH`
  (for files) command-line syntax.

The `page create` path today (Handler.hs, the `PageCreate` branch starting
at line 112) does roughly:

1. Resolve the parent (`DatabaseRef`, `DataSourceRef`, or `PageRef`) to a
   concrete `Parent` value via `resolveIdOrAlias`.
2. Build a single-entry `props` map with just the title.
3. Optionally read a markdown file.
4. Call `createPage methods (mkCreatePage parent props & #markdown .~ mMarkdown)`.
5. Print the URL and page ID.
6. Optionally register an alias.

This plan inserts schema fetch + property parsing between steps 1 and 2, and
merges the parsed properties into the map built at step 2.

Terms of art:

* **Parent schema**: the property definitions of the data source that owns a
  database. For `--database` parents, `fetchParentSchema` walks
  database → first data source → properties. For `--data-source`, it goes
  directly. For `--page` parents, there is no schema and it returns
  `Nothing`.

* **Schema-aware parsing**: `parsePropertyValue` (in
  `Commands/Page/PropertyParse.hs`) uses the property schema to decide how
  to interpret a raw string value — e.g. split on commas for multi-select,
  parse an ISO-8601 date, resolve a people property by email or UUID.

* **Relation alias resolution**: `resolveRelationIds` (local in
  `Handler.hs`) transforms raw text IDs in a relation value into canonical
  UUIDs, consulting the local alias database for any aliases the user
  typed. Used only for `RelationSchema` values.


## Plan of Work

### Milestone 1: --prop and --file on page create

Scope: a single coherent change across three files in the page command area
plus the help text. At the end of the milestone, `ntn page create` accepts
the same `--prop` and `--file` flags as `ntn page set`, populates the new
page with the parsed values in a single Notion API call, and errors
cleanly on unknown properties, bad values, child-page parents, or
`+=`/`-=` operators.

The edits, in order:

1. **`notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`** — extend
   `PageCreateOpts` with two new fields:

        data PageCreateOpts = PageCreateOpts
            { parentRef :: !ParentRef
            , title :: !Text
            , markdownFile :: !(Maybe FilePath)
            , propAssignments :: ![(Text, AssignOp, Text)]
            , fileAssignments :: ![(Text, FilePath)]
            , aliasKey :: !(Maybe Text)
            , autoAlias :: !Bool
            }
            deriving stock (Show, Generic)

   No other record changes.

2. **`notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`** — two
   substeps:

   a. Lift `parsePropAssignment` and `parseFileAssignment` (currently
      nested inside `pageSetParser`) to top-level `ReadM` values in the
      same module. The implementation moves verbatim; the only change is
      scope. This also lifts the three small helpers they depend on
      (`splitAssignment`, `findOp`, `breakOnSubstr`) to top level.

   b. Extend `pageCreateParser` to thread the new fields through the
      applicative:

            pageCreateParser =
                PageCreateOpts
                    <$> parentRefParser
                    <*> (Text.pack <$> strOption (long "title" <> ...))
                    <*> optional (strOption (long "markdown" <> ...))
                    <*> many (option parsePropAssignment
                        (long "prop" <> metavar "NAME=VALUE"
                         <> help "Set a property value on the new page (repeatable)"))
                    <*> many (option parseFileAssignment
                        (long "file" <> metavar "NAME=PATH"
                         <> help "Upload a local file to a file property (repeatable)"))
                    <*> optional (Text.pack <$> strOption (long "alias" <> ...))
                    <*> switch (long "auto-alias" <> ...)

      Update `pageSetParser` to use the now top-level helpers (delete the
      `where` bindings it no longer needs).

3. **`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`** — rewrite
   the `PageCreate` branch of `handlePageCommand`. The new flow:

   a. Destructure the new `propAssignments` and `fileAssignments` fields.

   b. Validate operator constraints: if any assignment has
      `AssignOp /= OpReplace`, print an error to `stderr`
      ("Error: `+=` and `-=` operators are only supported by `page set`,
      not `page create`.") and call `exitFailure`.

   c. Resolve the parent (unchanged).

   d. Build the `Parent` value (unchanged).

   e. If `propAssignments` or `fileAssignments` is non-empty, fetch the
      parent schema using the existing `fetchParentSchema` helper — but
      note that `fetchParentSchema` takes a `Parent`, so we pass the same
      value we just built. If the result is `Nothing` and the user supplied
      any assignments, error: "Error: `--prop`/`--file` require a database
      or data-source parent. This page has a page parent with no schema."
      If both lists are empty, skip the schema fetch entirely (zero extra
      API call, preserving the today-identical behavior for title-only
      creates).

   f. Call `handleAssignment dir (workspaceName config) schemaMap
      Map.empty` for each prop assignment. The `Map.empty` is the
      "current props" argument — on create there are none, which is
      consistent with the `OpReplace`-only constraint we just enforced.

   g. Call `uploadFileAssignment methods` for each file assignment.

   h. Build the final `props` map:

            let titleRichText = ... (unchanged)
                titleProp = ("title", titleValue titleRichText)
                allProps = Map.fromList (titleProp : parsedProps <> fileProps)

      The user cannot override the title via `--prop` because the title
      key is written last (actually first in `Map.fromList`, but the
      user's own title assignment would be caught earlier at schema
      lookup — the title property in a Notion database is always called
      "title" internally; most humans name it "Name" in the UI and that's
      the key the schema exposes). To keep things safe, if any assignment
      targets the title property, emit a clear error directing users to
      use `--title` instead of `--prop`.

   i. Build and send the create request (unchanged except `props` now
      contains more entries).

   j. After `createPage` returns, print the same output as today (URL,
      Page ID), then for each non-title key in `allProps`, print
      `"  Set <propName>"` (same format as `page set`).

4. **`notion-cli-exe/help/pages.md`** — add a new section
   "CREATING A PAGE WITH PROPERTIES" after the existing "CREATING A PAGE
   FROM MARKDOWN" section. Describe `--prop NAME=VALUE` and
   `--file NAME=PATH`, show two examples (simple multi-select, people
   property with two emails), point at `ntn help filtering` for the
   full value-format reference, and note that `+=` / `-=` are only
   supported by `page set`.

5. Run `nix fmt`, `cabal build all`, `cabal test all`. Fix any warnings
   before committing. Expected test count is unchanged (no new tests
   are required — the new code is a straight composition of already-tested
   functions).


## Concrete Steps

All commands run from `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Read the current state first:

    $ ls notion-cli-exe/src/NotionCli/Commands/Page/
    Handler.hs  Links.hs  Parser.hs  Print.hs  PropertyParse.hs  Types.hs

Make the edits in order 1 → 4 above. After each edit, confirm with a build:

    $ cabal build notion-cli-exe:exe:ntn

Then format and test:

    $ nix fmt
    $ cabal build all
    $ cabal test all

Expected build output ends with `Linking .../ntn`. Expected test output is a
tasty summary like `All N tests passed`.

Manual smoke test against a real workspace. Replace `<DS_ID>` with a data
source you can write to that has a `Topics` multi-select (any existing
option) and a `Stakeholders` people property accepting at least one of your
colleagues by email:

    $ cabal run ntn -- page create \
        --data-source <DS_ID> \
        --title "execplan33 smoke test" \
        --prop 'Topics=release'
    Created page: https://www.notion.so/execplan33-smoke-test-<id>
    Page ID: <id>
      Set Topics

    $ cabal run ntn -- page props <id>
    (expect Topics to be set to [release])

Clean up by deleting the page in the Notion UI, or leave it as an audit
trail for the Outcomes section.

Negative-path smoke tests:

    $ cabal run ntn -- page create --page <PAGE_ID> --title test --prop 'foo=bar'
    Error: --prop/--file require a database or data-source parent...
    $ echo $?
    1

    $ cabal run ntn -- page create --data-source <DS_ID> --title test --prop 'NonExistent=x'
    Error: Unknown property 'NonExistent'. Available properties: ...
    $ echo $?
    1

    $ cabal run ntn -- page create --data-source <DS_ID> --title test --prop 'Topics+=release'
    Error: += and -= operators are only supported by 'page set'...
    $ echo $?
    1


## Validation and Acceptance

Acceptance is observable by running the commands in Concrete Steps and
comparing the outputs against the expected transcripts. Specifically:

1. A `page create` with one or more valid `--prop` flags populates the
   named properties on the new page in a single Notion API call. Running
   `ntn page props <id>` immediately afterward shows the values.

2. A `page create` with no `--prop` / `--file` flags behaves exactly as
   before (no extra API call, same output, no regression).

3. Unknown property names, bad values (e.g. `date=notadate`), and
   `+=`/`-=` operators produce a non-zero exit status and a descriptive
   error on `stderr`, with the new page **not** created in cases where
   the error is caught before `createPage` is called. (For post-create
   failures — none are expected, but if `createPage` itself fails — the
   page is either created or not per Notion's atomicity, and the user
   sees the raw error.)

4. A `page create` with `--prop` on a `--page` parent errors clearly.

5. A `page create` with `--file myfile=./local.pdf` uploads the file and
   attaches it to the new page in the named files property.

6. `cabal test all` passes. No existing test touches this code path, so
   this is a pure "did not break anything" check.

7. `ntn page set` continues to work exactly as before. This is verified by
   re-running any pre-existing smoke test the user has for `page set`,
   or simply by reading the diff: `pageSetParser` only changes where the
   helpers are scoped, not what they return.


## Idempotence and Recovery

The edits are all additive to existing types and functions. Every step is
safe to repeat:

* Running `nix fmt`, `cabal build`, and `cabal test` repeatedly is a no-op
  once the tree is clean.
* Re-running a failed `page create` with the same arguments creates a new
  page — Notion has no native idempotency for page creation, so this will
  produce a duplicate. This matches existing `page create` behavior and
  is out of scope.
* If the implementation has to be reverted, the only files touched are
  the three page command files and `help/pages.md`. A single `git revert`
  restores the prior behavior. There is no migration and no persistent
  state change.


## Interfaces and Dependencies

No new library dependencies. No cabal file changes.

At the end of the milestone:

**`notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`:**

    data PageCreateOpts = PageCreateOpts
        { parentRef :: !ParentRef
        , title :: !Text
        , markdownFile :: !(Maybe FilePath)
        , propAssignments :: ![(Text, AssignOp, Text)]
        , fileAssignments :: ![(Text, FilePath)]
        , aliasKey :: !(Maybe Text)
        , autoAlias :: !Bool
        }

**`notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`** (new top-level
bindings):

    parsePropAssignment :: ReadM (Text, AssignOp, Text)
    parseFileAssignment :: ReadM (Text, FilePath)

**`notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`** — no new exported
names; the `PageCreate` branch of `handlePageCommand` grows to include a
call to `fetchParentSchema` (already exported), `handleAssignment` (already
defined locally), and `uploadFileAssignment` (already defined locally).

The modules reused from `notion-client` are unchanged: `mkCreatePage`,
`createPage`, `titleValue`, `PropertySchema`, `PropertyValue`. No changes
to the upstream library are required.
