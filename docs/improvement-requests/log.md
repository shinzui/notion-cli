# Bundle Update Log

## 2026-09-15

* **Addition**: IR-1 requests `ntn page edit`, exposing Notion's page markdown update endpoint
for targeted search-and-replace and insert edits that fail instead of overwriting changes made
in Notion.
* **Addition**: IR-2 requests that `ntn page get --markdown` report truncated markdown and
unknown block IDs instead of discarding them.
* **Update**: IR-1 is completed. `ntn page edit` shipped with unit-tested request encoding and
live acceptance evidence for AC-1 through AC-6.
* **Update**: IR-2 is completed. `ntn page get --markdown` warns on stderr about truncated
markdown and unknown blocks, `--strict` exits 3, and `--markdown --json` returns all three fields.
