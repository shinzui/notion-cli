---
okf_version: "0.2"
---

# Bug Report

- [People property values reject the emails that the pages help shows](1-people-property-values-reject-emails-shown-in-help.md) - `ntn page set` and `ntn page create` send every people `--prop` value as a user UUID, so the email form in `ntn help pages` fails.
- [Notion API errors from page set escape as uncaught exceptions with response headers](2-notion-api-errors-escape-as-uncaught-exceptions.md) - A rejected `ntn page set` dies with an uncaught `NotionError`, a response header dump and a backtrace instead of one `Error:` line.
- [JSON output drops each property's type and id and the relation has_more flag](3-json-output-drops-property-type-id-and-has-more.md) - `--json` re-encodes property values with the request-body encoder, which leaves out `type`, `id` and `has_more`.
