# 0009. Page deletion trashes pages after explicit confirmation

Date: 2026-10-13

Status: Accepted

## Context

Removing a mistaken database row should use a page command and retain Notion's recovery
mechanism. A destructive operation also needs predictable behavior for both a person
at a terminal and an automated caller with piped input.

## Decision

`page delete` requires an explicit UUID, page alias or share URL. It uses the shared
page-only alias resolver without FZF selection, retrieves the page once for its title,
canonical ID and trash state, then updates only `in_trash` to `true` through the page
update endpoint. It does not change page properties/content, delete child blocks
separately, remove aliases or offer permanent deletion.

Without `--yes`, reject nonterminal stdin with exit 1 before resolution or retrieval.
Terminal confirmation names the retrieved title and canonical ID on stderr and flushes
before reading. Only y/yes, case-insensitively with surrounding whitespace ignored,
approves. Blank input, any other answer and EOF cancel without mutation and exit 0.
Other input failures propagate before mutation. `--yes` never reads stdin.

An already-trashed page is a no-op after the terminal policy check. Print the title and
canonical ID after a successful update, and use the same identity in no-op output.
API errors use the executable boundary in [ADR 0005](0005-contain-notion-errors-at-the-executable-boundary.md).
Keep aliases available so the restored page can be addressed through its original alias.

## Consequences

Scripts explicitly opt in with `--yes`. Notion's normal trash restoration recovers the
same page and its content. Tests inject handles and resolve/retrieve/update callbacks
to verify no writes on refused or cancelled paths and no success output after errors.
Live acceptance verifies query omission and restoration separately from request encoding.

The shared URL recognizer accepts the exact `app.notion.com` host because current
Notion page responses return URLs there; existing `notion.so` and published `notion.site`
URLs keep their behavior.

## References

- [ExecPlan 56](../plans/56-add-page-deletion-with-terminal-confirmation.md)
- [IR-6](../improvement-requests/add-a-page-delete-command.md)
- `mori://shinzui/notion-client/packages/notion-client`
