# 0006. Create reverse relations through a single schema update

Date: 2026-10-12

Status: Accepted

## Context

A relation links rows in one data source to rows in another. A two-way relation has a
reverse property on the target, and Notion synchronizes the row links. The reverse
property has no known ID until Notion creates it. `datasource add-prop` previously
created only one-way relations; database creation shares its base schema builder.

## Decision

`datasource add-prop --type relation --related-ds ID --dual REVERSE_NAME` creates a
new two-way relation through the existing single source-schema update. The request
uses `dual_property` with `synced_property_name` and omits `synced_property_id`.
Notion owns reverse-property creation and ID allocation; the CLI does not issue a
second schema update to construct the reverse side.

The base schema builder continues to produce one-way relations. A separate pure
modifier validates the optional reverse name and applies the dual configuration.
The command validates before resolving or writing data sources, rejecting a blank
reverse name, missing target, or nonrelation property type locally. Reverse names
are preserved exactly after rejecting whitespace-only input. Omitting `--dual`
retains the existing one-way request.

## Consequences

The integration needs access to both data sources. API rejections use the existing
executable error boundary and do not print success. The option is for new relations;
conversion of existing properties remains outside this command's supported scope.
Database creation continues to use its existing schema-building interface.

Live verification confirmed that Notion creates the named reverse property and
synchronizes additions and removals from either row. A one-way relation creates no
additional reverse property.

## References

- [ExecPlan 54](../plans/54-create-two-way-relations-with-named-reverse-properties.md)
- [IR-3](../improvement-requests/create-two-way-relations-with-datasource-add-prop.md)
- [ADR 0005](0005-contain-notion-errors-at-the-executable-boundary.md)
- `mori://shinzui/notion-client/packages/notion-client` (`Notion.V1.Properties`)
