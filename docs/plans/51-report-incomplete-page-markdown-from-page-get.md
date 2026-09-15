---
id: 51
slug: report-incomplete-page-markdown-from-page-get
title: "Report incomplete page markdown from page get"
kind: exec-plan
created_at: 2026-09-15T20:21:35Z
intention: "intention_01m2kbm911emjvn6e395tfbmnf"
provenance:
  created_by:
    model: "claude-opus-5[1m]"
    harness: "claude-code"
    at: 2026-09-15T20:21:35Z
  revisions:
    - model: "claude-opus-5[1m]"
      harness: "claude-code"
      at: 2026-09-15T20:45:50Z
      mode: "implement"
      note: "Milestones 1-3 implemented"
---

# Report incomplete page markdown from page get

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.
If durable project context changes, update or create ADRs in docs/adr/ in the same change.


## Purpose / Big Picture

`ntn page get PAGE --markdown` prints a Notion page as markdown. Notion's markdown endpoint
sometimes returns less than the whole page. It sets a `truncated` flag when the page is too large
to render in full, and it lists `unknown_block_ids`, the IDs of blocks it could not render. Today
`ntn` drops both fields and prints only the markdown text. Nobody reading the output can tell that
anything is missing.

This matters because agents use this output as their copy of the page. The `weekly-status-update`
skill in `mori://shinzui/tan-os` (project-relative path
`agents/skills/weekly-status-update/SKILL.md`; the artifact-level URI is pending) reads a page this
way before every edit. It then checks that copy to see whether a person changed the page in
Notion. If the copy is partial, the skill can decide that content is gone when it was only left
out, and write an edit that conflicts with it.

After this change:

1. `ntn page get PAGE --markdown` still writes exactly the same markdown to stdout. When the
   response is incomplete, it also writes a warning to stderr. The warning says whether the
   markdown was truncated and lists every unknown block ID.
2. `ntn page get PAGE --markdown --strict` exits with status 3 when the response is incomplete,
   so a script can refuse to use a partial page. A complete page still exits 0.
3. `ntn page get PAGE --markdown --json` prints one JSON object with `id`, `markdown`,
   `truncated` and `unknown_block_ids`, which a tool can check with `jq`.

This plan implements improvement request IR-2, stored in this repository at
`docs/improvement-requests/report-incomplete-page-markdown-from-page-get.md`. Its canonical URI is
`mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-2`. Its three acceptance criteria
(AC-1 stderr warning, AC-2 strict exit status, AC-3 JSON form) map to items 1, 2 and 3 above.


## Progress

- [x] (2026-09-15 20:55Z) Milestone 1: add the pure module `NotionCli.Commands.Page.MarkdownReport` with its unit tests, and register both in `notion-cli-exe/notion-cli-exe.cabal` and `notion-cli-exe/test/Spec.hs`.
- [x] (2026-09-15 20:58Z) Milestone 1: `cabal test notion-cli-exe:test:notion-cli-test` passes, including the new `Page.MarkdownReport` group (8 cases; `All 246 tests passed`).
- [x] (2026-09-15 21:10Z) Milestone 2: add `MarkdownJson` to `OutputFormat` and `strict` to `PageGetOpts` in `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`.
- [x] (2026-09-15 21:10Z) Milestone 2: rewrite `outputFormatParser` and `pageGetParser` in `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs` so `--json` and `--markdown` combine, and add `--strict`.
- [x] (2026-09-15 21:12Z) Milestone 2: wire the `PageGet` branch of `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs` to `MarkdownReport`.
- [x] (2026-09-15 21:15Z) Milestone 2: add `NotionCli.Commands.Page.ParserTest` covering flag combinations; tests pass (`All 253 tests passed`; `page get --help` lists the three flags; `page get anything --strict` prints the usage error with `exit=1`).
- [x] (2026-09-15 21:20Z) Milestone 2: update `notion-cli-exe/help/pages.md`, `README.md` and `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md`.
- [x] (2026-09-15 21:30Z) Milestone 3: live smoke against a real page for complete output, `--json` with `jq`, and `--strict`; transcript in Outcomes & Retrospective.
- [x] (2026-09-15 22:05Z) Milestone 3: live smoke with an incomplete response. A 21,000-paragraph probe page returned `truncated: true` with 1001 unknown blocks; warnings, stdout purity and exit 3 confirmed (transcript in Outcomes & Retrospective).
- [x] (2026-09-15 22:15Z) Run `nix fmt`, commit with `ExecPlan:` and `Intention:` trailers (Milestone 1 `a23e22a`, Milestone 2 `1d2fade`, closing docs commit).
- [x] (2026-09-15 22:15Z) IR-2 marked `completed` with `resolution` and `targetPlan` (same shape as IR-1), bundle log updated, Outcomes filled, ADR distilled into `docs/adr/0003-page-get-reports-incomplete-markdown.md`.


## Surprises & Discoveries

- `OutputFormat` in `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs` is not page-only. The
  data source, database and view commands import it from `Page.Types` too (their own
  `outputFormatParser`s build `Json` or `Human`). Their handlers match `Json -> ...; _ -> ...`, so
  adding `MarkdownJson` compiles without new incomplete-pattern warnings and changes nothing for
  those commands. Evidence: `grep -rn "Page.Types (OutputFormat" notion-cli-exe/src` lists six
  modules outside `Page/`.
- The test suite build already prints `-Wmissing-home-modules` for `NotionCli.Pretty` and
  `NotionCli.RichText` before this change (checked with `git stash`); it is not caused by this plan.
- Notion's truncation threshold is about 20,000 blocks (Notion's "Retrieve a page as markdown"
  reference). A page of 21,000 paragraphs came back with `truncated: true` and exactly 1001
  `unknown_block_ids`. Unrendered blocks show up inside the markdown as
  `<unknown url="https://app.notion.com/p/<page>#<block>"/>` tags, so stdout is still valid markdown
  but visibly holes out content.
- A truncated response is not stable. Two back-to-back `--markdown` reads of the unchanged probe page
  differed (`cmp`: `differ: char 88894, line 6001`), and a `--markdown --json` read differed from a
  `--markdown` read at line 8000. Every read had 1001 unknown blocks, but not the same ones. So the
  plan's `jq -j .markdown | cmp` check only proves byte equality on a complete page; on a truncated
  page it must compare within one response. Unit case 3 covers that.
- `mori improvement-requests validate --path .` reports that origin `mori://shinzui/tan-os` and the
  `targetPlan` plan URIs do not resolve. IR-1 gets the same errors, so this is local registry lag,
  not a bundle defect.


## Decision Log

- Decision: Put all output decisions in a new pure module,
  `notion-cli-exe/src/NotionCli/Commands/Page/MarkdownReport.hs`. It takes a `PageMarkdown` value
  and the flags, and returns the stdout bytes, the stderr lines and the exit code. The handler only
  performs that result.
  Rationale: IR-2 asks for "a unit test of the handler with a stubbed `PageMarkdown` response".
  The test suite (`notion-cli-test` in `notion-cli-exe/notion-cli-exe.cabal`) compiles a chosen
  list of `src` modules. It does not build `Handler.hs`, which pulls in the alias database, fzf
  and file uploads, and building a fake `Notion.V1.Methods` record would mean stubbing dozens of
  Servant client functions. With a pure function, the tests cover every part of the handler's
  output (stdout, stderr and exit status) with no network or stub.
  Date: 2026-09-15

- Decision: The JSON form is `--markdown --json` used together. `--json` alone keeps its current
  meaning, the full page object plus blocks.
  Rationale: The two flags are currently mutually exclusive alternatives (`flag' Json <|> flag'
  Markdown`), so no existing invocation uses both, and nothing breaks. "Markdown, as JSON" is easy
  to guess. The other option, a new `--markdown-json` flag, adds a third output flag that means
  nearly the same thing.
  Date: 2026-09-15

- Decision: `--strict` exits with status 3 on incomplete markdown, and only after all output has
  been written.
  Rationale: Status 1 already covers ordinary failures: `exitFailure` in handlers, uncaught Notion
  API errors and optparse-applicative usage errors. A separate code lets a caller tell "the page
  is partial" apart from "the request failed". Writing the output first lets a strict caller still
  save or inspect what Notion returned.
  Date: 2026-09-15

- Decision: `--strict` without `--markdown` is a usage error. It prints
  `Error: --strict only applies to --markdown output.` to stderr and exits 1 before calling Notion.
  Rationale: The human and `--json` page views use the blocks API, which has no truncation signal.
  If the flag were silently ignored there, it would look like a completeness check that never
  happens.
  Date: 2026-09-15

- Decision: The stderr warning is written for both `--markdown` and `--markdown --json`.
  Rationale: stderr never mixes into stdout, so a JSON consumer is not affected, and a person
  watching the terminal is told in both modes. This keeps one rule: incomplete markdown always
  produces a warning.
  Date: 2026-09-15

- Decision: Do not fetch the subtrees of unknown blocks automatically.
  Rationale: IR-2 puts this out of scope explicitly. It only requires reporting that the blocks
  exist.
  Date: 2026-09-15

- Decision: Add a short `--markdown --strict` and `--markdown --json` example to the "Pages"
  section of `README.md`, even though it only showed a bare `ntn page get` example and did not list
  flags.
  Rationale: The plan made the README edit conditional on a flag list. The README is where most
  people first see the command, and two example lines are the least surprising place to learn that
  markdown can be incomplete.
  Date: 2026-09-15

- Decision: Keep the truncation probe page ("truncation probe (plan 51)",
  `3dc99d8a-8dd8-815c-995c-f6beb887221f`,
  https://app.notion.com/p/truncation-probe-plan-51-3dc99d8a8dd8815c995cf6beb887221f) under the
  `test-page` alias's page instead of archiving it.
  Rationale: Creating it took 12m42s and 211 API calls. It is the only known way to reproduce a
  truncated response, and plan 50 set the precedent of keeping scratch pages under `test-page` as
  fixtures. Archive it in Notion if the fixture is not wanted.
  Date: 2026-09-15


## Outcomes & Retrospective

Live evidence, complete page (scratch page `3dc99d8a-8dd8-815e-b039-f871e7684d24`, "ntn edit
acceptance", dev binary via `cabal run -v0 ntn --`; `$S` is the session scratchpad):

```text
$ ntn page get $P --markdown > $S/md.out 2> $S/md.err; echo "exit=$?"
exit=0
$ wc -c $S/md.out $S/md.err
328 md.out
  0 md.err
$ ntn page get $P --markdown --json | jq '{truncated, unknown: (.unknown_block_ids | length), chars: (.markdown | length)}'
{ "truncated": false, "unknown": 0, "chars": 328 }
$ jq -j .markdown md.json | cmp - md.out && echo "stdout matches markdown field"
stdout matches markdown field
$ ntn page get $P --markdown --json | jq -e 'has("markdown") and has("truncated") and has("unknown_block_ids")'
true      (jq exit=0)
$ ntn page get $P --markdown --strict > /dev/null; echo "strict exit=$?"
strict exit=0
$ ntn page get $P --json | jq keys
["blocks", "page"]
```

`ntn page get $P` (human) still prints the bold title, URL and page body.

Live evidence, incomplete page (probe page `3dc99d8a-8dd8-815c-995c-f6beb887221f`, 21,000
paragraphs created with `ntn page create --page test-page --markdown big.md`, which reported
`Appended 21000 blocks across 210 batches.`):

```text
$ ntn page get $P --markdown > big.out 2> big.err; echo "exit=$?"
exit=0
$ wc -c big.out big.err
416985 big.out
 62309 big.err
$ head -3 big.err
warning: Notion truncated the markdown for page 3dc99d8a-8dd8-815c-995c-f6beb887221f; the output is incomplete.
warning: Notion could not render 1001 block(s) on page 3dc99d8a-8dd8-815c-995c-f6beb887221f; their content is missing from the output:
warning:   unknown block 3dc99d8a-8dd8-81a0-87f4-fc86a5bfaaad
$ grep -c "unknown block" big.err; grep -c "^warning:" big.out
1001
0
$ ntn page get $P --markdown --json | jq '{truncated, unknown: (.unknown_block_ids | length), chars: (.markdown | length)}'
{ "truncated": true, "unknown": 1001, "chars": 416985 }
$ ntn page get $P --markdown --strict > /dev/null 2>&1; echo "strict exit=$?"
strict exit=3
$ ntn page get $P --markdown --json --strict > big.json; echo "json strict exit=$?"; jq -e 'has("markdown")' big.json
json strict exit=3
true
```

Outcome. All three IR-2 acceptance criteria hold. AC-1: incomplete responses produce `warning:`
lines on stderr naming the truncation and every unknown block ID, and stdout holds only markdown
(unit cases 3 to 5, and the probe transcript). AC-2: `--strict` exits 3 for truncated, unknown-block
and combined responses and 0 for complete ones (unit cases 2 to 5 and 8, and live exit 0 or 3).
AC-3: `--markdown --json` gives exactly `id`, `markdown`, `truncated`, `unknown_block_ids` (unit
cases 6 to 8, and live `jq -e` results). The test suite grew from 238 to 253 cases, all passing.
`--json` alone and human output are unchanged (parser tests and live runs).

Lessons. Putting the output rules in a pure module made the handler change about fifteen lines and
let every acceptance rule be tested without a network stub. The most useful live finding was that
truncated reads are unstable. A caller comparing two reads of a large page to detect human edits
would see false changes, which is exactly the failure IR-2 worried about, so `--strict` (or checking
`truncated`) matters more than the request assumed. It is recorded in ADR 0003.

Remaining. `ntn` still does not fetch unknown blocks' subtrees (out of scope for IR-2). The probe page
stays in Notion as a fixture; see the Decision Log.


## Context and Orientation

The repository is a Cabal project with two packages, listed in `cabal.project`:
`notion-cli-core` (shared library code such as aliases and `NotionCli.Prelude`) and
`notion-cli-exe` (the `ntn` executable, its command modules and its test suite). Every command
lives under `notion-cli-exe/src/NotionCli/Commands/<Command>/` and is split into `Types.hs` (the
option records), `Parser.hs` (the optparse-applicative command-line parser), `Handler.hs` (the IO
that calls Notion and prints) and optional pure helpers such as `Print.hs`.

The page commands are in `notion-cli-exe/src/NotionCli/Commands/Page/`:

- `Types.hs` defines `PageGetOpts { pageId :: Maybe Text, outputFormat :: OutputFormat }` and
  `data OutputFormat = Human | Json | Markdown`.
- `Parser.hs` defines `pageGetParser` and `outputFormatParser`. The latter is
  `flag' Json (long "json" ...) <|> flag' Markdown (long "markdown" ...) <|> pure Human`. The `<|>`
  makes the flags alternatives, so passing both is currently a parse error.
- `Handler.hs`, function `handlePageCommand`, branch `PageGet`, case `Markdown` (around line 58),
  does this:

```haskell
      Markdown -> do
        Pages.PageMarkdown {Pages.markdown = md} <- retrievePageMarkdown methods uuid Nothing
        TextIO.putStr md
```

`retrievePageMarkdown` is a field of the `Notion.V1.Methods` record. It calls Notion's
`GET /v1/pages/{page_id}/markdown` endpoint. Its type is
`PageID -> Maybe Bool -> IO PageMarkdown`, and the `Maybe Bool` is `include_transcript`. The
response type comes from the `notion-client` package (`mori://shinzui/notion-client/packages/notion-client`),
module `Notion.V1.Pages`, which this repository resolves from Hackage at version 0.8.0.0. The type
was checked against the local source and the `v0.8.0.0` tag:

```haskell
data PageMarkdown = PageMarkdown
  { object :: ObjectType,          -- always PageMarkdownObjectType
    id :: PageID,                  -- PageID = UUID, a newtype over Text whose ToJSON is a string
    markdown :: Text,
    truncated :: Bool,             -- JSON "truncated"
    unknownBlockIds :: Vector UUID -- JSON "unknown_block_ids"
  }
```

The response is incomplete when `truncated` is true or `unknownBlockIds` is non-empty. Notion's
TypeScript reference types say that IDs from an incomplete response can be sent back to the same
endpoint to fetch those subtrees. This plan does not do that.

`UUID` is defined in `Notion.V1.Common` as `newtype UUID = UUID {text :: Text}`, and
`ObjectType(PageMarkdownObjectType)` is also in `Notion.V1.Common`. Both are needed to build test
fixtures.

Output conventions in this codebase: warnings go to stderr through
`Data.Text.IO.hPutStrLn stderr` and start with a lowercase `warning:` (see the `--markdown-raw`
deprecation warning in `Handler.hs`). Errors start with `Error:` and are followed by
`exitFailure`. JSON is printed with `Data.Aeson.Encode.Pretty.encodePretty` and
`Data.ByteString.Lazy.Char8.putStrLn` (see `printPageJson` in
`notion-cli-exe/src/NotionCli/Commands/Page/Print.hs`).

Tests: `notion-cli-exe/notion-cli-exe.cabal` defines `test-suite notion-cli-test` with
`hs-source-dirs: test src`. Every source module under test and every test module must appear in
its `other-modules` list. `notion-cli-exe/test/Spec.hs` imports each `...Test` module qualified
and lists its `tests :: TestTree` in the `testGroup "ntn"` list. Tests use `tasty` and
`tasty-hunit` (`testCase`, `@?=`, `assertBool`). The suite's `build-depends` already include
`aeson`, `aeson-pretty`, `bytestring`, `notion-client`, `optparse-applicative`, `text` and
`vector`, which is everything this plan needs. Good examples to copy are
`notion-cli-exe/test/NotionCli/Commands/Search/PrintTest.hs` (building `notion-client` values and
checking JSON) and `notion-cli-exe/test/NotionCli/Commands/DataSource/ParserTest.hs`.

User-facing documentation for `page get --markdown` is in `notion-cli-exe/help/pages.md` (shown by
`ntn help pages`, under "GETTING A PAGE"), `README.md`, and the agent prompt
`notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` (line 16 lists
`ntn page get [PAGE_ID]` with its flags).

Architecture Decision Records: `docs/adr/` contains one record,
[docs/adr/0001-resolve-released-notion-client-packages-from-hackage.md](../adr/0001-resolve-released-notion-client-packages-from-hackage.md).
It says that `notion-client` releases come from Hackage with major-version bounds, not from local
checkouts. It applies here only as a constraint: this plan uses fields that are already in the
released `notion-client` 0.8.0.0, so no dependency bump or source override is needed and none may
be added. No ADR covers CLI output or exit-code conventions.

The related request IR-1 (`mori://shinzui/notion-cli/okf/improvement-requests/concepts/IR-1`, a
`page edit` command) is a soft dependent. It does not have to ship first, and this plan does not
touch it.


## Plan of Work

There are three milestones. The first adds a pure, fully tested module that decides what to
print and which exit code to use. The second wires that module into the command line and updates
the docs. The third checks the behavior against the live Notion API.


### Milestone 1: a pure report for page markdown

At the end of this milestone, the new module `NotionCli.Commands.Page.MarkdownReport` exists and
has unit tests for complete, truncated, unknown-block and combined responses in all three modes.
The CLI does not use it yet, so `ntn` behaves as before. To check it, run the test suite and see
the new group pass.

Create `notion-cli-exe/src/NotionCli/Commands/Page/MarkdownReport.hs`. It exports:

```haskell
module NotionCli.Commands.Page.MarkdownReport
  ( MarkdownMode (..),
    MarkdownReport (..),
    isIncomplete,
    incompleteWarnings,
    markdownJson,
    buildMarkdownReport,
    incompleteExitCode,
  )
where

-- | How the markdown response should be written to stdout.
data MarkdownMode = MarkdownText | MarkdownAsJson
  deriving stock (Show, Eq)

-- | Everything the handler must do with a markdown response.
data MarkdownReport = MarkdownReport
  { stdoutBytes :: !LBS.ByteString,
    stderrLines :: ![Text],
    exitCode :: !ExitCode
  }
  deriving stock (Show, Eq)

isIncomplete :: PageMarkdown -> Bool
incompleteWarnings :: PageMarkdown -> [Text]
markdownJson :: PageMarkdown -> Aeson.Value
buildMarkdownReport :: MarkdownMode -> Bool -> PageMarkdown -> MarkdownReport
incompleteExitCode :: ExitCode
```

Behavior:

`isIncomplete pm` is `truncated pm || not (Vector.null (unknownBlockIds pm))`.

`incompleteWarnings pm` returns `[]` for a complete response. Otherwise it returns these lines, in
this order, with the page ID taken from `id` and written as its bare text:

```text
warning: Notion truncated the markdown for page <page-id>; the output is incomplete.
warning: Notion could not render <N> block(s) on page <page-id>; their content is missing from the output:
warning:   unknown block <block-id-1>
warning:   unknown block <block-id-2>
```

The first line appears only when `truncated` is true. The second line and the per-ID lines appear
only when `unknownBlockIds` is non-empty, with one `unknown block` line per ID in response order.
Every line starts with `warning:` so it is still recognizable when mixed with other stderr output
or filtered with `grep`.

`markdownJson pm` builds the object explicitly instead of using `PageMarkdown`'s generic `ToJSON`.
That keeps the key names fixed in this repository even if the library's naming options change:

```haskell
Aeson.object
  [ "id" .= pageIdText,
    "markdown" .= markdown,
    "truncated" .= truncated,
    "unknown_block_ids" .= fmap (\(UUID t) -> t) unknownBlockIds
  ]
```

`incompleteExitCode` is `ExitFailure 3`.

`buildMarkdownReport mode strict pm` returns:

- `stdoutBytes`: for `MarkdownText`, the UTF-8 encoding of `markdown`, unchanged (no added
  newline, which matches today's `TextIO.putStr`). For `MarkdownAsJson`, `encodePretty
  (markdownJson pm) <> "\n"`.
- `stderrLines`: `incompleteWarnings pm` in both modes.
- `exitCode`: `incompleteExitCode` when `strict && isIncomplete pm`, otherwise `ExitSuccess`.

Use `Data.Text.Lazy.Encoding.encodeUtf8 . Data.Text.Lazy.fromStrict` (or
`LBS.fromStrict . Data.Text.Encoding.encodeUtf8`) for the text case. Do not use
`Data.ByteString.Lazy.Char8.pack`, which truncates non-ASCII characters. `notion-client`'s own plan
history records that exact bug with `こんにちは`. Both encoding modules ship with `text`, so
`build-depends` does not change.

Register the module in `notion-cli-exe/notion-cli-exe.cabal`: add
`NotionCli.Commands.Page.MarkdownReport` to the library's `exposed-modules` after
`NotionCli.Commands.Page.Links`, and add both `NotionCli.Commands.Page.MarkdownReport` and
`NotionCli.Commands.Page.MarkdownReportTest` to `test-suite notion-cli-test`'s `other-modules`, in
alphabetical order.

Create `notion-cli-exe/test/NotionCli/Commands/Page/MarkdownReportTest.hs` exporting
`tests :: TestTree` (group name `"Page.MarkdownReport"`). Build fixtures with a helper such as:

```haskell
fixture :: Bool -> [Text] -> PageMarkdown
fixture isTruncated unknown =
  PageMarkdown
    { object = PageMarkdownObjectType,
      id = UUID "page-1",
      markdown = "# Title\n\nこんにちは\n",
      truncated = isTruncated,
      unknownBlockIds = Vector.fromList (map UUID unknown)
    }
```

(`PageMarkdown` has a field named `id`, so the test module either uses record construction with
`DuplicateRecordFields`, which the common stanza enables, or imports `Prelude hiding (id)`. Follow
whatever compiles cleanly under `-Wall`.)

Test cases:

1. Complete response, text mode, not strict: stdout is the exact UTF-8 bytes of the markdown,
   stderr lines are `[]`, exit is `ExitSuccess`.
2. Complete response, text mode, strict: exit is `ExitSuccess` and there are no warnings.
3. Truncated only: warnings are exactly the one truncation line, stdout is still the markdown,
   exit is `ExitSuccess` without strict and `ExitFailure 3` with strict.
4. Unknown blocks only (`["b-1","b-2"]`): warnings are the "could not render 2 block(s)" line
   followed by `unknown block b-1` and `unknown block b-2`, with no truncation line. Strict exits 3.
5. Both truncated and unknown blocks: truncation line first, then the unknown-block lines.
6. JSON mode: decode `stdoutBytes` with `Aeson.decode` and check it equals
   `Aeson.object ["id" .= "page-1", "markdown" .= ..., "truncated" .= True, "unknown_block_ids" .= ["b-1"]]`.
   Also check that `unknown_block_ids` is `[]` (not missing) for a complete response.
7. JSON mode, strict and incomplete: exit is `ExitFailure 3`, and stdout still decodes to the full
   object.

Add `import NotionCli.Commands.Page.MarkdownReportTest qualified` to `notion-cli-exe/test/Spec.hs`
and add `NotionCli.Commands.Page.MarkdownReportTest.tests` to the list.

Acceptance: `cabal test notion-cli-exe:test:notion-cli-test` passes and its output includes the
`Page.MarkdownReport` group with every case marked `OK`.


### Milestone 2: wire the report into `ntn page get`

At the end of this milestone, the three behaviors from Purpose work from the command line, the
parser has tests, and the docs describe the new flags.

In `notion-cli-exe/src/NotionCli/Commands/Page/Types.hs`, change
`data OutputFormat = Human | Json | Markdown` to
`data OutputFormat = Human | Json | Markdown | MarkdownJson` and add `deriving stock (Show, Eq)`
(tests compare values). Add a field to `PageGetOpts`:

```haskell
data PageGetOpts = PageGetOpts
  { pageId :: !(Maybe Text),
    outputFormat :: !OutputFormat,
    strict :: !Bool
  }
```

In `notion-cli-exe/src/NotionCli/Commands/Page/Parser.hs`, replace `outputFormatParser` so the two
switches combine instead of excluding each other:

```haskell
outputFormatParser :: Parser OutputFormat
outputFormatParser =
  select
    <$> switch (long "json" <> help "Output raw JSON; with --markdown, output the markdown response (markdown, truncated, unknown_block_ids) as JSON")
    <*> switch (long "markdown" <> help "Output page content as Notion-flavored markdown; warns on stderr when Notion returns incomplete markdown")
  where
    select True True = MarkdownJson
    select True False = Json
    select False True = Markdown
    select False False = Human
```

and extend `pageGetParser` with
`<*> switch (long "strict" <> help "With --markdown, exit with status 3 if Notion's markdown is truncated or has unrendered blocks")`.
`outputFormatParser` is used only by `pageGetParser`. Confirm this with
`grep -rn outputFormatParser notion-cli-exe/src` before editing. Export `pageCommandParser` as
before. The parser test drives it through `execParserPure`, so no new export is needed.

In `notion-cli-exe/src/NotionCli/Commands/Page/Handler.hs`, in the `PageGet` branch:

1. Bind `strict` from `PageGetOpts`. Before resolving the page ID, reject `--strict` without a
   markdown format:

```haskell
    let wantsMarkdown = case outputFormat of
          Markdown -> True
          MarkdownJson -> True
          _ -> False
    when (strict && not wantsMarkdown) $ do
      TextIO.hPutStrLn stderr "Error: --strict only applies to --markdown output."
      exitFailure
```

2. Replace the `Markdown` case with two cases that share one helper:

```haskell
    let uuid = UUID resolvedId
        emitMarkdown mode = do
          pm <- retrievePageMarkdown methods uuid Nothing
          let MarkdownReport {stdoutBytes, stderrLines, exitCode} = buildMarkdownReport mode strict pm
          LBS.putStr stdoutBytes
          hFlush stdout
          for_ stderrLines (TextIO.hPutStrLn stderr)
          when (exitCode /= ExitSuccess) (exitWith exitCode)
    case outputFormat of
      Markdown -> emitMarkdown MarkdownText
      MarkdownJson -> emitMarkdown MarkdownAsJson
      Json -> ... -- unchanged
      Human -> ... -- unchanged
```

Use `Data.ByteString.Lazy qualified as LBS` (not `Char8`) for `putStr`, and import `hFlush` and
`stdout` from `System.IO`, and `ExitCode (..)` and `exitWith` from `System.Exit`. Flushing stdout
before writing stderr keeps a terminal from showing the warning in the middle of the markdown.
Because `uuid` is bound inside the branch, define `emitMarkdown` with a `let` after `uuid` rather
than a `where`.

Create `notion-cli-exe/test/NotionCli/Commands/Page/ParserTest.hs` exporting `tests`. Run the
parser with
`execParserPure defaultPrefs (info pageCommandParser mempty) ["get", "p", ...]` and
`getParseResult`, and pattern-match on `Just (PageGet PageGetOpts {outputFormat, strict})`. Cases:
no flags gives `Human`/`False`, `--json` gives `Json`, `--markdown` gives `Markdown`,
`--markdown --json` and `--json --markdown` both give `MarkdownJson`, and `--markdown --strict`
gives `Markdown`/`True`. Add `NotionCli.Commands.Page.Parser` and
`NotionCli.Commands.Page.ParserTest` to the test suite's `other-modules` (`Page.Types` is already
there), and register the test in `notion-cli-exe/test/Spec.hs`. If `Parser.hs` imports anything
not already available to the test suite, add that module to `other-modules` too. It currently
imports only `Data.Text`, `Page.Types` and `Options.Applicative`.

Documentation:

- `notion-cli-exe/help/pages.md`, section "GETTING A PAGE", after the `--markdown` paragraph: say
  that Notion may return truncated markdown or skip blocks it cannot render, that `ntn` then writes
  `warning:` lines to stderr and leaves stdout unchanged, that `--strict` exits with status 3 in
  that case, and that `--markdown --json` prints `{id, markdown, truncated, unknown_block_ids}`.
  Give the example `ntn page get weekly --markdown --json | jq '.truncated'`.
- `README.md`: if it lists `page get` flags, add `--strict` and `--markdown --json` next to them.
- `notion-cli-exe/src/NotionCli/Commands/Agent/prompts/assist.md` line 16: mention
  `--markdown --strict` for agents that must not act on a partial page, and `--markdown --json`.

Acceptance: `cabal build notion-cli-exe` succeeds with no new warnings,
`cabal test notion-cli-exe:test:notion-cli-test` passes with both new groups, and
`cabal run ntn -- page get --help` lists `--json`, `--markdown` and `--strict` with the help text
above. `cabal run ntn -- page get some-page --strict` prints the `--strict` usage error and exits 1
without a network call. Any page ID works here because the check runs before resolution.


### Milestone 3: live verification against Notion

At the end of this milestone, the plan records real transcripts that show the behavior against
the live API. This needs a configured workspace token (the same setup any `ntn page get` already
uses) and a scratch page you are allowed to read.

First, check a complete page and confirm that stdout is unchanged, stderr is empty, `--json`
parses and `--strict` exits 0. Then try to get an incomplete response. Notion does not document a
fixed truncation threshold, so try both routes: (a) a page with many blocks, for example one
generated with `ntn page create --page <scratch> --title "truncation probe" --markdown <large file>`
from a file with several thousand paragraphs (the command splits the upload into 100-block
batches), and (b) a page that contains block types the markdown renderer may not support, such as
a linked database view, a synced block, or an embed. If neither route produces `truncated: true`
or a non-empty `unknown_block_ids`, write that down in Surprises & Discoveries along with what you
tried. The unit tests in Milestone 1 still cover AC-1 and AC-2 behavior, and IR-2's live
verification step stays open in Outcomes.

Acceptance is described in Validation and Acceptance below.


## Concrete Steps

All commands run from the repository root, `/Users/shinzui/Keikaku/bokuno/notion-cli`.

After Milestone 1 edits:

```bash
cabal build notion-cli-exe
cabal test notion-cli-exe:test:notion-cli-test
```

Expected tail of the test output (counts will differ):

```text
    Page.MarkdownReport
      complete response, text mode:                OK
      truncated response warns and strict exits 3: OK
      ...
All 312 tests passed (0.05s)
```

After Milestone 2 edits:

```bash
cabal test notion-cli-exe:test:notion-cli-test
cabal run ntn -- page get --help
cabal run ntn -- page get anything --strict; echo "exit=$?"
```

Expected from the last command:

```text
Error: --strict only applies to --markdown output.
exit=1
```

Milestone 3, with a real page alias or ID in place of `PAGE`:

```bash
cabal run -v0 ntn -- page get PAGE --markdown > /tmp/ntn-md.out 2> /tmp/ntn-md.err; echo "exit=$?"
wc -c /tmp/ntn-md.out /tmp/ntn-md.err
cabal run -v0 ntn -- page get PAGE --markdown --json | jq '{truncated, unknown: (.unknown_block_ids | length), chars: (.markdown | length)}'
cabal run -v0 ntn -- page get PAGE --markdown --strict > /dev/null; echo "exit=$?"
```

(Use the scratchpad or any temporary directory instead of `/tmp` if preferred.) For a complete
page, expect `exit=0`, an empty `.err` file, JSON like
`{"truncated": false, "unknown": 0, "chars": 1234}`, and `exit=0` for strict. For an incomplete
page, expect `warning:` lines in `.err`, `exit=0` without strict, and `exit=3` with strict.

Before committing:

```bash
nix fmt
git add -A
git commit
```

Commit message shape (one commit per milestone is appropriate):

```text
feat(page): report incomplete markdown from page get

Warn on stderr when Notion's page markdown is truncated or has unknown
blocks, add --strict (exit 3) and --markdown --json.

ExecPlan: docs/plans/51-report-incomplete-page-markdown-from-page-get.md
Intention: intention_01m2kbm911emjvn6e395tfbmnf
```


## Validation and Acceptance

Mapped to IR-2's acceptance criteria:

AC-1 (stderr warning, stdout unchanged). Unit: the `Page.MarkdownReport` cases for truncated,
unknown-block and combined responses check the exact `warning:` lines, and check that
`stdoutBytes` equals the UTF-8 markdown, byte for byte. Live: for a complete page, running with
stdout and stderr redirected to separate files gives an empty stderr file. The stdout file matches
what the code before this change printed. To compare, run `git stash` and the old binary on the same
page, or compare against the `markdown` field from `--markdown --json` with
`jq -j .markdown | cmp - /tmp/ntn-md.out`. For an incomplete page, stderr holds the warning lines
and stdout holds only markdown.

AC-2 (opt-in strict exit). Unit: strict exits `ExitFailure 3` for truncated, unknown-block and
combined responses, and `ExitSuccess` for complete ones. Without strict, every response exits
`ExitSuccess`. Live: `--markdown --strict` on a complete page exits 0.

AC-3 (JSON form). Unit: JSON-mode output decodes to an object with exactly `id`, `markdown`,
`truncated` and `unknown_block_ids`. Live: `ntn page get PAGE --markdown --json | jq -e
'has("markdown") and has("truncated") and has("unknown_block_ids")'` prints `true` and exits 0.

No regressions: `ntn page get PAGE` (human) and `ntn page get PAGE --json` produce the same output
as before. The parser test's `--json`-only and no-flag cases check this at parse level, and a live
run of each confirms it.


## Idempotence and Recovery

Every step is an additive source edit plus builds and tests, and can be repeated safely. The live
smoke only reads pages, except for the optional truncation probe page from Milestone 3, which
creates one scratch page. Archive or delete it in Notion afterwards, and note its URL in the plan
while it exists so it is not forgotten. If a Milestone 2 edit breaks the build partway through,
`git diff` shows the partial change, and `git checkout -- <file>` restores a file to the
Milestone 1 commit. Do not add a local `notion-client` source override to `cabal.project` while
debugging (see ADR 0001). The fields used here are already in the released 0.8.0.0.


## Interfaces and Dependencies

No new package dependencies. Libraries used: `notion-client` 0.8 (`Notion.V1.Pages.PageMarkdown`,
`Notion.V1.Common.UUID`, `Notion.V1.Common.ObjectType`), `aeson` and `aeson-pretty` for the JSON
form, `bytestring` and `text` for byte-exact stdout, `vector` for `unknownBlockIds`,
`optparse-applicative` for the flags, and `tasty`/`tasty-hunit` for tests. All of them are already
in the `build-depends` of both the library and the test suite.

At the end of Milestone 1, `notion-cli-exe/src/NotionCli/Commands/Page/MarkdownReport.hs` exports
`MarkdownMode (MarkdownText, MarkdownAsJson)`, `MarkdownReport (MarkdownReport, stdoutBytes,
stderrLines, exitCode)`, `isIncomplete :: PageMarkdown -> Bool`,
`incompleteWarnings :: PageMarkdown -> [Text]`, `markdownJson :: PageMarkdown -> Aeson.Value`,
`buildMarkdownReport :: MarkdownMode -> Bool -> PageMarkdown -> MarkdownReport` and
`incompleteExitCode :: ExitCode`.

At the end of Milestone 2, `NotionCli.Commands.Page.Types` has
`data OutputFormat = Human | Json | Markdown | MarkdownJson` deriving `Show, Eq`, and
`PageGetOpts` has the field `strict :: !Bool`. `NotionCli.Commands.Page.Parser.pageCommandParser`
accepts `--json`, `--markdown` and `--strict` on `page get` in any order, and
`NotionCli.Commands.Page.Handler.handlePageCommand` performs `buildMarkdownReport` for both
markdown formats.


## Revision Notes

- 2026-09-15 (implementation): Milestones 1 to 3 implemented. Added findings about Notion's shared
  `OutputFormat` type, the ~20,000-block truncation limit and unstable truncated reads, plus the
  decisions to add README examples and keep the probe page. Filled Outcomes, closed IR-2 and added
  ADR 0003.
