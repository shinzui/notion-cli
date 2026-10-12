# 0008. Validate grouped JSON filters before query dispatch

Date: 2026-10-12

Status: Accepted

## Context

The existing data-source filter flags combine every condition under one AND or OR.
They cannot express a condition AND a nested OR group. The released client filter
model supports compound filters, formula conditions, and rollup conditions, but its
permissive decoder preserves unknown shapes and chooses the first recognized field.
Decoding alone can silently discard user-supplied conditions.

Unlimited queries use a client helper that can advance through Notion's result
windows by adding a created-time bound. Notion permits at most two compound levels.
Changing the filter grouping to insert a bound can violate that limit or its meaning.

## Decision

`datasource query --filter-json FILE` accepts the standalone filter object; `-` reads
UTF-8 JSON from stdin. Validate it before source resolution or query dispatch. Reject
unknown filters and conditions, empty groups, more than two compound levels, and any
input that differs structurally from the typed model's re-encoding. This last check
rejects discarded fields and malformed condition payloads without duplicating the
client's complete condition grammar. Reject unknown conditions recursively inside
rollup predicates. Property/schema validity remains the server's responsibility for
this input path.

Raw JSON is mutually exclusive with `--where`, `--filter`, `--filter-status`, and
explicit `--filter-logic`, including `and`. Absence of the latter remains the legacy
AND default. Sort, limit, output format, and source/database resolution remain available.

Keep an outer AND containing an OR eligible for the complete-row helper: the current
helper appends the time bound to that AND's children, preserving two compound levels.
Refuse deeper or unknown nested filters at this boundary. A top-level OR or explicit
sort uses ordinary cursor pagination and fails visibly if the server reports an
incomplete unlimited result. Never simplify mixed groups or drop conditions to make
a query fit.

## Consequences

All modeled leaf types remain available, including formulas and rollups. Future client
releases must preserve the decoder/encoder contract and the helper's flattened outer
AND behavior; regression tests inspect both the initial and subsequent window requests.
New unmodeled server filter types require client support before this CLI accepts them.

## References

- [ExecPlan 55](../plans/55-support-grouped-data-source-filters-through-json-input.md)
- `mori://shinzui/notion-client/packages/notion-client`
- [Notion compound filter reference](https://developers.notion.com/reference/filter-data-source-entries)
