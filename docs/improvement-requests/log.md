# Bundle Update Log

## 2026-09-15

* **Addition**: IR-1 requests `ntn page edit`, exposing Notion's page markdown update endpoint
for targeted search-and-replace and insert edits that fail instead of overwriting changes made
in Notion.
* **Addition**: IR-2 requests that `ntn page get --markdown` report truncated markdown and
unknown block IDs instead of discarding them.
