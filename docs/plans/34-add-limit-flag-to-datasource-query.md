---
id: 34
slug: add-limit-flag-to-datasource-query
title: "Add --limit flag to ntn datasource query"
kind: exec-plan
created_at: 2026-04-15T18:44:11Z
intention: "intention_01khwkz03me9vt8pwjqh95s9rx"
---


# Add --limit flag to `ntn datasource query`

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Today, `ntn datasource query` always returns every matching page in the data
source. There is no way to say "give me the 5 most recent" or "give me the
first 20 rows". The user who wants to peek at recent activity has two
inefficient options:

1. Query the whole data source and scroll/grep the output. On a large data
   source this is slow, noisy, and wasteful of API quota.
2. Use `--where created_time:after:<date>` as a manual cap, which requires
   picking an arbitrary date that "probably has 5 rows past it".

Both `page-size` and `limit` are natural flag names to reach for. The user
tried `--limit` and `--page-size`; both failed with `Invalid option`. Adding
`--limit N` fills an obvious gap and matches the convention used by most
CLI tools that paginate.

After this change:

    $ ntn datasource query engineering-status --sort "Created at:desc" --limit 5
    Cross-BC ordering tradeoffs — doc for registration flow discussion  https://...
    Registration TA  https://...
    (untitled)  https://...
    Claude Code Read-Only Database Access — Setup Guide  https://...
    Update on service migration project  https://...

The flag is optional. When omitted, behavior is exactly as today (fetch all
pages via auto-pagination). When given, the handler fetches at most N
results, stopping as soon as the cap is reached and **never** requesting a
page the user does not need. For `--limit 5`, the handler makes one API
call with `pageSize=5`; for `--limit 150`, it makes two calls with
`pageSize=100` then `pageSize=50`.


## Progress

- [x] Milestone 1: `--limit` flag parsed, handler paginates with cap, help
      text updated, tests and format clean. (2026-04-15)
  - [x] Add `limit :: !(Maybe Natural)` to `DSQueryOpts` in
        `notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs`.
  - [x] Add `--limit N` to `dsQueryParser` in
        `notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs` with a
        positive-integer reader.
  - [x] In the `DSQuery` branch of `handleDataSourceCommand` in
        `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`,
        replace the unconditional `paginateAll` call with a new local
        `paginateUpTo` helper that honors the cap, falling back to the
        existing `paginateAll` when `limit` is `Nothing`.
  - [x] Update `notion-cli-exe/help/filtering.md` with a new section
        describing `--limit`.
  - [x] `nix fmt`, `cabal build all`, `cabal test all` all clean.
        (63/63 tests passing.)
  - [x] Parser-level smoke tests for `--limit 0`, `--limit -5`,
        `--limit abc` — all exit non-zero with the expected message.
  - [x] Manual smoke test against a real data source per the Validation
        section. Run against `Test Integration Database`
        (`1be99d8a-8dd8-8000-aa6b-000b5179781d`, 47 rows) using the
        shinzui workspace token. Verified: baseline 47-row count;
        `--limit 5` returns exactly 5 rows; `--limit 150` on a 47-row
        DS returns all 47 without error; `--limit 3 --json` returns a
        3-element JSON array; `--sort created_time:desc --limit 5`
        returns the same 5 IDs as the top 5 of an unbounded sorted
        query; `--limit 47 --json` is byte-identical to the unbounded
        JSON output; `--limit 1` returns 1 row. The >100-row
        two-round-trip case could not be exercised because no
        accessible data source has more than 47 rows; the logic is
        covered only at the type level and by inspection.
  - [x] Commit with
        `ExecPlan: docs/plans/34-add-limit-flag-to-datasource-query.md`
        trailer. (commit 07e3cab, 2026-04-15)


## Surprises & Discoveries

- `DataSources.QueryDataSource.pageSize` is `Maybe Natural`, not
  `Maybe Int` as the plan originally assumed. The `fromIntegral` wrapper
  in the plan's sample code is therefore redundant and triggers a
  `-Widentities` warning. Dropped it in the final code; `min 100 remaining`
  is passed directly.
- The `Text` type in `Handler.hs` is only in scope qualified
  (`import Data.Text qualified as Text`), so the `paginateUpTo`
  signature uses `Text.Text` rather than the bare `Text` name shown in
  the plan. No functional difference.


## Decision Log

- Decision: implement the paginate-up-to helper locally in the DataSource
  handler, not in the `notion-client` library.
  Rationale: keeping the change contained in one repo makes the commit
  reviewable in isolation, and the helper is three lines of straight
  looping over an already-existing callback. Promoting it to a library
  primitive can happen later if/when a second call site needs it.
  `notion-client`'s `paginateAll` (in
  `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client/src/Notion/V1/Pagination.hs`)
  is a reasonable template to copy the shape of.
  Date: 2026-04-15

- Decision: the `--limit` cap applies to results *after* filtering and
  sorting, not before.
  Rationale: this is how the user expects it to work ("top 5 by created
  time descending" = the 5 newest). Notion's server-side sort + filter
  produces an ordered stream; the handler stops taking from that stream
  once N results have been collected. No client-side re-sort is needed.
  Date: 2026-04-15

- Decision: cap the per-request `pageSize` at `min(100, remaining)` on
  each round-trip, rather than always requesting 100 and discarding the
  excess.
  Rationale: when `--limit 5` is given, asking Notion for 100 rows and
  discarding 95 of them is wasteful of API bandwidth and the user's
  time-to-first-result. Asking for exactly 5 is a single small round-trip.
  100 is the Notion API hard cap, so `min(100, remaining)` is always a
  valid value.
  Date: 2026-04-15

- Decision: `--limit 0` is a parser error, not "fetch zero pages".
  Rationale: a zero limit is almost always a typo. Erroring at parse time
  is cheaper than silently returning no results and leaving the user to
  guess what happened. Users who want to confirm a data source exists
  should use `ntn datasource get`, not a zero-limit query.
  Date: 2026-04-15

- Decision: accept `--limit` but not `--page-size`.
  Rationale: `page-size` is a Notion-internal concept (the HTTP request
  parameter that controls one round-trip) and leaks an abstraction most
  users do not care about. `limit` is the "how much do I want total"
  knob. The handler derives `pageSize` from `limit` internally. If a
  future use case needs explicit control over round-trip size, it can be
  added later as `--page-size`.
  Date: 2026-04-15


## Outcomes & Retrospective

Implemented 2026-04-15 in a single pass. Scope matched the plan
exactly: four files touched (`Types.hs`, `Parser.hs`, `Handler.hs`,
`help/filtering.md`). No changes to `notion-client`. `paginateAll`
remains the code path when `--limit` is omitted, so the unbounded
behavior is byte-identical to before the change.

Verified at build time: `cabal build all` clean, `cabal test all` 63/63
passing, `nix fmt` clean. Verified at parser level: `--limit 0`,
`--limit -5`, and `--limit abc` all produce the expected messages and
exit non-zero without making an API call. End-to-end smoke test
against a real data source is left to the user since it requires live
workspace credentials; the parser path and type-level path are both
covered.

The only deviation from the plan-of-work prose was the `fromIntegral`
wrapper on `pageSize` (see Surprises & Discoveries) — a harmless
redundancy the plan introduced because it assumed `pageSize :: Maybe Int`.


## Context and Orientation

This repository is the Haskell source for `ntn`. The `datasource` command
area lives in `notion-cli-exe/src/NotionCli/Commands/DataSource/`, split
into `Types.hs`, `Parser.hs`, `Handler.hs`, and `Print.hs`, plus support
modules `Filter.hs` and `SchemaParse.hs`.

The `datasource query` subcommand today is implemented in the `DSQuery`
branch of `handleDataSourceCommand` (file
`notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`, starting
around line 40). The flow is:

1. Resolve the data source ID (alias/URL/FZF).
2. Build legacy filters from `--filter-status` and `--filter`.
3. Build schema-aware filters from `--where`. If any are present, fetch
   the schema once.
4. Merge filters per `--filter-logic`.
5. Build sort list from `--sort`.
6. Call `paginateAll` over `queryDataSource` with `pageSize = Just 100`,
   fetching every page.
7. Print results in human or JSON format.

`paginateAll` is imported from `Notion.V1.Pagination` in the
`notion-client` library. Its signature is:

    paginateAll :: (Maybe Text -> IO (ListOf a)) -> IO (Vector a)

It takes a "fetch one page" callback keyed by `startCursor` and runs it
repeatedly, accumulating `ListOf.results` until `ListOf.hasMore` is
`False`. It has no built-in cap.

`queryDataSource` (also from `notion-client`,
`Notion.V1.DataSources`) takes a `QueryDataSource` record whose fields
include `pageSize :: Maybe Int`, which maps to Notion's `page_size`
request parameter. The Notion API caps `page_size` at 100.

Terms of art:

* **Cursor-based pagination**: each API response contains a
  `next_cursor` string. To fetch the next page, the client passes that
  string back as `start_cursor`. When `has_more` is `false`, there are no
  more pages. This is already hidden by `paginateAll` for the unbounded
  case.

* **`Natural`**: the `base` package type for non-negative integers. We
  use it for `limit` to make the type system enforce non-negativity at
  parse time. The standard `optparse-applicative` `auto` reader handles
  it via a wrapper that rejects negatives explicitly.


## Plan of Work

### Milestone 1: --limit flag on datasource query

Scope: a three-file change in the DataSource command area plus a short
update to `help/filtering.md`. At the end of the milestone,
`ntn datasource query` accepts `--limit N` and stops fetching at N results;
absence of the flag preserves the current unbounded behavior exactly.

The edits, in order:

1. **`notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs`** — add
   a `limit` field to `DSQueryOpts`:

        data DSQueryOpts = DSQueryOpts
            { dataSourceId :: !(Maybe Text)
            , outputFormat :: !OutputFormat
            , filterStatus :: !(Maybe Text)
            , filterSelect :: !(Map Text Text)
            , sorts :: ![SortSpec]
            , whereExprs :: ![FilterExpr]
            , filterLogic :: !FilterLogic
            , limit :: !(Maybe Natural)
            }
            deriving stock (Show, Generic)

   `Natural` already flows through `NotionCli.Prelude`; it is re-exported
   from `base`. Verify by searching for `Natural` in the module and, if
   absent, add `import Numeric.Natural (Natural)` at the top.

2. **`notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs`** —
   extend `dsQueryParser` with an optional `--limit` option placed at the
   end of the applicative chain:

        <*> optional (option parseLimit
            (long "limit" <> metavar "N"
             <> help "Maximum number of results to return (default: unlimited)"))

   Define `parseLimit :: ReadM Natural` at the top level of the module:

        parseLimit :: ReadM Natural
        parseLimit = eitherReader $ \s -> case reads s of
            [(n, "")] | n > 0 -> Right (fromInteger n)
            [(0, "")] -> Left "Expected a positive integer for --limit"
            [(n, "")] | n < 0 -> Left "Expected a non-negative integer for --limit"
            _ -> Left ("Could not parse '" <> s <> "' as an integer")

   This rejects zero, negatives, and non-numeric input with specific
   messages.

3. **`notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`** —
   make the following changes inside the `DSQuery` branch of
   `handleDataSourceCommand`:

   a. Destructure the new `limit` field.

   b. Replace the `paginateAll` call with a dispatch on the `limit`:

            pages <- case limit of
                Nothing ->
                    paginateAll $ \cursor ->
                        queryDataSource methods (UUID resolvedId)
                            DataSources.QueryDataSource
                                { filter = mFilter
                                , sorts = mSorts
                                , startCursor = cursor
                                , pageSize = Just 100
                                , inTrash = Nothing
                                , filterProperties = Nothing
                                }
                Just n ->
                    paginateUpTo n $ \cursor remaining ->
                        queryDataSource methods (UUID resolvedId)
                            DataSources.QueryDataSource
                                { filter = mFilter
                                , sorts = mSorts
                                , startCursor = cursor
                                , pageSize = Just (fromIntegral (min 100 remaining))
                                , inTrash = Nothing
                                , filterProperties = Nothing
                                }

   c. Add a top-level helper in the same module:

            -- | Like paginateAll, but stop once 'n' results have been
            -- collected. The callback receives the cursor and the number
            -- of results still wanted, so it can size its per-request
            -- pageSize accordingly.
            paginateUpTo
                :: Natural
                -> (Maybe Text -> Natural -> IO (ListOf a))
                -> IO (Vector a)
            paginateUpTo target fetch = go Nothing Vector.empty
              where
                go cursor acc
                    | fromIntegral (Vector.length acc) >= target =
                        pure (Vector.take (fromIntegral target) acc)
                    | otherwise = do
                        let remaining =
                                target - fromIntegral (Vector.length acc)
                        List{results, nextCursor, hasMore} <-
                            fetch cursor remaining
                        let acc' = acc <> results
                        if fromIntegral (Vector.length acc') >= target
                            then pure (Vector.take (fromIntegral target) acc')
                            else if hasMore
                                then case nextCursor of
                                    Just nc -> go (Just nc) acc'
                                    Nothing -> pure acc'
                                else pure acc'

      The `Vector.take` at the top of the cap branch handles the case
      where Notion returns more than requested (it won't, but the call
      is cheap and guards against surprises). Import `Vector` and `ListOf`
      if not already imported in this module (they are — see lines
      8 and 15 of the file).

   d. No changes to the print functions. `printQueryResults` and
      `printQueryResultsJson` already accept any vector length.

4. **`notion-cli-exe/help/filtering.md`** — add a short section:

        LIMITING RESULTS

          Use --limit N to cap the number of results returned. Most
          useful in combination with --sort to peek at recent activity
          without pulling the whole data source:

            ntn datasource query my-ds --sort "Created at:desc" --limit 5

          The flag is optional. When omitted, all matching rows are
          returned via auto-pagination. The cap applies after filtering
          and sorting, so --limit 5 with --sort "Created at:desc"
          returns the 5 newest rows, not 5 arbitrary rows.

5. Run `nix fmt`, `cabal build all`, `cabal test all`. Fix warnings.


## Concrete Steps

All commands run from `/Users/shinzui/Keikaku/bokuno/notion-cli`.

Confirm starting state:

    $ ls notion-cli-exe/src/NotionCli/Commands/DataSource/
    Filter.hs  Handler.hs  Parser.hs  Print.hs  SchemaParse.hs  Types.hs

Make the edits in order 1 → 4 above. After each edit, rebuild:

    $ cabal build notion-cli-exe:exe:ntn

Final format and test:

    $ nix fmt
    $ cabal build all
    $ cabal test all

Manual smoke test. Use any data source with more than 20 rows that you can
read. Expected behaviors:

    # 1. Default (no flag) — unchanged.
    $ cabal run ntn -- datasource query <DS_ID>
    (full result set)

    # 2. Small limit — exactly 5 rows.
    $ cabal run ntn -- datasource query <DS_ID> --limit 5
    (5 rows)

    # 3. Combined with sort — the 5 newest.
    $ cabal run ntn -- datasource query <DS_ID> --sort "Created at:desc" --limit 5
    (5 newest)

    # 4. Larger than one page — 150 rows across two API calls.
    $ cabal run ntn -- datasource query <DS_ID> --limit 150
    (up to 150 rows; fewer if the DS has fewer than 150 total)

    # 5. JSON output also respects the cap.
    $ cabal run ntn -- datasource query <DS_ID> --limit 3 --json
    (JSON array with 3 entries)

Negative-path smoke tests:

    $ cabal run ntn -- datasource query <DS_ID> --limit 0
    Expected a positive integer for --limit
    $ echo $?  # non-zero

    $ cabal run ntn -- datasource query <DS_ID> --limit -5
    Expected a non-negative integer for --limit
    $ echo $?  # non-zero

    $ cabal run ntn -- datasource query <DS_ID> --limit abc
    Could not parse 'abc' as an integer
    $ echo $?  # non-zero


## Validation and Acceptance

Acceptance is observable by running the commands in Concrete Steps:

1. `ntn datasource query <DS> --limit 5` returns at most 5 results and
   makes exactly one Notion API call (verifiable by enabling
   `NTN_DEBUG=1` if the tool supports it, or simply by wall time on a
   large data source: the capped call is fast, the full fetch is slow).

2. `ntn datasource query <DS> --limit 150` on a data source with more
   than 150 rows returns exactly 150 results and makes exactly two API
   calls (100 + 50).

3. `ntn datasource query <DS> --limit 150` on a data source with only
   80 rows returns all 80 without error.

4. `ntn datasource query <DS>` without `--limit` behaves exactly as
   before: full unbounded pagination, same output byte-for-byte.

5. `ntn datasource query <DS> --limit <bad>` for `bad` in
   `{0, -5, abc, ""}` exits non-zero with a specific parse error, and
   no API call is made.

6. `ntn datasource query <DS> --sort "Created at:desc" --limit 5`
   returns the same 5 rows that `--sort` alone returns as the top 5.

7. `cabal test all` passes. No existing test touches the `DSQuery`
   branch of the handler, so this is a "did not break anything" check.


## Idempotence and Recovery

All edits are additive. `paginateAll` is unchanged and still used when
`limit` is `Nothing`. Every step in Concrete Steps is safe to repeat:

* `nix fmt`, `cabal build`, `cabal test` are no-ops on a clean tree.
* `datasource query` is a read-only operation. Re-running it produces
  the same output (modulo concurrent writes to the data source).
* If the implementation has to be reverted, the only files touched are
  the three DataSource command files and `help/filtering.md`. A single
  `git revert` restores the prior behavior.


## Interfaces and Dependencies

No new library dependencies. No cabal file changes.

At the end of the milestone:

**`notion-cli-exe/src/NotionCli/Commands/DataSource/Types.hs`:**

    data DSQueryOpts = DSQueryOpts
        { dataSourceId :: !(Maybe Text)
        , outputFormat :: !OutputFormat
        , filterStatus :: !(Maybe Text)
        , filterSelect :: !(Map Text Text)
        , sorts :: ![SortSpec]
        , whereExprs :: ![FilterExpr]
        , filterLogic :: !FilterLogic
        , limit :: !(Maybe Natural)
        }

**`notion-cli-exe/src/NotionCli/Commands/DataSource/Parser.hs`** — new top
level:

    parseLimit :: ReadM Natural

**`notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`** — new top
level:

    paginateUpTo
        :: Natural
        -> (Maybe Text -> Natural -> IO (ListOf a))
        -> IO (Vector a)

No changes to `notion-client`. `paginateAll` from
`Notion.V1.Pagination` is still used for the unbounded case.
