---
id: 50
slug: add-a-page-edit-command-for-targeted-markdown-updates
title: "Add a page edit command for targeted markdown updates"
kind: exec-plan
created_at: 2026-09-15T20:21:13Z
intention: "intention_01m2kbk7the8stsjc8d8b7j1fk"
provenance:
  created_by:
    model: "claude-opus-5[1m]"
    harness: "claude-code"
    at: 2026-09-15T20:21:13Z
  revisions:
    - model: "claude-opus-5[1m]"
      harness: "claude-code"
      at: 2026-09-15T20:31:04Z
      mode: "implement"
      note: "Milestones 1-4 implemented"
---

# Add a page edit command for targeted markdown updates

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.


## Purpose / Big Picture

Today `ntn` (the executable built from `notion-cli-exe`) can only change existing page content
one block at a time, and `ntn block update` replaces a block's whole text with one unformatted
run. That erases bold text, links and @mentions a person added in Notion, and it silently
overwrites a block that changed since the caller last read it. An agent that edits a page a
person also edits by hand cannot use it safely.

After this plan, `ntn page edit PAGE` exposes Notion's page markdown update endpoint
(`PATCH /v1/pages/{page_id}/markdown`). A caller can replace exact passages of a page's
markdown, replace a selected range, or insert new markdown after a passage or at the start or
end of the page. Notion itself locates the passage; if a person changed it in the meantime,
the passage no longer matches, Notion rejects the edit, the page is left untouched, and `ntn`
exits with a dedicated status (3) and names which search string failed, so an agent knows to
re-read the page and redraft rather than retry. Everything outside the edited passage — its
formatting, mentions, block IDs and comments — is left to Notion and survives.

To see it working, run against a scratch page:

```bash
ntn page get scratch --markdown            # shows "Status: draft"
ntn page edit scratch --replace "Status: draft" --with "Status: **ready**"
ntn page get scratch --markdown            # shows "Status: **ready**"
ntn page edit scratch --replace "Status: draft" --with "x"; echo "exit=$?"
# stderr names the unmatched string "Status: draft"; exit=3; page unchanged
```

This plan implements improvement request IR-1,
[docs/improvement-requests/add-a-page-edit-command-for-targeted-markdown-updates.md](../improvement-requests/add-a-page-edit-command-for-targeted-markdown-updates.md)
(canonical URI `mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-1`), requested
by the `weekly-status-update` skill in `mori://shinzui/tan-os`. Its six acceptance criteria
AC-1 … AC-6 are restated in Validation and Acceptance below.


## Progress

- [x] (2026-09-15 20:31Z) Milestone 1 (prototype): created scratch page
      `3dc99d8a-8dd8-817c-8d11-ddf17d976a45` ("ntn edit probe", child of the `test-page` alias)
      and probed Q1–Q7 with `curl`; results in Surprises & Discoveries. Q3 contradicted the
      plan (multi-update edits silently skip unmatched strings), which added the pre-flight
      check decision below.
- [x] (2026-09-15 20:45Z) Milestone 2: add the pure module
      `notion-cli-exe/src/NotionCli/Commands/Page/Edit.hs` (request building, replace-file
      decoding, mismatch diagnosis, `requestUpdates`, `summarizeNotionMessage`).
- [x] (2026-09-15 20:45Z) Milestone 2: add `notion-cli-exe/test/NotionCli/Commands/Page/EditTest.hs`,
      register it in `notion-cli-exe/test/Spec.hs` and the cabal test-suite. `cabal test
      notion-cli-test -p "Page edit"` reports `All 33 tests passed`; the full `nix flake check -L`
      runs at the end of Milestone 3.
- [x] (2026-09-15 21:00Z) Milestone 3: add `PageEdit` to
      `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` and its parser in
      `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`.
- [x] (2026-09-15 21:00Z) Milestone 3: add `handlePageEdit` (file/stdin reading, multi-update
      pre-flight, error classification, exit statuses 0/1/2/3) in
      `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`.
- [x] (2026-09-15 21:00Z) Milestone 3: document the command in `notion-cli-exe/help/pages.md` and
      `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md`. `nix fmt` and
      `nix flake check -L` pass (`All 238 tests passed`).
- [x] (2026-09-15 21:05Z) Milestone 4: live acceptance runs for AC-1 … AC-6 against scratch page
      `3dc99d8a-8dd8-815e-b039-f871e7684d24` ("ntn edit acceptance") with the freshly built
      binary; evidence in Outcomes & Retrospective.
- [x] (2026-09-15 21:15Z) Milestone 4: set IR-1 `status: completed` (with `completedAt`,
      `resolution`, `targetPlan`) and logged it in `docs/improvement-requests/log.md`; wrote
      `docs/adr/0002-page-content-edits-use-exact-match-markdown-updates.md`; filled Outcomes &
      Retrospective.
- [ ] Optional cleanup for a person: archive the two scratch pages ("ntn edit probe" and
      "ntn edit acceptance", children of the `test-page` alias) in Notion. `ntn` cannot archive
      pages, so they were left in place.


## Surprises & Discoveries

- Observation (during planning): the `notion-client-0.8.0.0` release that `ntn` already depends
  on includes `InsertContentRequest.position :: Maybe InsertPosition` and typed
  `APIErrorCode` values such as `ValidationError`. The improvement request lists these as future
  library work (its "EP-2" and "EP-6"); no library change is needed.
  Evidence: `src/Notion/V1/Pages.hs` and `src/Notion/V1/Error.hs` in
  `mori://shinzui/notion-client` at tag `v0.8.0.0`; `notion-cli-exe/notion-cli-exe.cabal`
  requires `notion-client >=0.8 && <0.9`.
- Observation (during planning): optparse-applicative, the command-line parser library `ntn`
  uses, cannot give one option two arguments, so the request's literal `--replace OLD NEW`
  syntax is not expressible. See the Decision Log for the chosen `--replace OLD --with NEW`
  syntax.

The following observations come from Milestone 1 (2026-09-15, Notion-Version `2026-03-11`,
scratch page `3dc99d8a-8dd8-817c-8d11-ddf17d976a45`).

- Q1: a single unmatched `old_str` is rejected and the page is byte-identical afterwards
  (`diff` against the saved markdown printed nothing). Notion's message names the string.

  ```text
  {"status":400,"code":"validation_error","message":"No matches found for Status: nope."}
  UNCHANGED
  ```

- Q2: a string that matches twice is rejected, page unchanged. The message names it and the count.

  ```text
  {"status":400,"code":"validation_error","message":"Multiple matches found for \"- [ ] todo\". Found 2 matches. Set replaceAllMatches to true ..."}
  ```

- Q3 (contradicts the plan's assumption): when one update in a multi-update `update_content`
  matches and changes the page, an unmatched `old_str` in the same request is **silently
  ignored**; Notion answers 200 and applies the matching update. The order does not matter.
  Notion only reports "No matches" when nothing in the request changed the page (every string
  unmatched, or the matched updates were no-ops such as `old_str == new_str`). A duplicate match
  anywhere in the request is still rejected atomically (nothing applied).

  ```text
  [matched "Status: draft"->"Status: probe", unmatched "Status: nope"]   HTTP 200, first applied
  [unmatched "Zzz missing", matched "Status: probe"->"Status: probe2"]   HTTP 200, second applied
  [matched "Owner: @name"->"Owner: @someone", duplicate "- [ ] todo"]    HTTP 400 Multiple matches, UNCHANGED
  [identity "Owner: @"->"Owner: @", unmatched "Qqq nothing here"]        HTTP 400 No matches
  [unmatched "Qqq nothing", unmatched "Www nothing"]                     HTTP 400 "No matches found for Qqq nothing\nWww nothing."
  ```

  So Notion alone does not satisfy AC-2 for several `--replace` pairs; see the pre-flight
  decision in the Decision Log.

- Q4: `allow_deleting_content` does not guard ordinary blocks. Replacing `"- [ ] todo\n- [ ] todo"`
  with `"- [ ] todo"` deleted a to-do block with HTTP 200 and no flag. The flag guards child pages
  and databases: removing a `<page url="…">probe child</page>` line, with `update_content` or
  `replace_content_range`, was rejected with `validation_error` (page unchanged):

  ```text
  This operation would delete 1 child page(s) or database(s):
  - page: "probe child" (id: 3dc99d8a-8dd8-816c-9d31-de1fce4197f7)
  To proceed, either:
  1. Include these items in content using <page url="..."> or <database url="..."> tags, OR
  2. Set allow_deleting_content: true to confirm deletion.
  ```

  This is a `validation_error` that is not a match failure, so the diagnosis must cope with it.

- Q5: a `<mention-user url="user://e62befc8-…"/>` tag in `new_str` becomes a real mention, and
  `**ready**` becomes bold rich text:

  ```text
  ntn block get <owner block> --json | jq '.paragraph.rich_text | map({type, plain_text})'
  [{"type":"text","plain_text":"Owner: "},{"type":"mention","plain_text":"@Nadeem Bitar"}]
  ```

- Q6: every block ID is unchanged after a two-pair edit, **including the two edited blocks**, and
  comments on both an untouched block and an edited block are identical before and after
  (`diff` of `ntn block children --json` IDs showed only text changes on the same IDs;
  `ntn comment list --block …` diffs were empty). Note `ntn block children --json` returns an
  object `{"blocks": [...]}`, not a bare array, so the jq path is `.blocks[]`.

- Q7: `insert_content` with `position` `end`, `start`, and with `after` all return 200 and only add
  lines (markdown `diff` shows three `>` additions, and the existing block IDs are unchanged; the new
  lines get new block IDs). An unmatched `after` or `content_range` selector is a `validation_error`
  whose message embeds the **entire current page markdown**:

  ```text
  String not found: <pattern>Status: gone...Status: gone</pattern> in current version of the page <target># Edit probe ...
  ```

  Printing that verbatim would dump the page on stderr, so ntn cuts the message at `<target>`.

- Response markdown from a successful edit was exactly the local application of the replacements
  to the previous markdown (for the Q5/Q6 two-pair edit), and GET markdown has no trailing newline.


## Decision Log

- Decision: Spell pairs as `--replace OLD --with NEW` (both repeatable, paired by position) and
  single-selector operations as `--insert-after SELECTION` / `--replace-range SELECTION` with the
  new markdown supplied by `--content TEXT` or `--content-file PATH`.
  Rationale: optparse-applicative options take exactly one argument. Pairing the i-th
  `--replace` with the i-th `--with` keeps command-line order, is easy to validate (counts must
  match), and stays readable. The request's two-argument spellings are otherwise preserved in
  meaning.
  Date: 2026-09-15

- Decision: Multi-line and mention-bearing values come from files, with `-` meaning stdin:
  `--replace-file PATH` holds a JSON array of `{"old_str", "new_str", "replace_all_matches"?}`
  objects and `--content-file PATH` holds raw markdown. At most one of them may be `-`. A value
  prefix convention such as `@file` is rejected because markdown legitimately starts with `@`
  (for example the `@name` text that AC-5 replaces).
  Rationale: IR-1 asks for a file or stdin form; a JSON array mirrors the wire format exactly.
  Date: 2026-09-15

- Decision: `--replace`/`--with` flags and `--replace-file` cannot be combined in one call.
  Rationale: one source of edits keeps ordering unambiguous; a caller needing both can put all
  pairs in the file.
  Date: 2026-09-15

- Decision: Whole-page `replace_content` is not exposed.
  Rationale: it is the operation that can overwrite a person's edits, and IR-1 excludes it.
  Date: 2026-09-15

- Decision: Exit statuses for `ntn page edit` are 0 on success; 2 for invalid flag combinations
  detected before any request is sent; 3 when Notion answers the edit with `validation_error`
  (the page is unchanged and the caller should re-read and redraft); 1 for every other failure
  (auth, not found, network, timeouts, unexpected errors). optparse-applicative's own parse
  errors keep its existing status 1.
  Rationale: IR-1 asks that an unmatched `old_str` be distinguishable from network or auth
  failures "ideally by exit status". Status 3 is new to `ntn`; no other command uses 2 or 3
  (`grep -rn ExitFailure notion-cli-exe/src` shows only 1). Milestone 1 confirms that an
  unmatched string actually produces `validation_error`; if it does not, revise this decision.
  Date: 2026-09-15

- Decision: After a `validation_error`, `ntn` fetches the page's current markdown with
  `retrievePageMarkdown` and reports each `old_str` that occurs zero times, or more than once
  without `replace_all_matches`, naming it on stderr.
  Rationale: AC-2 requires the message to name the failing string whatever Notion's own message
  says. The fetch happens only after Notion already refused the edit, so it is purely diagnostic
  and cannot reintroduce a read-then-write race. If the local count finds no problem (Notion's
  matching may normalize text differently), `ntn` says so and still exits 3.
  Date: 2026-09-15

- Decision: `PAGE` is a required positional argument (UUID, alias or Notion URL) rather than
  optional with an fzf picker.
  Rationale: the command is aimed at non-interactive callers that may be feeding stdin, and an
  interactive picker fighting stdin would be confusing. Resolution uses the existing
  `resolveIdOrAlias`.
  Date: 2026-09-15

- Decision: On success print the returned page markdown to stdout (as `ntn page get --markdown`
  does); `--json` prints the whole response object instead. If Notion reports
  `truncated: true`, print a warning to stderr but still exit 0.
  Rationale: AC-1 requires printing the returned markdown; the JSON form exposes `truncated`
  and `unknown_block_ids` for scripts.
  Date: 2026-09-15

- Decision: Begin with a prototyping milestone that calls the endpoint with `curl`.
  Rationale: IR-1 lists behaviours of Notion that are not documented precisely (error code,
  atomicity of multiple updates, mentions, block ID preservation). Their answers change the
  error handling and documentation, so they are settled before code is written.
  Date: 2026-09-15

- Decision: When an edit carries two or more replacements (flag pairs or file entries), `ntn`
  first reads the page's current markdown with `retrievePageMarkdown` and runs
  `diagnoseMismatches` on it. If any string is missing, or matches more than once without
  `replace_all_matches`, `ntn` prints the problems, sends nothing, and exits 3. Only a clean
  pre-flight sends the single `update_content` request. A single replacement skips the
  pre-flight because Notion rejects it strictly on its own (Q1, Q2).
  Rationale: Milestone 1 Q3 showed Notion silently drops an unmatched `old_str` whenever another
  update in the same request applies, which would violate AC-2 ("nothing on the page changes")
  and IR-1's goal of never losing track of a conflict. Splitting into one request per pair was
  rejected because AC-1 requires one request and because a failure mid-sequence would leave a
  partial edit. The pre-flight read cannot itself overwrite anything; the only residual gap is a
  person changing one of the passages in the sub-second window between the read and the write,
  in which case that one replacement is skipped (never an overwrite of the person's text). This
  residual gap is documented in the help text and ADR 0002. Skipping the pre-flight for single
  replacements avoids blocking a valid edit if Notion's matcher ever normalizes differently from
  `Text.count`.
  Date: 2026-09-15

- Decision: `--allow-deleting-content` is documented as confirming the removal of child pages and
  databases, not ordinary blocks, and it remains off by default.
  Rationale: Milestone 1 Q4 showed ordinary blocks can be removed by `update_content` without the
  flag; only child pages/databases require it. The help text must not promise more protection
  than Notion provides.
  Date: 2026-09-15

- Decision: Every `validation_error` from the edit request exits 3, including the child-page
  deletion refusal; the post-failure diagnosis still runs for replace operations and, when it
  finds no match problem, says Notion refused for another reason and shows Notion's message.
  Notion's message is cut before ` in current version of the page <target>` when present.
  Rationale: all observed `validation_error` responses left the page unchanged, and re-reading
  (or adding `--allow-deleting-content` deliberately) is the right reaction to each. Selector
  errors embed the whole page (Q7), which would bury the useful part of the message.
  Date: 2026-09-15


## Outcomes & Retrospective

Delivered (2026-09-15). `ntn page edit PAGE` exposes Notion's exact-match page markdown edits:
`--replace OLD --with NEW` pairs or `--replace-file` JSON, `--replace-all`, `--replace-range`,
`--insert-after`, `--insert-start` and `--insert-end` with `--content` or `--content-file` (both
file options accept `-` for stdin), `--allow-deleting-content` and `--json`. Invalid flags exit
2 before anything is sent. A content mismatch or any `validation_error` exits 3, leaves the page
unchanged, and names the failing search strings. The pure `Page edit` test group has 33 cases,
and `nix flake check -L` passes with 238 tests. IR-1 is marked completed, and ADR 0002 records the
design and the exit-status contract.

Live acceptance evidence (scratch page `3dc99d8a-8dd8-815e-b039-f871e7684d24`, dev binary):

```text
AC-1  ntn page edit P --replace "Status: draft" --with "Status: ready" --replace "Untouched" --with "Still untouched"
      prints the new markdown; diff before/after: exactly lines 2 and 6 changed.
AC-2  (Status changed to "shipped" out of band first)
      ntn page edit P --replace "Status: ready" --with "Status: done"
        ntn: validation_error: No matches found for Status: ready. (request id: 20d939df-…)
        ntn: the page was not changed; these search strings did not match:
          not found: "Status: ready"
        exit=3, cmp before/after: BYTE_IDENTICAL
      ntn page edit P --replace "- [ ] todo" --with "- [x] todo"
          matches 2 times (use --replace-all): "- [ ] todo"      exit=3, BYTE_IDENTICAL
      ntn page edit P --replace "Owner: @name" --with "Owner: someone" --replace "Status: ready" --with "Status: done"
        ntn: the page was not changed; these search strings do not match the current page (nothing was sent):
          not found: "Status: ready"                              exit=3, BYTE_IDENTICAL
AC-3  --insert-after "Status: shipped" --content "Inserted after"; --insert-start --content "Top line";
      printf 'Bottom line' | ... --insert-end --content-file -     each exit=0
      diff shows only the three added lines. A stale selector exits 3 with the message cut
      before the embedded page: "String not found: <pattern>Status: gone...Status: gone</pattern>".
AC-4  unit tests: no allow_deleting_content key without the flag, "allow_deleting_content": true with it.
AC-5  printf '[{"old_str":"Owner: @name","new_str":%s}]' "$(jq -Rs . < new.txt)" | ntn page edit P --replace-file -
      exit=0; ntn block get <owner block> --json →
      [{"type":"text","plain_text":"Owner: "},{"type":"mention","plain_text":"@Nadeem Bitar"}]
AC-6  every pre-existing block ID is unchanged (the diff shows only text changes on the same IDs and
      three new IDs for the inserted lines); comment lists on the untouched heading block and on
      the edited "Untouched paragraph" block are identical before and after.
Extra removing a child page's <page> line without --allow-deleting-content: Notion's message, then
      "every search string is present locally, so Notion rejected the edit for another reason", exit=3.
```

What differed from the plan. Milestone 1 showed that Notion silently skips unmatched strings in
a batch. This added the pre-flight check, `requestUpdates`, and a documented residual race. It
also showed that `allow_deleting_content` protects only child pages and databases, and that
selector errors embed the whole page (hence `summarizeNotionMessage`). The plan's AC-6 scenario
edited the very "Untouched paragraph" it meant to leave alone. The acceptance run therefore
also commented on the heading block, which stayed untouched, and it recorded that the edited
paragraph kept its comment too. `ntn block children --json` returns `{"blocks": [...]}`, so the
jq path is `.blocks[]`. AC-2 simulated the person's edit with a direct API call rather than the
Notion UI. For the matcher, only the text matters, not who made the change.

Remaining. The scratch pages can be archived by a person. There is a sub-second window in which
a concurrent human edit could make Notion skip one replacement of a batch. It is documented in
`ntn help pages` and ADR 0002, and closing it would need Notion to make batches atomic.

Lessons. Probing an undocumented endpoint before writing code paid off: the assumption that
Notion validates every `old_str` was wrong in exactly the case IR-1 cared about.


## Context and Orientation

The repository is a Cabal project with two packages listed in `cabal.project`:
`notion-cli-core` (configuration, aliases, markdown-to-block conversion) and `notion-cli-exe`
(the `ntn` executable and all commands). Nix drives builds: `nix build .#notion-cli-exe -L`
builds the executable and `nix flake check -L` builds and runs the Tasty test suite
`notion-cli-test`. The project instructions in `CLAUDE.md` require `nix fmt` before every
commit.

`ntn` talks to Notion through the Haskell library `notion-client` (canonical project
`mori://shinzui/notion-client`), version 0.8.0.0 from Hackage. The local ADR
[docs/adr/0001-resolve-released-notion-client-packages-from-hackage.md](../adr/0001-resolve-released-notion-client-packages-from-hackage.md)
records that released `notion-client` packages are resolved from Hackage, not a local checkout;
this plan needs nothing beyond the 0.8.0.0 release, so no dependency or Nix change is needed.
No other ADR under `docs/adr/` is relevant. That directory is a plain numbered-file ADR corpus
(`NNNN-slug.md` with `Date:` and `Status:` lines); `mori.dhall` declares no OKF bundle for it.

How a command is wired. `notion-cli-exe/src/NotionCli/Cli.hs` parses arguments and, for API
commands, builds a `Methods` record (a record of `IO` functions, one per Notion endpoint,
from `Notion.V1`) via `withNotionClient` in `notion-cli-exe/src/NotionCli/Client.hs`, then calls
`handlePageCommand` for `ntn page …`. The page command lives in four files:

- `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` — the `PageCommand` sum type
  (`PageGet`, `PageCreate`, `PageLinks`, `PageProps`, `PageSet`) and one options record per
  subcommand.
- `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs` — `pageCommandParser`, an
  optparse-applicative `subparser` with one `command "get" …` entry per subcommand.
- `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` — `handlePageCommand`, a `\case` over
  `PageCommand`. Errors are printed to stderr with `TextIO.hPutStrLn stderr` followed by
  `exitFailure`. `PageGet` with `--markdown` already calls
  `retrievePageMarkdown methods uuid Nothing` and prints the `markdown` field.
- `notion-cli-exe/src/NotionCli/Commands/Page.hs` — re-exports.

Errors from `Methods` functions are thrown as Haskell exceptions. A Notion error response is
`Notion.V1.Error.NotionError`, a record with `status`, `code :: APIErrorCode`, `message`,
`requestId` and more; `APIErrorCode` has constructors such as `ValidationError`,
`Unauthorized`, `ObjectNotFound`, and an `IsString` instance so `code ne == "validation_error"`
also works. `notion-cli-exe/src/NotionCli/Error.hs` exports
`formatNotionError :: NotionError -> Text`, which renders
`ntn: validation_error: <message> (request id: <id>)`. The pattern for catching one is in
`retrieveDataSourceSmart` in `notion-cli-exe/src/NotionCli/Commands/DataSource/Handler.hs`:
`try @SomeException`, then `fromException` to a `NotionError`.

The endpoint types. In `notion-client` module `Notion.V1.Pages` (release 0.8.0.0):

```haskell
data UpdatePageMarkdown
  = UpdateContent UpdateContentRequest          -- JSON type "update_content"
  | ReplaceContent ReplaceContentRequest        -- "replace_content" (not used here)
  | InsertContent InsertContentRequest          -- "insert_content"
  | ReplaceContentRange ReplaceContentRangeRequest -- "replace_content_range"

data UpdateContentRequest = UpdateContentRequest
  { contentUpdates :: Vector ContentUpdate, allowDeletingContent :: Maybe Bool }
data ContentUpdate = ContentUpdate
  { oldStr :: Text, newStr :: Text, replaceAllMatches :: Maybe Bool }
data InsertContentRequest = InsertContentRequest
  { content :: Text, after :: Maybe Text, position :: Maybe InsertPosition }
data InsertPosition = InsertAtStart | InsertAtEnd   -- {"type":"start"} / {"type":"end"}
data ReplaceContentRangeRequest = ReplaceContentRangeRequest
  { content :: Text, contentRange :: Text, allowDeletingContent :: Maybe Bool }

data PageMarkdown = PageMarkdown
  { object :: ObjectType, id :: PageID, markdown :: Text,
    truncated :: Bool, unknownBlockIds :: Vector UUID }
```

JSON field names are snake_case (`content_updates`, `old_str`, `replace_all_matches`,
`allow_deleting_content`, `content_range`) and `Nothing` fields are omitted entirely, because
the library encodes with `omitNothingFields = True`. The `Methods` record provides
`updatePageMarkdown :: PageID -> UpdatePageMarkdown -> IO PageMarkdown` and
`retrievePageMarkdown :: PageID -> Maybe Bool -> IO PageMarkdown`. The library notes that
`content_updates` holds at most 100 entries. Notion's reference types for this endpoint say an
`old_str` must exactly match the page content, and the operation fails when it matches more
than once unless `replace_all_matches` is true. A "selection" (for `after` and `content_range`)
is Notion's ellipsis selector: a snippet of the page's markdown, where `start...end` selects from
the first snippet through the second.

Terms used below. "Conflict-safe" means an edit cannot overwrite text a person changed after
the caller read the page, because the edit names the exact old text and fails if it is gone.
A "scratch page" is a throwaway Notion page shared with the integration whose token `ntn` uses
(from the workspace config or the `NOTION_TOKEN` environment variable).

Test conventions. Tests are Tasty/HUnit modules under `notion-cli-exe/test/`, each exporting
`tests :: TestTree`, listed in `notion-cli-exe/test/Spec.hs` and in the `other-modules` of the
`notion-cli-test` suite in `notion-cli-exe/notion-cli-exe.cabal`. The suite compiles selected
`src` modules directly (`hs-source-dirs: test src`), so any `src` module a test imports must be
listed there too. `notion-cli-exe/test/NotionCli/Commands/CommentTest.hs` shows the pattern for
asserting on a request's JSON (`Aeson.toJSON` plus key presence checks), with the request built
by a pure function in `notion-cli-exe/src/NotionCli/Commands/Comment/Request.hs`.


## Plan of Work

### Milestone 1 — Prototype: settle the endpoint's behaviour with curl

Scope: no Haskell changes. Create a scratch page and call the endpoint directly so the
implementation is built on observed behaviour. At the end, Surprises & Discoveries holds a dated
entry with the request and response for each question below, and the Decision Log is revised if
an answer contradicts it.

Questions to answer:

1. An `update_content` whose `old_str` is absent: HTTP status, `code`, `message`. Does the
   message name the string? Is the page byte-identical afterwards (compare
   `ntn page get --markdown` output with `diff`)?
2. An `old_str` that matches twice without `replace_all_matches`: same questions.
3. Two `content_updates` where the first matches and the second does not: is the first applied
   (non-atomic) or is nothing applied? This decides whether the help text can promise "nothing
   changes".
4. An edit whose `new_str` removes a block, with and without `allow_deleting_content`: what
   happens without it?
5. A `new_str` containing `<mention-user url="user://UUID"/>` (UUID of a real workspace user from
   `ntn user list`): does `ntn block get BLOCK --json` show a rich text item of type `mention`?
6. Block IDs (`ntn block children PAGE --json`) and comments (`ntn comment list PAGE --block
   BLOCK`) before and after an edit, for an untouched block and for the edited block.
7. `insert_content` with `position: {"type":"start"}` and `{"type":"end"}`, and with `after`:
   accepted, and does existing content stay unchanged?

Acceptance: every question has a recorded answer. Discard the scratch files; keep the page for
Milestone 4 if convenient.

### Milestone 2 — Pure request building with unit tests

Scope: a new module `notion-cli-exe/src/NotionCli/Commands/Page/Edit.hs` containing only pure
functions (no `IO`), so every flag combination can be tested without Notion. At the end,
`nix flake check -L` runs new tests proving the JSON sent for each operation, including AC-1's
ordering and AC-4's deleting flag.

The module defines the resolved inputs (flags with any file contents already read), the
operation choice, request building, replace-file decoding and mismatch diagnosis; exact
signatures are in Interfaces and Dependencies. `buildEditRequest` enforces, in this order:

1. Exactly one operation is selected among: replace (one or more `--replace`, or
   `--replace-file`), `--replace-range`, `--insert-after`, `--insert-start`, `--insert-end`.
   Zero or several gives `EditUsageError "choose exactly one of --replace, --replace-file,
   --replace-range, --insert-after, --insert-start, --insert-end"`.
2. Replace: `--replace` and `--replace-file` are not both used (`"--replace/--with and
   --replace-file cannot be combined"`); the number of `--replace` equals the number of `--with`
   (`"--replace and --with must be given the same number of times"`); no `old_str` is empty
   (`"--replace values must not be empty"`); there are between 1 and 100 updates
   (`"at most 100 replacements can be sent in one edit"`). Updates
   keep command-line (or file) order. `--replace-all` sets `replaceAllMatches = Just True` on
   every flag pair and on every file entry that does not set it explicitly; otherwise flag pairs
   carry `Nothing`. `--content`/`--content-file` are rejected here.
3. `--with` without `--replace`, or `--replace-all` with a non-replace operation, is rejected.
4. Range and insert operations require exactly one content source (`--content` text or
   `--content-file`); an empty `SELECTION` is rejected.
5. `--allow-deleting-content` produces `allowDeletingContent = Just True` for replace and
   replace-range and is rejected for insert operations (the insert request has no such field).
   Without the flag the field is `Nothing` and therefore absent from the JSON — ntn never sends
   `allow_deleting_content: true` unless asked (AC-4).
6. `--insert-start` → `InsertContentRequest {after = Nothing, position = Just InsertAtStart}`,
   `--insert-end` → `position = Just InsertAtEnd`, `--insert-after S` → `after = Just S,
   position = Nothing`.

`decodeReplaceFile` parses a JSON array of objects with required string fields `old_str` and
`new_str` and optional boolean `replace_all_matches`, returning a readable error (including the
Aeson message) for anything else. Define a small local `FromJSON` newtype or use
`Aeson.withObject`; `ContentUpdate` in the library only has `ToJSON`.

`diagnoseMismatches pageMarkdown updates` returns, for each update, `NotFound oldStr` when
`Text.count oldStr pageMarkdown == 0`, and `MultipleMatches oldStr n` when `n > 1` and
`replaceAllMatches /= Just True`; matching updates yield nothing. `renderMismatch` turns one into
a stderr line such as `  not found: "Status: draft"` or
`  matches 2 times (use --replace-all): "- [ ] todo"`. Long strings are shown in full; newlines
are escaped as `\n` so each problem stays on one line.

Tests go in `notion-cli-exe/test/NotionCli/Commands/Page/EditTest.hs`, following
`CommentTest.hs`, as a `testGroup "Page edit"`. Required cases: two flag pairs encode as `{"type":"update_content",
"update_content":{"content_updates":[{old_str A,new_str B},{old_str C,new_str D}]}}` in that
order with no `allow_deleting_content` and no `replace_all_matches` keys (AC-1, AC-4);
`--allow-deleting-content` adds `"allow_deleting_content":true` (AC-4); `--replace-all` adds
`"replace_all_matches":true` to every entry; each insert form produces the exact
`insert_content` object (AC-3); replace-range produces `content_range`; every rule in the list
above yields `Left`; `decodeReplaceFile` accepts a two-entry array, preserves a mention tag
string and a multi-line string byte for byte (AC-5), and rejects a non-array and a missing
`new_str`; `diagnoseMismatches` reports not-found, multiple matches, and nothing when
`replace_all_matches` is set.

Register the module: add `NotionCli.Commands.Page.Edit` to the library `exposed-modules` and
both `NotionCli.Commands.Page.Edit` and `NotionCli.Commands.Page.EditTest` to the test-suite
`other-modules` in `notion-cli-exe/notion-cli-exe.cabal`, and add
`NotionCli.Commands.Page.EditTest.tests` to `notion-cli-exe/test/Spec.hs`.

### Milestone 3 — Wire `ntn page edit` into the CLI

Scope: parser, handler, error handling and documentation. At the end `ntn page edit --help`
lists every flag, and the command works end to end against Notion.

In `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`, add the constructor
`PageEdit !PageEditOpts` and the record `PageEditOpts` (fields in Interfaces and Dependencies),
exporting `PageEditOpts (..)`.

In `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`, add
`command "edit" (info (PageEdit <$> pageEditParser <**> helper) (progDesc "Edit page content with exact-match markdown replacements or insertions"))`
and `pageEditParser`, using `strArgument (metavar "PAGE_ID_OR_ALIAS")`, `many (strOption (long
"replace" <> metavar "OLD"))`, `many (strOption (long "with" <> metavar "NEW"))`,
`optional (strOption (long "replace-file" <> metavar "PATH"))`, `switch (long "replace-all")`,
`optional (strOption (long "replace-range" <> metavar "SELECTION"))`,
`optional (strOption (long "insert-after" <> metavar "SELECTION"))`,
`switch (long "insert-start")`, `switch (long "insert-end")`,
`optional (strOption (long "content" <> metavar "MARKDOWN"))`,
`optional (strOption (long "content-file" <> metavar "PATH"))`,
`switch (long "allow-deleting-content")` and `switch (long "json")`, each with a help string that
says `-` means stdin for the two file options. Keep the parser permissive; all combination rules
live in `buildEditRequest` so they are unit tested.

In `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`, add the `PageEdit` case:

1. Resolve the page with `resolveIdOrAlias dir (workspaceName config) (Just PageResource)`.
2. If both `replaceFile` and `contentFile` are `Just "-"`, exit 2 with
   `Error: only one of --replace-file and --content-file can read stdin (-)`.
3. Read `contentFile` (`-` → `TextIO.getContents`, else `TextIO.readFile`) and `replaceFile`
   (`-` → `LBS.getContents`, else `LBS.readFile`, then `decodeReplaceFile`). A missing file or
   decode error prints `Error: …` and exits 2. Read text as UTF-8 regardless of locale by
   using `Data.ByteString` and `Data.Text.Encoding.decodeUtf8'` for the content file too, so
   mention tags and non-ASCII pass through unchanged (AC-5).
4. Build `EditInputs` and call `buildEditRequest`; on `Left (EditUsageError msg)` print
   `Error: <msg>` and `exitWith (ExitFailure 2)`.
5. Pre-flight (added after Milestone 1 Q3): if `requestUpdates request` holds two or more
   updates, call `retrievePageMarkdown methods uuid Nothing` and `diagnoseMismatches`. If the
   list is non-empty, print `ntn: the page was not changed; these search strings do not match
   the current page (nothing was sent):` followed by the `renderMismatch` lines, and
   `exitWith (ExitFailure 3)`. A failure of this read is treated like any other failure of the
   command (step 8).
6. `try @SomeException (updatePageMarkdown methods uuid request)`. On success print `markdown`
   with `TextIO.putStr` (or `Aeson.encodePretty` of the `PageMarkdown` with `--json`, as
   `printPageJson` does), and if `truncated` print
   `warning: Notion returned truncated markdown; run 'ntn page get PAGE --markdown' to see the full page`
   to stderr.
7. On a `NotionError` with `code == ValidationError`: print `formatNotionError` (with the message
   passed through `summarizeNotionMessage`); for a replace
   operation call `retrievePageMarkdown methods uuid Nothing` (itself wrapped in `try`; if that
   fails, skip the diagnosis) and print
   `ntn: the page was not changed; these search strings did not match:` followed by the
   `renderMismatch` lines, or `ntn: the page was not changed; every search string is present
   locally, so Notion rejected the edit for another reason` when the list is empty. For range and
   insert operations print `ntn: the page was not changed; check that the selection matches the
   current page markdown`. Then `exitWith (ExitFailure 3)`. Milestone 1 confirmed every
   observed `validation_error` left the page unchanged, so the wording stands.
8. Any other `NotionError`: print `formatNotionError` and exit 1. Any other exception: rethrow
   with `throwIO` (the runtime prints it and exits 1), matching existing commands.

Documentation: add an "EDITING PAGE CONTENT" section to `notion-cli-exe/help/pages.md` (shown by
`ntn help pages`, embedded at compile time by `NotionCli.Commands.Help.Handler`) covering each
operation, the `--replace-file` JSON shape, stdin, mention tags, `--allow-deleting-content`, the
exit statuses, and the advice "on exit 3, re-read with `ntn page get PAGE --markdown` and
redraft; do not retry unchanged". Also update the intro sentence of that file, which says the
command only fetches and creates. Add one bullet for `ntn page edit` to
`notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` next to the other `ntn page`
bullets, and change the `ntn block update` bullet to note that it replaces the block's whole text
without formatting and that `ntn page edit` is preferred for pages people also edit.

### Milestone 4 — Live acceptance, request status, ADR

Scope: run the acceptance scenarios in Validation and Acceptance against a scratch page and paste
short evidence into Surprises & Discoveries (or Outcomes). Then set `status` in the IR-1 file's
frontmatter to the value the improvement-requests profile uses for delivered work (read the
profile via `mori registry show shinzui/okf-profiles --full` or existing requests to find the
allowed values; do not invent one), add a new ADR
`docs/adr/0002-page-content-edits-use-exact-match-markdown-updates.md` in the same format as
0001 recording that page content edits go through Notion's exact-match markdown endpoint, that
whole-page replacement is deliberately not exposed, and the exit-status contract (2 usage, 3
content mismatch), and fill Outcomes & Retrospective.


## Concrete Steps

All commands run from the repository root `/Users/shinzui/Keikaku/bokuno/notion-cli` unless
stated. `ntn` below means the freshly built binary; either use `./result/bin/ntn` after
`nix build .#notion-cli-exe -L`, or `cabal run ntn --` inside `nix develop`.

Milestone 1. Create a scratch page under a page the integration can access (replace `PARENT`
with its alias or ID) and record its ID:

```bash
cat > "$TMPDIR/scratch.md" <<'EOF'
# Edit probe

Status: draft

- [ ] todo
- [ ] todo

Owner: @name

Untouched paragraph with **bold** and a [link](https://example.com).
EOF
ntn page create --page PARENT --title "ntn edit probe" --markdown "$TMPDIR/scratch.md"
# prints "Created page: https://…" and "Page ID: <PAGE_ID>"
export PAGE_ID=<PAGE_ID>
ntn page get "$PAGE_ID" --markdown > "$TMPDIR/before.md"
```

Probe with curl. `NOTION_TOKEN` must hold the integration token (the one in the ntn workspace
config if `NOTION_TOKEN` is not already set). The API version matches
`notion-cli-exe/src/NotionCli/ClientConfig.hs`:

```bash
notion_patch() {
  curl -sS -X PATCH "https://api.notion.com/v1/pages/$PAGE_ID/markdown" \
    -H "Authorization: Bearer $NOTION_TOKEN" \
    -H "Notion-Version: 2026-03-11" \
    -H "Content-Type: application/json" \
    --data "$1" -w '\nHTTP %{http_code}\n'
}
# Q1 unmatched
notion_patch '{"type":"update_content","update_content":{"content_updates":[{"old_str":"Status: nope","new_str":"x"}]}}'
ntn page get "$PAGE_ID" --markdown | diff "$TMPDIR/before.md" - && echo UNCHANGED
# Q2 multiple matches
notion_patch '{"type":"update_content","update_content":{"content_updates":[{"old_str":"- [ ] todo","new_str":"- [x] todo"}]}}'
# Q3 partial application
notion_patch '{"type":"update_content","update_content":{"content_updates":[{"old_str":"Status: draft","new_str":"Status: probe"},{"old_str":"Status: nope","new_str":"x"}]}}'
ntn page get "$PAGE_ID" --markdown | diff "$TMPDIR/before.md" - && echo UNCHANGED
# Q7 inserts
notion_patch '{"type":"insert_content","insert_content":{"content":"Appended line","position":{"type":"end"}}}'
notion_patch '{"type":"insert_content","insert_content":{"content":"First line","position":{"type":"start"}}}'
notion_patch '{"type":"insert_content","insert_content":{"content":"After status","after":"Status: draft"}}'
```

For Q4–Q6 build the payloads the same way (`allow_deleting_content`, a `<mention-user
url="user://UUID"/>` in `new_str`, and before/after captures of
`ntn block children "$PAGE_ID" --json` and `ntn comment list "$PAGE_ID" --block BLOCK_ID`; add
the comment in the Notion UI or with `ntn comment add`). Record each response in Surprises &
Discoveries as a short `text` block.

Milestones 2 and 3. After editing, format and run the checks:

```bash
nix fmt
nix build .#notion-cli-exe -L
nix flake check -L
```

Expected: the build succeeds and the test log contains a `Page edit` group with every case
`OK`, ending in `All N tests passed`. For faster iteration inside `nix develop`:

```bash
cabal build notion-cli-exe
cabal test notion-cli-test --test-show-details=direct
```

Commit after each milestone with a Conventional Commits message and both trailers, for example:

```text
feat(page): add pure request builder for page edit

ExecPlan: docs/plans/50-add-a-page-edit-command-for-targeted-markdown-updates.md
Intention: intention_01m2kbk7the8stsjc8d8b7j1fk
```


## Validation and Acceptance

Unit level (Milestone 2), run by `nix flake check -L`: the `Page edit` test group passes and
includes the cases listed in Milestone 2. The tests must fail if, for example, pair order is
reversed or `allow_deleting_content` is emitted without the flag.

CLI level (Milestone 3):

```bash
ntn page edit --help               # lists --replace, --with, --replace-file, --replace-all,
                                   # --replace-range, --insert-after, --insert-start,
                                   # --insert-end, --content, --content-file,
                                   # --allow-deleting-content, --json
ntn page edit "$PAGE_ID" --replace a; echo "exit=$?"
# Error: --replace and --with must be given the same number of times
# exit=2   (no request is sent)
ntn page edit "$PAGE_ID" --insert-end --insert-start --content x; echo "exit=$?"
# Error: choose exactly one of --replace, --replace-file, --replace-range, --insert-after, --insert-start, --insert-end
# exit=2
```

Live acceptance (Milestone 4), one scenario per IR-1 criterion, on a fresh scratch page built as
in Milestone 1:

- AC-1. `ntn page edit "$PAGE_ID" --replace "Status: draft" --with "Status: ready" --replace
  "Untouched" --with "Still untouched"` prints the new page markdown and exits 0;
  `diff` of `ntn page get --markdown` before and after shows exactly those two lines changed.
  The request encoding (one `update_content`, pairs in order) is proven by the unit test.
- AC-2. In the Notion UI change "Status: ready" to "Status: shipped", then run
  `ntn page edit "$PAGE_ID" --replace "Status: ready" --with "Status: done"; echo "exit=$?"`.
  Expect stderr containing `validation_error` and `not found: "Status: ready"`, `exit=3`, and
  `ntn page get --markdown` byte-identical to its output just before the run. Repeat with
  `--replace "- [ ] todo" --with "- [x] todo"` (two matches) and expect
  `matches 2 times (use --replace-all)` and exit 3.
- AC-3. Capture markdown, run each of `--insert-after "Status: shipped" --content "Inserted
  after"`, `--insert-start --content "Top line"`, `--insert-end --content "Bottom line"`, and
  confirm `diff` shows only added lines.
- AC-4. Proven by unit tests with and without `--allow-deleting-content`.
- AC-5. Write `Owner: <mention-user url="user://USER_UUID"/>` to `$TMPDIR/new.txt` (UUID from
  `ntn user list`) and run
  `printf '[{"old_str":"Owner: @name","new_str":%s}]' "$(jq -Rs . < "$TMPDIR/new.txt")" | ntn page edit "$PAGE_ID" --replace-file -`.
  Then `ntn block get OWNER_BLOCK_ID --json` shows a `rich_text` item with `"type": "mention"`.
- AC-6. Before the AC-1 edit, add a comment on the "Untouched paragraph" block and save
  `ntn block children "$PAGE_ID" --json | jq '[.blocks[] | .id]'` and
  `ntn comment list "$PAGE_ID" --block UNTOUCHED_BLOCK_ID`. After the edits, both outputs for
  blocks outside the edited passages are identical. Record what happened to the IDs of the
  edited blocks too, as IR-1 asks. Note that AC-1 edits the "Untouched paragraph" itself, so
  also comment on the heading block, which no scenario edits.


## Idempotence and Recovery

Milestones 2 and 3 are additive code changes; rerunning the build and tests is always safe, and
`git restore` or `git checkout -- <file>` reverts a bad edit. The live steps only touch the
scratch page created for this plan; never point them at a real page. Replace edits are not
idempotent by nature: running the same `--replace` a second time exits 3 because the old text
is gone, which is the intended behaviour, not a failure of the step. To reset the scratch page,
archive it in Notion and recreate it from `$TMPDIR/scratch.md` with the Milestone 1 command. If
a probe unexpectedly changes the page, recreate it rather than trying to undo the edit.


## Interfaces and Dependencies

No new dependencies. The library `notion-cli-exe` already depends on `aeson`, `bytestring`,
`text`, `vector`, `notion-client >=0.8 && <0.9` and `optparse-applicative`; the test suite
already depends on `aeson`, `bytestring`, `text`, `vector`, `tasty` and `tasty-hunit`.

At the end of Milestone 2, `notion-cli-exe/src/NotionCli/Commands/Page/Edit.hs` exports:

```haskell
module NotionCli.Commands.Page.Edit
  ( EditInputs (..),
    EditUsageError (..),
    MatchProblem (..),
    buildEditRequest,
    decodeReplaceFile,
    diagnoseMismatches,
    renderMismatch,
    requestUpdates,
    summarizeNotionMessage,
  )
where

import Data.ByteString.Lazy qualified as LBS
import Data.Text (Text)
import Notion.V1.Pages (ContentUpdate, UpdatePageMarkdown)

-- | Flags with file contents already read. 'replaceFileUpdates' is the
-- decoded --replace-file (Nothing when the flag is absent); 'content' is
-- --content or the contents of --content-file.
data EditInputs = EditInputs
  { replaceOlds :: [Text],
    replaceNews :: [Text],
    replaceFileUpdates :: Maybe [ContentUpdate],
    replaceAll :: Bool,
    replaceRange :: Maybe Text,
    insertAfter :: Maybe Text,
    insertStart :: Bool,
    insertEnd :: Bool,
    content :: Maybe Text,
    contentSourceCount :: Int, -- how many of --content / --content-file were given
    allowDeletingContent :: Bool
  }

newtype EditUsageError = EditUsageError Text
  deriving stock (Eq, Show)

data MatchProblem
  = NotFound Text
  | MultipleMatches Text Int
  deriving stock (Eq, Show)

buildEditRequest :: EditInputs -> Either EditUsageError UpdatePageMarkdown
decodeReplaceFile :: LBS.ByteString -> Either Text [ContentUpdate]
diagnoseMismatches :: Text -> [ContentUpdate] -> [MatchProblem]
renderMismatch :: MatchProblem -> Text
-- | The content updates of an update_content request; Nothing for the
-- insert and range operations.
requestUpdates :: UpdatePageMarkdown -> Maybe [ContentUpdate]
-- | Cut Notion's message before " in current version of the page <target>".
summarizeNotionMessage :: Text -> Text
```

(Revised in Milestone 1: `isReplaceRequest :: UpdatePageMarkdown -> Bool` became
`requestUpdates`, because the handler needs the updates themselves for the pre-flight, and
`summarizeNotionMessage` was added after Q7.)

At the end of Milestone 3, `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` additionally
exports:

```haskell
data PageEditOpts = PageEditOpts
  { pageId :: !Text,
    replaceOlds :: ![Text],
    replaceNews :: ![Text],
    replaceFile :: !(Maybe FilePath),
    replaceAll :: !Bool,
    replaceRange :: !(Maybe Text),
    insertAfter :: !(Maybe Text),
    insertStart :: !Bool,
    insertEnd :: !Bool,
    contentText :: !(Maybe Text),
    contentFile :: !(Maybe FilePath),
    allowDeletingContent :: !Bool,
    jsonOutput :: !Bool
  }
  deriving stock (Show, Generic)
```

and `PageCommand` gains `| PageEdit !PageEditOpts`. The handler uses `Methods` fields
`updatePageMarkdown` and `retrievePageMarkdown` from `Notion.V1`, `NotionError (..)` and
`APIErrorCode (ValidationError)` from `Notion.V1.Error`, and `formatNotionError` from
`NotionCli.Error`. Because the modules enable `DuplicateRecordFields`, construct and match the
library records with field puns or qualified imports (`Pages.ContentUpdate {…}`) as the
existing handler does for `Pages.PageMarkdown`.


## Revision Notes

- 2026-09-15 (implementation, claude-opus-5): Milestone 1 findings changed the design. A
  pre-flight match check was added for multi-replacement edits, because Notion silently skips
  unmatched strings in a batch. `isReplaceRequest` became `requestUpdates`, and
  `summarizeNotionMessage` was added for selector errors that embed the page. The
  `--allow-deleting-content` documentation was narrowed to child pages and databases. The AC-6
  scenario now also comments on the heading block, because AC-1 edits the "Untouched" paragraph,
  and the jq path was corrected to `.blocks[]`. Every milestone is complete, with evidence in
  Outcomes & Retrospective.
