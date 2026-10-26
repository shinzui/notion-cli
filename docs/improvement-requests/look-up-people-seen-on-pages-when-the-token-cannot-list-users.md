---
type: Improvement Request
title: Look up people seen on pages when the token can't list users
description: >-
  Fill the user name cache from the people values and comment authors ntn already reads, and
  let `user list` and `user get` answer from that cache when a personal access token is refused
  the user directory, so a PAT can still turn a name into a user ID.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-26T21:00:00Z"
requestId: IR-15
status: proposed
origin: mori://shinzui/tan-os
acceptanceCriteria:
  - id: AC-1
    statement: >-
      Every people value and comment author that ntn reads with a name is written to the
      workspace's user name cache, with its ID, name and email when the response has them.
    verification: >-
      HTTP fixture test: serve a page whose `Collaborators` holds one person with name and email,
      run `ntn page props <id> --json` against an empty cache, and assert the cache then holds
      that person's ID, name and email.
  - id: AC-2
    statement: >-
      When Notion refuses `user list` with `restricted_resource`, ntn prints the cached people
      instead and says on stderr that the list holds only people seen on pages.
    verification: >-
      HTTP fixture test: answer the users endpoint with `restricted_resource`, seed the cache
      with two people, run `ntn user list`, and assert exit 0, both people on stdout and the
      note on stderr.
  - id: AC-3
    statement: >-
      When Notion refuses `user get <id>` with `restricted_resource`, ntn answers from the cache
      when it holds the ID, and otherwise exits 1 with one line saying the ID hasn't been seen on
      a page yet.
    verification: HTTP fixture test for both cases, with `--json` and without.
  - id: AC-4
    statement: >-
      A cache entry learned from a page never overwrites one fetched from the user directory.
    verification: >-
      Unit test: seed a directory entry, read a page whose people value has a different name for
      the same ID, and assert the directory name is kept.
timestamp: "2026-10-26T21:00:00Z"
---

# Look up people seen on pages when the token can't list users

## Context

The tan workspace runs ntn with a personal access token. Notion refuses both user directory
calls for that token. On 2026-10-26, with ntn `v0.1.0.0 (2e5078b)`:

```bash
ntn -w tan user list
# Error: ntn: restricted_resource: Personal access tokens cannot list users.
ntn -w tan user get 8a5f1218-c23d-4814-8163-c3ed14a37150
# Error: ntn: restricted_resource: Personal access tokens can only retrieve their own authorized user.
```

ExecPlan 58 (`docs/plans/58-support-pat-workflows-and-comment-author-display.md`) recorded the
`user list` refusal, and kept names as IDs when the directory is denied.
`mkUserNameResolver` in `notion-cli-exe/src/NotionCli/Cli.hs` fills the name cache only through
`listUsers`, so under a PAT the cache stays empty.

The weekly-status-update skill in `mori://shinzui/tan-os`
(`agents/skills/weekly-status-update/SKILL.md`) tells the writer to check each mention's user
ID with `ntn user list` before publishing. The work-planner skill
(`agents/skills/work-planner/SKILL.md`) hit the refusal while doing that check. The workaround
was to read a person's ID, name and email from a people property on a page they work on:

```bash
ntn -w tan page props 3f301cd0-1a49-81e0-a891-cf12f1db6fd7 --json   # Collaborators
```

Notion returns the person's ID, name and email in that people value, so ntn already receives
what a PAT is refused through the directory.

## Requested change

Record each person ntn sees in a people value or as a comment author in the workspace's user
name cache. When the directory refuses the token, answer `user list` and `user get` from that
cache, and say on stderr that the answer covers only people seen on pages. Keep directory
entries ahead of page-learned ones. The existing name display in `page props` and
`comment list` then also works under a PAT once a person has been seen.
