# 0011. Comment display preferences and capability-aware name resolution

Date: 2026-10-20

Status: Accepted

## Context

Personal access tokens use the same Bearer authentication as integration tokens,
but may be unable to list users. A successful page or comment read must not fail
because a display-only name lookup needs that directory. Comment responses can
already contain a server-resolved author label, independently of their creator ID.

## Decision

Keep credentials in the existing workspace `token` field. Do not infer credential
kind from prefixes or bot names. Optional workspace `comment-display-as` accepts
`user` or `integration`; `comment add --display-as` overrides it. When both are
unset, omit `display_name` and preserve Notion's default. Apply the preference to
all comment targets, content modes, and discussion replies.

Human comment output uses a nonblank server `display_name.resolved_name` before
consulting the users directory. JSON includes supplied display metadata alongside
the unchanged `created_by` ID. Display labels cannot prove or change page authorship.

Display-only name resolution loads an empty workspace cache lazily. Catch only a
typed `RestrictedResource` from the directory load, remember it for that command,
and fall back to cached names or IDs. Never save an empty directory on denial.
Authentication, transport, and cache failures retain their existing handling.
Mutation inputs follow [ADR 0004](0004-people-property-inputs-resolve-visible-workspace-users.md)
and fail before writes if an email cannot be resolved.

Token identity output preserves the existing bot fields and adds an explicit `owner`
encoder: user owners carry their nested user ID, workspace owners retain their flag,
and unknown owner variants retain the raw modeled value. Human output shows a supplied
owner user ID without querying the directory. No owner is inferred when absent.

## Consequences

PAT page/comment reads remain useful without users-directory access. Existing
workspace names, aliases, cache schema, tokens, and literal comment defaults stay
compatible. Explicit `user list` and cache refresh still report directory errors.
No OAuth flow or arbitrary author assignment is introduced. Returned bot identity
and modeled token-owner identity remain distinct facts.

## References

- [ExecPlan 58](../plans/58-support-pat-workflows-and-comment-author-display.md)
- [ADR 0005](0005-contain-notion-errors-at-the-executable-boundary.md)
- `mori://shinzui/notion-client/packages/notion-client`
