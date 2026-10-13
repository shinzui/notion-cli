---
okf_version: "0.2"
---

# Improvement Request

- [Add a page edit command for targeted markdown updates](add-a-page-edit-command-for-targeted-markdown-updates.md) - Expose Notion's page markdown update endpoint so an agent can change one exact passage without overwriting edits made in Notion.
- [Report incomplete page markdown from page get](report-incomplete-page-markdown-from-page-get.md) - Say when Notion's markdown is truncated or leaves out blocks.
- [Create two-way relations with datasource add-prop](create-two-way-relations-with-datasource-add-prop.md) - Let `datasource add-prop --type relation` create a two-way relation with a named reverse property.
- [Group filter conditions in datasource query](group-filter-conditions-in-datasource-query.md) - Combine AND and OR in one `datasource query`, which `--filter-logic` can't express.
- [Print the created page as JSON from page create](print-the-created-page-as-json-from-page-create.md) - Completed (unreleased): `page create --json` prints one page object after appends and alias work succeed, with clean stdout and late-failure recovery details.
- [Add a page delete command](add-a-page-delete-command.md) - Move a page to the trash with `ntn page delete`.
- [Support mentions in markdown sent to page create](support-mentions-in-markdown-sent-to-page-create.md) - Turn Notion's mention tags into real mentions in the client-side markdown parser.
- [Accept inline markdown in block and comment text](accept-inline-markdown-in-block-and-comment-text.md) - Let `block add`, `block update` and `comment add` parse inline markdown.
- [Join soft line breaks with a space](join-soft-line-breaks-with-a-space.md) - Treat a plain newline inside a paragraph as a space, as CommonMark does.
