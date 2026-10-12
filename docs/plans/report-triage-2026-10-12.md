# Bug report and improvement request plans — 2026-10-12

This audit created ten Mina intentions using `mina ci --json TITLE` and grouped three open bug reports and seven unfinished improvement requests into six ExecPlans. The working tree was clean before planning. No application code was changed, and creating a plan does not complete a report.

## Plans and coverage

| Plan | Reports covered | Milestones | Relevant local ADRs |
| --- | --- | --- | --- |
| [52 — People emails and API errors](52-resolve-people-property-emails-and-contain-notion-api-errors.md) | BUG-1, BUG-2 | 3 | 0001, 0002 |
| [53 — Property metadata and create JSON](53-preserve-property-response-metadata-and-add-page-create-json-output.md) | BUG-3, IR-5 | 4 | 0001 |
| [54 — Two-way relation creation](54-create-two-way-relations-with-named-reverse-properties.md) | IR-3 | 3 | 0001 |
| [55 — Grouped filters from JSON](55-support-grouped-data-source-filters-through-json-input.md) | IR-4 | 3 | 0001 |
| [56 — Confirmed page deletion](56-add-page-deletion-with-terminal-confirmation.md) | IR-6 | 3 | 0001 |
| [57 — Remaining Markdown work](57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) | IR-7, IR-8, IR-9 | 4 | 0001, 0002 |

The people-input bug and uncaught error report share a failing property-write path. Property response metadata and page-create JSON share a response serialization contract. Mention tags, inline block formatting, and soft line breaks share the Markdown translator. The other requests have separate commands and acceptance, so their plans remain separate.

## Intention mapping

| Report/request | Intention | Plan |
| --- | --- | --- |
| [BUG-1](../bug-reports/1-people-property-values-reject-emails-shown-in-help.md) | `intention_01m4ryhzs5e87bxfxt1kynj1da` | [52](52-resolve-people-property-emails-and-contain-notion-api-errors.md) |
| [BUG-2](../bug-reports/2-notion-api-errors-escape-as-uncaught-exceptions.md) | `intention_01m4ryj9jxeqd9y8wt8dvt49nw` | [52](52-resolve-people-property-emails-and-contain-notion-api-errors.md) |
| [BUG-3](../bug-reports/3-json-output-drops-property-type-id-and-has-more.md) | `intention_01m4ryjbj8ezca4p6dr1kp782p` | [53](53-preserve-property-response-metadata-and-add-page-create-json-output.md) |
| [IR-3](../improvement-requests/create-two-way-relations-with-datasource-add-prop.md) | `intention_01m4ryjdfkeemtj7jqnacbm5hz` | [54](54-create-two-way-relations-with-named-reverse-properties.md) |
| [IR-4](../improvement-requests/group-filter-conditions-in-datasource-query.md) | `intention_01m4ryjfane3av70gtxv3pzmnq` | [55](55-support-grouped-data-source-filters-through-json-input.md) |
| [IR-5](../improvement-requests/print-the-created-page-as-json-from-page-create.md) | `intention_01m4ryjh71e6avtyq2fdwm524t` | [53](53-preserve-property-response-metadata-and-add-page-create-json-output.md) |
| [IR-6](../improvement-requests/add-a-page-delete-command.md) | `intention_01m4ryjk38e3tbt0hkgcqnrgp0` | [56](56-add-page-deletion-with-terminal-confirmation.md) |
| [IR-7](../improvement-requests/support-mentions-in-markdown-sent-to-page-create.md) | `intention_01m4ryjs06ez9r9rk050edhvh9` | [57](57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) |
| [IR-8](../improvement-requests/accept-inline-markdown-in-block-and-comment-text.md) | `intention_01m4ryjtzre74bgqnf7m98thdj` | [57](57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) |
| [IR-9](../improvement-requests/join-soft-line-breaks-with-a-space.md) | `intention_01m4ryjx55erh9kh9ynhs6p07f` | [57](57-complete-markdown-mentions-inline-block-text-and-soft-break-handling.md) |

Combined plans put the first intention in the supported singular frontmatter field and explicitly retain every other intention in their purpose section. Implementation commits must reference the plan and each intention they advance. Complete and resolve each source report independently after its acceptance passes.

## Already implemented and excluded

[IR-1](../improvement-requests/add-a-page-edit-command-for-targeted-markdown-updates.md) is completed by [plan 50](50-add-a-page-edit-command-for-targeted-markdown-updates.md). The audit confirmed PageEdit, parser options, the handler, and exact-match request/tests.

[IR-2](../improvement-requests/report-incomplete-page-markdown-from-page-get.md) is completed by [plan 51](51-report-incomplete-page-markdown-from-page-get.md). The audit confirmed MarkdownReport, strict handling, warnings, and metadata-preserving Markdown JSON.

IR-8 remains unfinished because block add/update do not expose Markdown input. Its comment portion already exists in Comment/Parser.hs and Comment/Request.hs, with request-shape tests in CommentTest.hs and delivery recorded in plan 49. Plan 57 preserves that implementation and requires live evidence for the requested formatting.

## Implementation order and dependencies

Start with plan 52's process-wide error boundary, which helps every API-facing plan. Plans 54, 55, 56, and 57 can then proceed independently, though they share command catalog/documentation files and must accommodate each other's edits. Plan 56 can format API errors locally if plan 52 has not shipped.

Plan 53 needs a published upstream response-metadata API in `mori://shinzui/notion-client/packages/notion-client`. The Hackage and tag audit found 0.8.0.0 as the current release, and its decoder drops relation has_more. Do not claim BUG-3 is fixed by guessing that flag or changing only the CLI printer. Plan 53 defines the upstream work and release gate; dependency bounds/hashes must be chosen after the required release is published and verified. Its page-create --json milestone can be developed in parallel but must use the final response encoder for combined completion.

## Verification and report maintenance

Planning validation checks the six skeletons/frontmatter, runtime provenance, all ten intention mappings, repository-local references, heading/fence formatting, and milestone acceptance. No live API mutations or application test runs are required for this documentation-only task.

After report updates, run from the repository root:

```bash
okf validate docs/bug-reports --profile mori/bug-reports-profile.dhall --profile-enforce --log-enforce
okf validate docs/improvement-requests --profile mori/improvement-requests-profile.dhall --profile-enforce --log-enforce
git diff --check
```

The plans contain the implementation build/test and disposable live acceptance procedures. Update report resolution/status only when delivered, and append bundle log entries with `okf log add` whenever report timestamps advance.

Validation result (2026-10-12): both profile-enforced, log-enforced bundle checks and `git diff --check` passed. Adding `--strict` fails because all twelve existing reports lack the profile-recommended `reviews` field. The same field is absent in their HEAD versions; this planning change does not invent historical reviews or alter the two completed requests to resolve that unrelated authoring gap.
