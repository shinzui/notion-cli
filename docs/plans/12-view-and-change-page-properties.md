---
id: 12
slug: view-and-change-page-properties
title: "Add support to view and change properties on pages in a database"
kind: exec-plan
created_at: 2026-03-31T04:00:46Z
intention: "intention_01kn0zez2ne3zb4qg11vwbj7v5"
---


# Add support to view and change properties on pages in a database

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, when a user runs `notion-cli page get <id>`, they see the page's title and block content, but they cannot see the other property values on the page (Status, Priority, Due Date, etc.). There is also no way to change a property value from the CLI — the user would have to open the Notion web interface.

After this change, users will be able to:

1. View all properties on a page in a human-readable table, with a new `page props` subcommand.
2. Update one or more property values on a page, with a new `page set` subcommand.

Example usage:

    notion-cli page props my-task
    notion-cli page props my-task --json
    notion-cli page set my-task --prop 'Status=Done'
    notion-cli page set my-task --prop 'Priority=High' --prop 'Status=In Progress'
    notion-cli page set my-task --prop 'Checkbox Field=true'
    notion-cli page set my-task --prop 'URL Field=https://example.com'

The `page props` command retrieves the page, looks up the property schema from the page's parent data source (to provide context like valid select options), and displays each property with its name, type, and current value.

The `page set` command takes one or more `--prop NAME=VALUE` flags, parses each value into the appropriate `PropertyValue` based on the property's schema in the parent data source, calls the Notion API to update the page, and confirms the result.


## Progress

- [x] Milestone 1: Add `page props` subcommand (2026-03-30)
  - [x] Add `PageProps` constructor and `PagePropsOpts` to `src/NotionCli/Commands/Page/Types.hs`
  - [x] Add `propsParser` and wire into `pageCommandParser` in `src/NotionCli/Commands/Page/Parser.hs`
  - [x] Add property printing functions to `src/NotionCli/Commands/Page/Print.hs`
  - [x] Add handler logic for `PageProps` in `src/NotionCli/Commands/Page/Handler.hs`
  - [x] Verify build compiles: `cabal build`
  - [x] Verify `notion-cli page props <id>` displays properties (2026-03-30)
  - [x] Verify `notion-cli page props <id> --json` outputs JSON (2026-03-30)
- [x] Milestone 2: Add `page set` subcommand (2026-03-30)
  - [x] Add `PageSet` constructor and `PageSetOpts` to `src/NotionCli/Commands/Page/Types.hs`
  - [x] Add `setParser` and wire into `pageCommandParser` in `src/NotionCli/Commands/Page/Parser.hs`
  - [x] Add property value parsing module `src/NotionCli/Commands/Page/PropertyParse.hs`
  - [x] Add handler logic for `PageSet` in `src/NotionCli/Commands/Page/Handler.hs`
  - [x] Register new module in `notion-cli.cabal`
  - [x] Verify build compiles: `cabal build`
  - [x] Verify `notion-cli page set <id> --prop 'Status=Done'` works (2026-03-30)
  - [x] Verify multi-property updates work (2026-03-30)
- [x] Milestone 3: Update help topic and final validation (2026-03-30)
  - [x] Update `help/pages.md` with documentation for `page props` and `page set`
  - [x] Run end-to-end validation against a live workspace (2026-03-30)


## Surprises & Discoveries

- `DuplicateRecordFields` caused ambiguity for `properties` and `parent` field accessors in the Page Handler since `PageObject`, `DataSourceObject`, and `DatabaseObject` all share those field names. Resolved by using record pattern matching at binding sites (e.g., `PageObject{properties = pageProps, parent = pageParent}`), consistent with the approach documented in plan 5.
- Needed to split `Data.Text.IO` into a separate qualified import (`TextIO`) from `Data.Text` (`Text`) in the Handler to use both `Text.intercalate` (pure text operations) and `TextIO.putStrLn` (IO operations) without import conflicts.


## Decision Log

- Decision: Add `page props` and `page set` as subcommands of the existing `page` command group, rather than creating a new top-level `property` command.
  Rationale: Properties belong to pages. The existing `page` command group is the natural home for property-related operations. This is consistent with how `database datasources` is a subcommand of `database` — the noun being operated on determines the command group.
  Date: 2026-03-30

- Decision: Use `--prop NAME=VALUE` flag syntax for setting properties, not positional arguments or a JSON body.
  Rationale: Flag syntax is consistent with the existing `--filter PROPERTY=VALUE` pattern in `datasource query`. It supports multiple properties in a single command via repetition. It is also self-documenting in `--help` output. A `--json-props` flag could be added later for power users who need to set complex property types.
  Date: 2026-03-30

- Decision: Look up the parent data source schema to determine how to parse the value string in `page set`, and to provide context (type, valid options) in `page props`.
  Rationale: Property values on pages are typed (select, status, number, date, checkbox, etc.) but the `--prop` flag receives a plain text string. The schema tells us what type the property is so we can construct the correct `PropertyValue` variant. For example, "Done" as a status property must be wrapped with `statusValue`, not `selectValue`. Without the schema, we would have to guess or require the user to specify the type, which is poor UX. The schema also lets `page props` display valid options for select/status fields.
  Date: 2026-03-30

- Decision: Support a pragmatic subset of property types for `page set`: title, rich_text, number, select, multi_select, status, checkbox, url, email, phone_number, date, relation, and people. Read-only properties (formula, rollup, created_time, created_by, last_edited_time, last_edited_by, unique_id, verification) and complex properties (files) are excluded from writes but shown in `page props`.
  Rationale: The excluded types are either computed by Notion (read-only) or require binary uploads (files). Supporting the writable text-representable types covers the vast majority of use cases. Users needing to set formula expressions or rollup configs would do that through the database schema, not page properties.
  Date: 2026-03-30

- Decision: Resolve the parent data source by reading the page's `parent` field. When the parent is a `DataSourceParent`, retrieve the data source directly. When the parent is a `DatabaseParent`, retrieve the database first and use its first data source.
  Rationale: Pages created under the newer Notion API (2025-09-03+) have a `DataSourceParent`. Pages created under older API versions or in simple databases may have a `DatabaseParent`. We must handle both cases to work with all pages the user might encounter.
  Date: 2026-03-30


## Outcomes & Retrospective

All three milestones completed and validated against a live Notion workspace. The CLI now supports:

- `page props` — displays all page properties with names, types, and formatted values. Shows valid select/status options via parent data source schema lookup.
- `page set` — updates properties via `--prop NAME=VALUE` with schema-aware parsing and validation. Supports select, status, title, rich_text, number, checkbox, url, email, phone_number, date, multi_select, relation, and people types.
- Clear error messages for unknown properties (lists available), invalid values (lists valid options), and read-only properties.
- JSON output via `--json` for `page props`.

End-to-end validation results (against "Test Integration Database" with Name/Priority/Status properties):
- `page props <id>` — displayed all 3 properties with types and values
- `page props <id> --json` — output valid JSON with property values
- `page set <id> --prop 'Status=Done'` — successfully updated status, confirmed via `page props`
- `page set <id> --prop 'Status=In Progress' --prop 'Priority=High'` — multi-property update worked
- `page set <id> --prop 'NonExistent=foo'` — correctly errored with available property list
- `page set <id> --prop 'Status=InvalidOption'` — correctly errored with valid options list
- Existing `page get` command continues to work unchanged


## Context and Orientation

This plan builds on the work completed in ExecPlan `docs/plans/5-add-database-and-datasource-commands.md`, which upgraded `notion-client` to 0.5.0.0 (now 0.6.0.0 per `notion-cli.cabal`) and added `database` and `datasource` command groups. The types and patterns established there are directly used here.

Key terms:

- **Property Value**: The actual data stored in a page's column. Represented by the `PropertyValue` sum type from `Notion.V1.PropertyValue`, which has 22 constructors (e.g., `TitleValue`, `SelectValue`, `StatusValue`, `NumberValue`, `CheckboxValue`). Each constructor's first `Text` field is the property's schema ID (used internally by the API).

- **Property Schema**: The definition of a database column — its name, type, and configuration. Represented by the `PropertySchema` sum type from `Notion.V1.Properties`, which has 24 constructors. Schema types like `SelectSchema` carry the list of valid options; `StatusSchema` carries options and groups.

- **Smart Constructor**: Functions in `Notion.V1.PropertyValue` that create `PropertyValue` values for writes. They set the schema ID to `""` (the API matches by property name in the `Map` key). Examples: `titleValue`, `selectValue`, `statusValue`, `numberValue`, `checkboxValue`, `dateValue`.

- **`UpdatePage`**: A record from `Notion.V1.Pages` containing `properties :: Map Text PropertyValue` plus optional fields (`inTrash`, `icon`, `cover`, `template`, `eraseContent`). The `mkUpdatePage` smart constructor creates one from a property map with all optional fields set to `Nothing`.

- **`updatePage`**: A method in the `Methods` record from `Notion.V1` with signature `updatePage :: PageID -> UpdatePage -> IO PageObject`. It sends a PATCH request to the Notion API and returns the updated page.

- **Parent**: The `Parent` type from `Notion.V1.Common` represents a page's container. Variants include `DatabaseParent { databaseId :: UUID }`, `DataSourceParent { dataSourceId :: UUID }`, `PageParent { pageId :: UUID }`, etc. This is used to determine where to look up the property schema.

File structure relevant to this plan:

    src/NotionCli/Commands/Page/Types.hs    — PageCommand ADT (will add PageProps, PageSet)
    src/NotionCli/Commands/Page/Parser.hs   — optparse-applicative parsers (will add props, set parsers)
    src/NotionCli/Commands/Page/Handler.hs  — Command dispatch (will add handler logic)
    src/NotionCli/Commands/Page/Print.hs    — Output formatting (will add property display)
    src/NotionCli/Commands/Page/Links.hs    — Link extraction (no changes)
    src/NotionCli/Cli.hs                    — Top-level CLI dispatch (no changes needed; page commands route through handlePageCommand)
    src/NotionCli/Pretty.hs                 — ANSI formatting helpers: bold, dim, sectionHeader, putDim
    src/NotionCli/RichText.hs               — extractPlainText, extractTitle for Vector RichText
    notion-cli.cabal                        — Module registry (will add PropertyParse module)
    help/pages.md                           — Help topic for page commands (will update)

The existing command pattern for the `page` group is:
1. `Types.hs` defines the command ADT and option records
2. `Parser.hs` defines optparse-applicative parsers
3. `Handler.hs` implements command logic using the `Methods` record
4. `Print.hs` handles human-readable and JSON output formatting
5. `Cli.hs` dispatches `Page pageCmd -> handlePageCommand ...`

The handler receives `FzfConfig`, `ResolvedConfig`, `Methods`, and the `PageCommand` variant. It uses `resolveWithFzf` to resolve IDs (supporting aliases, UUIDs, and Notion URLs, with FZF fallback when no ID is provided).


## Plan of Work

The work is divided into three milestones. Each builds on the previous and leaves the codebase in a compilable, working state.


### Milestone 1: Add `page props` subcommand

This milestone adds a `page props` subcommand that retrieves a page and displays all its property values in a human-readable table. It also supports `--json` output. At the end, running `notion-cli page props <id>` shows each property with its name, type, and formatted value.

To look up the property schema (for richer display of types and valid options), the handler reads the page's `parent` field and retrieves the parent data source. If the parent is a `DataSourceParent`, the data source is retrieved directly. If the parent is a `DatabaseParent`, the database is retrieved and the first data source from its `dataSources` vector is used. If the schema cannot be retrieved (e.g., the parent is a `PageParent`), properties are displayed without schema context.

In `src/NotionCli/Commands/Page/Types.hs`, add a `PageProps` constructor to the `PageCommand` ADT:

    PageProps !PagePropsOpts

and a new options record:

    data PagePropsOpts = PagePropsOpts
        { pageId :: !(Maybe Text)
        , jsonOutput :: !Bool
        }

In `src/NotionCli/Commands/Page/Parser.hs`, add a `pagePropsParser` function that accepts an optional positional `PAGE_ID_OR_ALIAS` and an optional `--json` switch. Wire it into `pageCommandParser` as a `command "props"` entry with progDesc `"View all properties on a page"`.

In `src/NotionCli/Commands/Page/Print.hs`, add two functions:

`printPageProps :: Map Text PropertyValue -> Maybe (Map Text PropertySchema) -> IO ()` displays each property as a line: bold property name, dim type label, and the formatted value. When a schema map is available and the property is a select or status type, also display the valid options in dim text on a second line. The function iterates `Map.toAscList` to produce a stable sort order.

`printPagePropsJson :: Map Text PropertyValue -> IO ()` outputs the properties map as pretty-printed JSON using `Aeson.toJSON`.

The value formatting logic handles each `PropertyValue` constructor:

- `TitleValue _ rts` → concatenated plain text from the rich text vector
- `RichTextValue _ rts` → concatenated plain text
- `NumberValue _ (Just n)` → show the number; `Nothing` → "(empty)"
- `SelectValue _ (Just opt)` → the option name; `Nothing` → "(empty)"
- `MultiSelectValue _ opts` → comma-separated option names
- `DateValue _ (Just d)` → start date, with " → end" if end is present
- `PeopleValue _ refs` → count of people references
- `FilesValue _ files` → count of files
- `CheckboxValue _ b` → "true" or "false"
- `UrlValue _ (Just u)` → the URL; `Nothing` → "(empty)"
- `EmailValue _ (Just e)` → the email; `Nothing` → "(empty)"
- `PhoneNumberValue _ (Just p)` → the phone number; `Nothing` → "(empty)"
- `FormulaValue _ result` → formatted formula result
- `RelationValue _ refs` → count of relations
- `RollupValue _ result` → formatted rollup result
- `CreatedTimeValue _ t` → the timestamp
- `CreatedByValue _ ref` → user reference ID
- `LastEditedTimeValue _ t` → the timestamp
- `LastEditedByValue _ ref` → user reference ID
- `StatusValue _ (Just opt)` → the option name; `Nothing` → "(empty)"
- `UniqueIdValue _ result` → prefix + number
- `PlaceValue _ _` → "(place)"
- `ButtonValue _ _` → "(button)"
- `VerificationValue _ _` → verification state or "(unverified)"

In `src/NotionCli/Commands/Page/Handler.hs`, add a case for `PageProps`:

    PageProps PagePropsOpts{pageId = mPageId, jsonOutput} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
        let uuid = UUID resolvedId
        page <- retrievePage methods uuid
        if jsonOutput
            then printPagePropsJson (properties page)
            else do
                mSchema <- fetchParentSchema methods (parent page)
                printPageProps (properties page) mSchema

The `fetchParentSchema` helper function resolves the schema from the page's parent:

    fetchParentSchema :: Methods -> Parent -> IO (Maybe (Map Text PropertySchema))

It pattern-matches on `DataSourceParent{dataSourceId}` to call `retrieveDataSource` and extract its `properties` field, on `DatabaseParent{databaseId}` to call `retrieveDatabase`, take the first data source, and retrieve it, and on any other parent to return `Nothing`.

Acceptance: `cabal build` succeeds. Running `notion-cli page props <page-id>` displays all properties with names, types, and values. Running `notion-cli page props <page-id> --json` outputs JSON. Properties of type select/status show valid options when schema is available. FZF selection works when no page ID is provided.


### Milestone 2: Add `page set` subcommand

This milestone adds a `page set` subcommand that updates one or more properties on a page. At the end, running `notion-cli page set <id> --prop 'Status=Done'` updates the page and confirms success.

The core challenge is parsing a plain text value string (from `--prop NAME=VALUE`) into the correct `PropertyValue` variant. This requires looking up the property's schema to determine its type, then parsing the string accordingly.

In `src/NotionCli/Commands/Page/Types.hs`, add a `PageSet` constructor:

    PageSet !PageSetOpts

and a new options record:

    data PageSetOpts = PageSetOpts
        { pageId :: !(Maybe Text)
        , propAssignments :: ![(Text, Text)]
        }

The `propAssignments` field holds a list of (property name, raw value string) pairs.

In `src/NotionCli/Commands/Page/Parser.hs`, add a `pageSetParser` that takes an optional positional `PAGE_ID_OR_ALIAS` and one or more `--prop NAME=VALUE` options. The `--prop` option uses the same `PROPERTY=VALUE` parsing pattern as `--filter` in `src/NotionCli/Commands/DataSource/Parser.hs`. Wire it into `pageCommandParser` as `command "set"` with progDesc `"Set properties on a page"`.

Create a new module `src/NotionCli/Commands/Page/PropertyParse.hs` that provides:

    parsePropertyValue :: PropertySchema -> Text -> Either Text PropertyValue

This function takes a property schema and a raw value string and returns either an error message or the correctly typed `PropertyValue`. The parsing logic by schema type:

- `TitleSchema{}` → build a single-element `Vector RichText` with the text content, return `titleValue rts`
- `RichTextSchema{}` → same as title but with `richTextValue`
- `NumberSchema{}` → parse the string as a `Scientific` number using `Data.Scientific.read` or `Text.Read`. Return `numberValue n` on success, or an error "Invalid number: ..." on failure.
- `SelectSchema{}` → validate that the value matches one of the `selectOptions` by name (case-sensitive). Return `selectValue text` on match, or an error listing valid options on mismatch.
- `MultiSelectSchema{}` → split the value on commas, validate each against `multiSelectOptions`, return `multiSelectValue names`.
- `StatusSchema{}` → validate against `statusOptions` by name. Return `statusValue text` on match, or an error listing valid options.
- `CheckboxSchema{}` → parse "true"/"false"/"yes"/"no"/"1"/"0". Return `checkboxValue bool`.
- `UrlSchema{}` → return `urlValue text` (no validation, the API will validate).
- `EmailSchema{}` → return `emailValue text`.
- `PhoneNumberSchema{}` → return `phoneNumberValue text`.
- `DateSchema{}` → parse as ISO 8601 date or datetime. Support "YYYY-MM-DD" and "YYYY-MM-DDTHH:MM:SS" formats. Return `dateValue start Nothing`.
- `RelationSchema{}` → split on commas, treat each as a UUID. Return `relationValue uuids`.
- `PeopleSchema{}` → split on commas, treat each as a UUID. Return `peopleValue uuids`.
- All other schemas (formula, rollup, created_time, created_by, last_edited_time, last_edited_by, unique_id, files, place, button, verification) → return an error "Property 'name' is read-only (type)" or "Property 'name' has type 'type' which cannot be set from the CLI".

The module also provides a helper to build a `RichText` value from plain text, similar to the construction in `Page/Handler.hs`:

    plainTextRichText :: Text -> RichText

In `src/NotionCli/Commands/Page/Handler.hs`, add a case for `PageSet`:

    PageSet PageSetOpts{pageId = mPageId, propAssignments} -> do
        let ResolvedConfig{dataDir = dir} = config
        resolvedId <- resolveWithFzf fzfConfig dir (workspaceName config) (Just PageResource) mPageId
        let uuid = UUID resolvedId
        page <- retrievePage methods uuid
        schema <- fetchParentSchema methods (parent page)
        case schema of
            Nothing -> error and exit: "Cannot determine property schema for this page"
            Just schemaMap -> do
                propMap <- for each (name, rawValue) in propAssignments:
                    look up name in schemaMap
                    if not found: error "Unknown property 'name'. Available: ..."
                    parse with parsePropertyValue schema rawValue
                    if Left err: print error and exit
                    if Right pv: accumulate (name, pv)
                let update = mkUpdatePage (Map.fromList propMap)
                updatedPage <- updatePage methods uuid update
                print confirmation: "Updated page: <url>"
                print each property that was changed with its new value

Register `NotionCli.Commands.Page.PropertyParse` in `notion-cli.cabal` under `exposed-modules`.

Acceptance: `cabal build` succeeds. Running `notion-cli page set <id> --prop 'Status=Done'` updates the status and confirms. Running with multiple `--prop` flags updates multiple properties. Running with an invalid property name shows available properties. Running with an invalid value for a select/status property shows valid options. Running against a page whose parent schema cannot be resolved shows a clear error.


### Milestone 3: Update help topic and final validation

Update `help/pages.md` to document the new `page props` and `page set` subcommands with examples. Add sections covering:

- Viewing properties: `page props` with and without `--json`
- Setting properties: `page set` with `--prop` flags
- Supported property types for `page set`
- Examples of setting different property types (select, status, number, checkbox, date, URL)

Perform end-to-end validation against a live Notion workspace. Test:
- `page props` on a page with various property types
- `page set` for each supported property type
- Error cases: unknown property name, invalid value, read-only property

Acceptance: `notion-cli help pages` displays the updated help text including the new subcommands. All commands work against a real workspace.


## Concrete Steps

All commands are run from the project root `/Users/shinzui/Keikaku/bokuno/notion-cli`.

**Milestone 1 — page props:**

    cabal build

Expected: compilation succeeds after edits to Types.hs, Parser.hs, Print.hs, and Handler.hs. Then:

    cabal run notion-cli -- page props <known-page-id>

Expected: each property listed with name, type, and value. Then:

    cabal run notion-cli -- page props <known-page-id> --json

Expected: JSON output of the properties map.

**Milestone 2 — page set:**

    cabal build

Expected: compilation succeeds with the new PropertyParse module. Then:

    cabal run notion-cli -- page set <known-page-id> --prop 'Status=Done'

Expected: page updated, confirmation message with URL. Then:

    cabal run notion-cli -- page set <known-page-id> --prop 'Status=In Progress' --prop 'Priority=High'

Expected: both properties updated. Then:

    cabal run notion-cli -- page set <known-page-id> --prop 'NonExistent=foo'

Expected: error listing available property names. Then:

    cabal run notion-cli -- page set <known-page-id> --prop 'Status=InvalidOption'

Expected: error listing valid status options.

**Milestone 3 — help and validation:**

    cabal run notion-cli -- help pages

Expected: includes documentation for `page props` and `page set`.


## Validation and Acceptance

The overall acceptance criteria are:

1. `cabal build` compiles cleanly with no errors.
2. Existing page commands (`page get`, `page create`, `page links`) continue to work unchanged.
3. `notion-cli page props <id>` displays all properties with names, types, and values.
4. `notion-cli page props <id> --json` outputs the properties as JSON.
5. `notion-cli page set <id> --prop 'Status=Done'` updates the status property.
6. `notion-cli page set <id> --prop 'Priority=High' --prop 'Status=Done'` updates multiple properties.
7. Setting a select/status property with an invalid value shows valid options.
8. Setting a property with an unknown name shows available properties.
9. Setting a read-only property (formula, rollup, created_time, etc.) shows a clear error.
10. `notion-cli help pages` documents the new subcommands.
11. All new commands support alias resolution and FZF selection.

To validate, use an existing page in a database that has various property types (select, status, number, checkbox, url, date, etc.):

    notion-cli page props <page-id-or-alias>
    notion-cli page props <page-id-or-alias> --json
    notion-cli page set <page-id-or-alias> --prop 'Status=Done'
    notion-cli page set <page-id-or-alias> --prop 'Status=In Progress'
    notion-cli page props <page-id-or-alias>  # verify the change

Run `nix fmt` before committing to ensure formatting compliance.


## Idempotence and Recovery

All steps are safe to repeat. Editing files is idempotent. `cabal build` is idempotent.

The `page set` command is idempotent in the sense that setting a property to the same value twice has no side effects. Property changes via the Notion API are atomic per request — if the API call fails, no properties are changed. Each `page set` invocation re-reads the page and schema, so it always operates on current data.

If a `page set` command sets an incorrect value, the user can immediately run another `page set` to correct it. There is no destructive operation that cannot be undone by setting the property to its previous value.


## Interfaces and Dependencies

The `notion-client` library (version >=0.6.0.0) provides all API types and client methods. Key modules and types used by the new commands:

    Notion.V1.Methods (via the Methods record):
        retrievePage :: PageID -> IO PageObject
        retrieveDatabase :: DatabaseID -> IO DatabaseObject
        retrieveDataSource :: DataSourceID -> IO DataSourceObject
        updatePage :: PageID -> UpdatePage -> IO PageObject

    Notion.V1.Pages:
        PageObject (..)  — id, parent, properties (Map Text PropertyValue), url, ...
        UpdatePage (..)  — properties, inTrash, icon, cover, template, eraseContent
        mkUpdatePage :: Map Text PropertyValue -> UpdatePage

    Notion.V1.PropertyValue:
        PropertyValue (..)  — TitleValue, SelectValue, StatusValue, NumberValue, CheckboxValue, ...
        SelectOptionValue (..)  — id, name, color
        titleValue :: Vector RichText -> PropertyValue
        richTextValue :: Vector RichText -> PropertyValue
        numberValue :: Scientific -> PropertyValue
        selectValue :: Text -> PropertyValue
        multiSelectValue :: [Text] -> PropertyValue
        statusValue :: Text -> PropertyValue
        checkboxValue :: Bool -> PropertyValue
        urlValue :: Text -> PropertyValue
        emailValue :: Text -> PropertyValue
        phoneNumberValue :: Text -> PropertyValue
        dateValue :: Text -> Maybe Text -> PropertyValue
        relationValue :: [UUID] -> PropertyValue
        peopleValue :: [UUID] -> PropertyValue

    Notion.V1.Properties:
        PropertySchema (..)  — TitleSchema, SelectSchema, StatusSchema, NumberSchema, ...
        SelectOption (..)  — id, name, color

    Notion.V1.RichText:
        RichText (..)  — plainText, href, annotations, type_, content
        RichTextContent (..)  — TextContentWrapper, ...
        TextContent (..)  — content, link
        defaultAnnotations :: Annotations

    Notion.V1.Common:
        UUID (..)  — newtype wrapper around Text
        Parent (..)  — DatabaseParent, DataSourceParent, PageParent, ...

    Notion.V1.Databases:
        DatabaseObject (..)  — id, dataSources, ...
        DataSource (..)  — id, name

    Notion.V1.DataSources:
        DataSourceObject (..)  — id, properties (Map Text PropertySchema), ...

At the end of each milestone, these module-level interfaces must exist:

Milestone 1:

    In src/NotionCli/Commands/Page/Types.hs:
        data PageCommand = ... | PageProps !PagePropsOpts | ...
        data PagePropsOpts = PagePropsOpts { pageId :: !(Maybe Text), jsonOutput :: !Bool }

    In src/NotionCli/Commands/Page/Print.hs:
        printPageProps :: Map Text PropertyValue -> Maybe (Map Text PropertySchema) -> IO ()
        printPagePropsJson :: Map Text PropertyValue -> IO ()

    In src/NotionCli/Commands/Page/Handler.hs:
        fetchParentSchema :: Methods -> Parent -> IO (Maybe (Map Text PropertySchema))

Milestone 2:

    In src/NotionCli/Commands/Page/Types.hs:
        data PageCommand = ... | PageSet !PageSetOpts
        data PageSetOpts = PageSetOpts { pageId :: !(Maybe Text), propAssignments :: ![(Text, Text)] }

    In src/NotionCli/Commands/Page/PropertyParse.hs:
        parsePropertyValue :: PropertySchema -> Text -> Either Text PropertyValue
        plainTextRichText :: Text -> RichText

    In src/NotionCli/Commands/Page/Parser.hs:
        pageCommandParser  — now includes "props" and "set" subcommands
