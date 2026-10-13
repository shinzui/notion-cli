---
type: Bug Report
title: JSON output drops each property's type and id and the relation has_more flag
description: >-
  `ntn datasource query --json` ("Output raw JSON") and `ntn page props --json` re-encode property
  values with notion-client's request-body encoder, which leaves out each value's `type` and `id`
  and the `has_more` flag Notion sends with relation values.
bugId: BUG-3
status: fixed
fixedVersion: unreleased
resolution: >-
  Fixed by 323c910 through ExecPlan 53. Page/query/property response output uses
  published response encoders from mori://shinzui/notion-client/packages/notion-client
  version 0.9.0.0, preserving property IDs/types and supplied relation has_more.
  Fixtures cover true/false/missing flags, nullable/read-only/unknown values, nested
  rollups, unchanged outer JSON shapes and mutation isolation. Live query/get/props
  matched direct API metadata for five properties, including a 26-page relation
  returned as 25 references with has_more true. Cabal and Nix each pass 394 tests.
  Scratch resources were trashed. No additional relation fetching is implied.
severity: degraded
origin: mori://shinzui/tan-os
affects: mori://shinzui/notion-cli
affectedVersion: 0.1.0.0
workaround: >-
  Read property types from `ntn datasource get <id> --json`, and use the human `ntn page props` output, which resolves related page titles. For relations that may exceed 25 pages, call the API's page property endpoint directly.
observed: >-
  A Work row's relation prints as `"Blocked by": {"relation": [{"id": "…"}]}` and a formula as
  `"Constraint": {"formula": {"string": "…", "type": "string"}}`. No property value carries
  `type` or `id`, and relation values carry no `has_more`.
expected: >-
  `ntn datasource query --help` describes `--json` as "Output raw JSON". Notion's page object
  gives every property value an `id` and a `type`, and relation values a `has_more` flag, so raw
  output contains them.
reproduction:
  - Run `ntn datasource query <data-source-id> --json --limit 1` on a data source with a relation and a select property.
  - Inspect any property value in the output and look for `type`, `id` and, on the relation, `has_more`.
  - Compare with `curl` against `GET /v1/pages/<id>` for the same row.
generated:
  by: anthropic-claude-code/claude-opus-5-5
  at: "2026-10-12T20:35:00Z"
targetPlan: docs/plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md
timestamp: "2026-10-13T00:46:42Z"
---

# JSON output drops each property's type and id and the relation has_more flag

## What happens

Scripts that read `--json` output can't tell a property's type from its value. They have to
fetch the schema separately or guess from the shape. The `tan-work-system` skill in
`mori://shinzui/tan-os` (project-relative path `agents/skills/tan-work-system/scripts/records.py`;
the artifact-level URI is pending) hit this while summarizing rows, and its first summarizer
printed every row as empty because it looked for `type`.

Relation values have a second gap. Notion returns at most 25 related pages inside a page
object's relation value and sets `has_more` when there are more. Without that flag, a script
can't tell a complete relation from a truncated one. This part follows Notion's API reference
and was not reproduced with a relation of more than 25 pages.

## Cause

ntn decodes the response into notion-client's `PropertyValue` and prints it with that type's
`ToJSON` instance. In `mori://shinzui/notion-client` (`src/Notion/V1/PropertyValue.hs`), the
`FromJSON` instance reads `type` and keeps the property ID (`RelationValue pid …`), but the
`ToJSON` instance writes the request-body shape, for example
`RelationValue _ v -> Aeson.object ["relation" .= v]`. The decoder never reads `has_more`.

## Suggested fix

For `--json`, print the response body as Notion returned it rather than re-encoding the decoded
value. If the decoded form must stay, add a response-shape encoder that writes `id`, `type` and
`has_more`, and keep the existing `ToJSON` for request bodies. Either way, `--json` output should
match the help's "raw JSON" claim.

## Severity

`degraded`: the data that is printed is correct, but scripts lose the type information and
can't detect truncated relations.

## Implementation planning

Linked to [Preserve property response metadata and add page-create JSON output](../plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md) on 2026-10-12. Intention: `intention_01m4ryjbj8ezca4p6dr1kp782p`. Acceptance passed on 2026-10-13; this report is fixed in the working tree and unreleased.

## Resolution evidence

The response fixture failed against the pre-change executable because every property ID/type
was missing and relation completeness was lost. It passes after the encoder migration.
`page props --json` remains a property map, `page get --json` retains its page/blocks wrapper,
and query remains an array with full/partial page and data-source support. Mutation requests
still omit response metadata. Help describes JSON response data rather than raw bytes.

Live acceptance used workspace shinzui, data source `a7bc36da-3b14-4e2e-978f-3172486df323`,
and probe `3f899d8a-8dd8-812a-8c54-c5977779fc1c`. Its 26-entry relation returned 25 references
and `has_more: true`, matching the direct API. Controlled fixtures independently preserve
false and missing flags. The scratch database `569901fb-cef0-47a6-939e-802e18d75573` was trashed.
`has_more` exposes truncation; remaining references are not fetched automatically.
