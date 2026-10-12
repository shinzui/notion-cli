---
type: Bug Report
title: People property values reject the emails that the pages help shows
description: >-
  `ntn page set` and `ntn page create` send every comma-separated `--prop` value for a people
  property as a user UUID, so the email form documented in `ntn help pages` fails with a Notion
  validation error.
bugId: BUG-1
status: reported
severity: degraded
origin: mori://shinzui/tan-os
affects: mori://shinzui/notion-cli
affectedVersion: 0.1.0.0
workaround: >-
  Pass user UUIDs. `ntn user list` prints each member's UUID next to the email.
observed: >-
  `ntn -w tan page set <page> --prop 'Stakeholders=holly@topagentnetwork.com'` exits non-zero.
  Notion answers 400 with "body.properties.Stakeholders.people[0].id should be a valid uuid,
  instead was `"holly@topagentnetwork.com"`". The same command with the user's UUID succeeds.
expected: >-
  `notion-cli-exe/help/pages.md` (lines 110–112, shown by `ntn help pages`) gives
  `--prop 'Stakeholders=alice@example.com,bob@example.com'` as a working example, so an email
  that belongs to a workspace user resolves to that user's UUID.
reproduction:
  - Pick a database row with a people property and a workspace member's email address.
  - Run `ntn page set <page-id> --prop '<People property>=<member email>'`.
  - Observe the Notion 400 validation error naming `people[0].id`.
  - Run the same command with the member's UUID from `ntn user list` and observe success.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:35:00Z"
targetPlan: docs/plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md
timestamp: "2026-10-12T21:05:28Z"
---

# People property values reject the emails that the pages help shows

## What happens

`ntn help pages` documents people values as emails:

```text
ntn page create --database crm --title "Intro call" \
  --prop 'Stakeholders=alice@example.com,bob@example.com' \
  --prop 'Reminder Date=2026-04-20'
```

Running the same shape against a real people property fails. The value reaches Notion as a user
ID, and Notion rejects it:

```text
body failed validation: body.properties.Stakeholders.people[0].id should be a valid uuid,
instead was `"holly@topagentnetwork.com"`.
```

Found on 2026-10-12 while writing the `tan-work-system` skill in `mori://shinzui/tan-os`
(project-relative path `agents/skills/tan-work-system/SKILL.md`; the artifact-level URI is
pending). The skill now tells agents to pass UUIDs only.

## Cause

`notion-cli-exe/src/NotionCli/Commands/Page/PropertyParse.hs` builds people values the same way
as relation values:

```haskell
PeopleSchema {} ->
  let ids = map (UUID . Text.strip) (Text.splitOn "," rawValue)
   in Right $ peopleValue ids
```

Nothing resolves an email to a user. The help example came from
`docs/plans/33-add-prop-flag-to-page-create.md`, which shows the email form without a matching
implementation.

## Suggested fix

Resolve each people entry before building the value. Keep a UUID as is. Look up an entry
containing `@` with the users list, which `docs/plans/29-user-name-cache.md` already caches,
and fail with a local error naming the entry when no user matches. A display-name lookup could
follow the same path, but the help only promises emails.

If resolution is not wanted, change the help example to UUIDs instead.

## Severity

`degraded`: people properties can still be set with UUIDs, but the documented form fails, and
the failure arrives as an uncaught exception (see BUG-2).

## Implementation planning

Linked to [Resolve people-property emails and contain Notion API errors](../plans/52-resolve-people-property-emails-and-contain-notion-api-errors.md) on 2026-10-12. Intention: `intention_01m4ryhzs5e87bxfxt1kynj1da`. This report remains open until its acceptance is verified.
