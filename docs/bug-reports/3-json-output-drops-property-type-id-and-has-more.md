---
type: Bug Report
title: JSON output drops each property's type and id and the relation has_more flag
description: >-
  `ntn datasource query --json` ("Output raw JSON") and `ntn page props --json` re-encode property
  values with notion-client's request-body encoder, which leaves out each value's `type` and `id`
  and the `has_more` flag Notion sends with relation values.
bugId: BUG-3
status: reported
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
timestamp: "2026-10-12T21:05:28Z"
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

Linked to [Preserve property response metadata and add page-create JSON output](../plans/53-preserve-property-response-metadata-and-add-page-create-json-output.md) on 2026-10-12. Intention: `intention_01m4ryjbj8ezca4p6dr1kp782p`. This report remains open until its acceptance is verified.
