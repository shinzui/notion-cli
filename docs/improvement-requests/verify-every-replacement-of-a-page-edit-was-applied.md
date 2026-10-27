---
type: Improvement Request
title: Verify every replacement of a page edit was applied
description: >-
  After a multi-replacement `page edit` succeeds, re-read the page and exit 3 naming any
  replacement Notion skipped, because Notion's matcher can miss a search string that the
  pre-flight found, such as a line holding a user mention.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-27T18:40:00Z"
requestId: IR-16
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      After an `update_content` request with two or more replacements returns success, ntn
      re-reads the page markdown and checks each replacement. A replacement counts as applied
      when its `old_str` occurs fewer times than in the pre-flight read, or its `new_str` occurs
      more times.
    verification: >-
      HTTP fixture test: serve a page whose markdown holds both search strings, answer the PATCH
      with 200, then serve markdown in which only the first replacement happened. Assert that
      ntn makes the second read.
  - id: AC-2
    statement: >-
      When a replacement was not applied, ntn exits 3. stderr names each skipped search string
      with the same `not found:` line format as the pre-flight, and says the other replacements
      were applied.
    verification: >-
      The fixture from AC-1: assert exit 3, one `not found:` line for the second string, and the
      note that the first was applied.
  - id: AC-3
    statement: >-
      When a skipped or refused search string contains a mention tag (`<mention-user`,
      `<mention-page`, `<mention-date` or similar), stderr adds one line saying Notion may not
      match text that spans a mention, and suggests a search string that starts after it.
    verification: >-
      Unit test of the message builder with a search string holding
      `<mention-user url="user://UUID"/>`, and one without, asserting the extra line appears only
      for the first. Also covered for a single replacement that Notion refuses with
      `validation_error`.
  - id: AC-4
    statement: >-
      A single replacement keeps today's behavior, because Notion already refuses it when it
      does not match. ADR 0002 and the `page edit` help text describe the post-write check, and
      replace the "small leftover gap" paragraph.
    verification: >-
      Review of `docs/adr/0002-page-content-edits-use-exact-match-markdown-updates.md` and
      `notion-cli-exe/help/pages.md`; existing single-replacement tests still pass.
timestamp: "2026-10-27T18:40:00Z"
---

# Verify every replacement of a page edit was applied

## Context

ADR 0002 (`docs/adr/0002-page-content-edits-use-exact-match-markdown-updates.md`) records that
Notion silently skips an unmatched `old_str` in a multi-replacement `update_content` request
when another replacement applies. ntn guards this with a pre-flight: `diagnoseMismatches` in
`notion-cli-exe/src/NotionCli/Commands/Page/Edit.hs` counts each search string in the page
markdown with `Text.count`. ExecPlan 50's Decision Log named the leftover risk: Notion's matcher
might normalize differently from `Text.count`. On 2026-10-27 it did.

The weekly-status-update skill in `mori://shinzui/tan-os`
(`agents/skills/weekly-status-update/SKILL.md`, Mode C) appended a note to a line that
mentions a person. The skill copied the whole line from `ntn page get --markdown`:

```text
- I need <mention-user url="user://8a5f1218-c23d-4814-8163-c3ed14a37150"/> to confirm in the admin tool that [several MLSs per region](https://app.notion.com/p/3f701cd01a4981889a96cbf63b7d1581), … and [the duplicate count](https://app.notion.com/p/3fb01cd01a498101beacc9af51479bf9) work as intended.
```

With ntn `v0.1.0.0 (2e5078b)`:

```bash
ntn -w tan page edit 40501cd0-1a49-818b-bb66-f4ece271810b --replace-file edits.json
```

The file held two replacements: that line, and an unrelated line with no mention. The
pre-flight found both strings, ntn sent the request, and the command exited 0. Notion applied the
second replacement and skipped the first. Only a later read of the block's rich text showed the
line unchanged. The same replacement sent alone failed:

```text
ntn: validation_error: No matches found for - I need <mention-user url="user://8a5f1218-…"/> to confirm … work as intended.. (request id: 27c313bc-364d-4cb2-bd8d-20063c545395)
```

A search string that started after the mention matched, and the mention survived:

```json
[{"old_str": "[the duplicate count](https://app.notion.com/p/3fb01cd01a498101beacc9af51479bf9) work as intended.",
  "new_str": "[the duplicate count](https://app.notion.com/p/3fb01cd01a498101beacc9af51479bf9) work as intended. Met October 27."}]
```

Only this one line was observed. Whether every line with a mention fails to match is untested.

## Requested change

After a multi-replacement edit that Notion accepts, read the page markdown again and check
that each replacement took effect. Report each skipped replacement with exit 3, as the pre-flight
does, and say the rest were applied, so the caller can redraft the skipped ones. When a failing
search string contains a mention tag, add a hint to anchor the search after the mention. A
single replacement needs no extra read, because Notion already refuses it.

This makes the exit status true for the case the pre-flight can't see. It costs one more page
read per multi-replacement edit.
