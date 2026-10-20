---
okf_version: "0.2"
---

# Improvement Request

- [Accept inline markdown in block and comment text](accept-inline-markdown-in-block-and-comment-text.md) - Let `ntn block add`, `ntn block update` and `ntn comment add` parse inline markdown (links, inline code, bold, italic and mention tags) instead of writing the text as one plain run.
- [Add a page delete command](add-a-page-delete-command.md) - Add `ntn page delete` to move a page to the trash, so removing a mistaken database row doesn't require knowing that a page is also a block.
- [Add a page edit command for targeted markdown updates](add-a-page-edit-command-for-targeted-markdown-updates.md) - Expose Notion's page markdown update endpoint through ntn so an agent can change one exact passage of an existing page, or insert after one, without rewriting blocks and without overwriting edits a person made in Notion.
- [Combine repeated relation operators in page set](combine-repeated-relation-operators-in-page-set.md) - Make `ntn page set` apply every `+=` and `-=` assignment given for one relation property, in order, instead of keeping only the last one and dropping the rest without an error.
- [Create two-way relations with datasource add-prop](create-two-way-relations-with-datasource-add-prop.md) - Let `ntn datasource add-prop --type relation` create a two-way (dual) relation with a named reverse property, so a synced relation no longer needs a hand-written API PATCH.
- [Group filter conditions in datasource query](group-filter-conditions-in-datasource-query.md) - Let `ntn datasource query` combine AND and OR in one query, such as "Status is Proposed and (Stakeholders contains me or Proposed by contains me)", which `--filter-logic` can't express because it applies to every condition.
- [Join soft line breaks with a space](join-soft-line-breaks-with-a-space.md) - Make the client-side markdown parser treat a soft line break (a plain newline inside a paragraph) as a space, as CommonMark does, so wrapped source files don't publish with line breaks in the middle of paragraphs.
- [Print the created page as JSON from page create](print-the-created-page-as-json-from-page-create.md) - Add `--json` to `ntn page create` so scripts get the new page's ID and URL without parsing the human-readable output.
- [Report incomplete page markdown from page get](report-incomplete-page-markdown-from-page-get.md) - Make `ntn page get --markdown` say when Notion's markdown is truncated or leaves out blocks, so an agent never treats a partial page as the complete version it compares against.
- [Return comment rich text in JSON output](return-comment-rich-text-in-json-output.md) - Add the comment's rich text runs to the JSON that `ntn comment list --json` and `ntn comment add --json` print, so a caller can check that a mention tag became a real mention without calling the Notion API directly.
- [Support mentions in markdown sent to page create](support-mentions-in-markdown-sent-to-page-create.md) - Turn Notion's `<mention-user url="user://…"/>` and `<mention-page url="…"/>` tags into real mention rich text in the client-side markdown parser, as `ntn page edit` already does through Notion's server.

