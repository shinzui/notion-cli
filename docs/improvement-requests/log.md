# Bundle Update Log

## 2026-11-03
* **Update**: IR-12 records the `completedAt` the profile requires, taken from its completion timestamp.
* **Addition**: IR-19 requests `ntn comment update` and `ntn comment delete`, within Notion's rule that a connection can only change comments it created.
* **Addition**: IR-18 requests `--json` on `ntn database datasources`, printing each data source's ID and name.

## 2026-11-02
* **Update**: IR-12 completed through ExecPlan 59: recursive page comment listing, discussion headings and preserved single-block behavior; 457 tests, 41 HTTP scenarios and all four live disposable-page criteria pass. The fixture was trashed.

## 2026-10-31
* **Addition**: IR-17 requests an opt-in CommonMark rendering of a page's block tree from `ntn page get`, so markdown consumers stop reimplementing a converter for Notion-flavored markdown.

## 2026-10-27
* **Addition**: IR-16 requests a post-write check that every replacement of a multi-replacement page edit was applied.

## 2026-10-26
* **Addition**: IR-15 requests that ntn answer user lookups from people seen on pages when a personal access token is refused the user directory.
* **Addition**: IR-14 requests retries for non-JSON 502, 503 and 504 responses from Notion's edge proxy.
* **Addition**: IR-13 requests that the error boundary also contain UnknownHTTPResponseError and RequestTimeoutError.

## 2026-10-23
* **Addition**: IR-12 requests that `ntn comment list <page>` also list inline discussions on the page's blocks.

## 2026-10-22
* **Update**: IR-11 is completed. `page set` folds repeated `+=` and `-=` on one property in order and sends one value per property; unit tests cover AC-1 to AC-3 and the help documents the ordering.

## 2026-10-16
* **Addition**: IR-11 requests that repeated `+=` and `-=` assignments to one relation in `ntn page set` apply in order.

## 2026-10-15
* **Addition**: IR-10 requests comment rich text in `ntn comment list --json` and `comment add --json`.

## 2026-10-13
* **Update**: IR-5 completed in 323c910 through ExecPlan 53: clean create JSON passes property/file/alias and 0/100/101/201-block fixtures, failure recovery and exact human output; live 101-block auto-alias create passes jq; Cabal/Nix each pass 394 tests; scratch resources and alias cleaned up.
* **Update**: IR-6 completed by ExecPlan 56: terminal and nonterminal confirmation passed, UUID/alias/URL deletion trashed disposable pages, Notion UI restoration recovered exact content and query membership, and 381 tests passed.

## 2026-10-12
* **Update**: IR-4 completed by ExecPlan 55: grouped JSON file/stdin filters match a live eight-row truth table and direct API; legacy flags retain their meaning; 364 unit tests and command fixture pass; scratch database trashed.
* **Update**: Completed by ExecPlan 57: soft breaks join with spaces; both explicit hard breaks preserve newlines in parser and live fixtures.
* **Update**: Completed by ExecPlan 57: block Markdown opt-in and existing comment Markdown passed live annotations, links, code, mentions, replies and plain-mode checks.
* **Update**: Completed by ExecPlan 57: strict user/page mentions passed parser fixtures and live page creation; scratch resources trashed.
* **Update**: IR-3 completed by ExecPlan 54: named two-way relation creation, unchanged one-way defaults, 279 unit tests, seven HTTP fixture scenarios, and live schema/row synchronization acceptance; all disposable resources trashed.
* **Update**: Linked unfinished IR-3 through IR-9 to ExecPlans 53 through 57 with individual Mina intentions. IR-1 and IR-2 remain completed; IR-8 records its already-shipped comment Markdown support and remaining block work.
* **Addition**: IR-3 requests two-way relations from `ntn datasource add-prop`.
* **Addition**: IR-4 requests grouped AND/OR filter conditions in `ntn datasource query`.
* **Addition**: IR-5 requests `--json` output from `ntn page create`.
* **Addition**: IR-6 requests an `ntn page delete` command.
* **Addition**: IR-7 requests mention tags in markdown sent to `ntn page create`.
* **Addition**: IR-8 requests inline markdown in `ntn block add`, `block update` and `comment add`.
* **Addition**: IR-9 requests that soft line breaks in markdown become spaces.

## 2026-09-15
* **Addition**: IR-1 requests `ntn page edit`, exposing Notion's page markdown update endpoint
for targeted search-and-replace and insert edits that fail instead of overwriting changes made
in Notion.
* **Addition**: IR-2 requests that `ntn page get --markdown` report truncated markdown and
unknown block IDs instead of discarding them.
* **Update**: IR-1 is completed. `ntn page edit` shipped with unit-tested request encoding and
live acceptance evidence for AC-1 through AC-6.
* **Update**: IR-2 is completed. `ntn page get --markdown` warns on stderr about truncated
markdown and unknown blocks, `--strict` exits 3, and `--markdown --json` returns all three fields.
