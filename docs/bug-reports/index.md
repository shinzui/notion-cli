---
okf_version: "0.2"
---

# Bug Report

- [People property values reject the emails that the pages help shows](1-people-property-values-reject-emails-shown-in-help.md) - Fixed (unreleased): create and set resolve visible person emails to UUIDs and reject invalid inputs before writes or uploads.
- [Notion API errors from page set escape as uncaught exceptions with response headers](2-notion-api-errors-escape-as-uncaught-exceptions.md) - Fixed (unreleased): uncaught Notion API rejections become one sanitized stderr line and exit 1; page edit retains exits 2 and 3.
- [JSON output drops each property's type and id and the relation has_more flag](3-json-output-drops-property-type-id-and-has-more.md) - Fixed (unreleased): response JSON preserves property IDs/types and supplied relation completeness, verified by fixtures and a live truncated relation.
