---
id: 10
slug: optional-default-workspace-in-project-config
title: "Make project config's workspace field optional and rename to default-workspace"
kind: exec-plan
created_at: 2026-03-30T19:33:35Z
---


# Make project config's workspace field optional and rename to default-workspace

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

Currently, the project config (`.notion-cli.kdl`) has a **required** `workspace` field.
This means every per-directory config file must specify which workspace to use. The token
for that workspace is already defined in the global user config — there is no need to
redefine it. But the field name `workspace` is misleading: it suggests defining a workspace
rather than selecting one, and its required status means you cannot create a project config
that only overrides `data-dir`.

After this change, the project config will support an **optional** `default-workspace` field
that mirrors the semantics of the user config's `default-workspace`. A user can drop a
`.notion-cli.kdl` in any directory with just:

```kdl
default-workspace "work"
```

And the token, base-url, and other workspace settings are inherited from the global config.
No redefinition needed. The old `workspace` field name is supported for backward
compatibility but `default-workspace` takes precedence.


## Progress

- [x] Update `ProjectConfig` type in `src/NotionCli/Config/Types.hs`: rename field to `defaultWorkspace :: !(Maybe Text)`, update decoder to accept both `default-workspace` (preferred) and `workspace` (legacy), both optional. (2026-03-30)
- [x] Update `src/NotionCli/Config/Resolve.hs`: handle `Maybe Text` from project config's `defaultWorkspace` instead of always-present `Text`. Disambiguated the `defaultWorkspace` selector via record pattern match. (2026-03-30)
- [x] Update `help/config.md`: document the new `default-workspace` field name and its optional nature. (2026-03-30)
- [x] Run `nix fmt` to ensure consistent formatting. (2026-03-30)
- [x] Build and verify the project compiles cleanly. (2026-03-30)
- [ ] Manual validation: verify `config show` works with the new project config format.


## Surprises & Discoveries

- Both `UserConfig` and `ProjectConfig` now share a `defaultWorkspace` field name. With `DuplicateRecordFields` enabled, using the field as a selector function is ambiguous. Resolved by extracting the user config's field via a record pattern match (`let UserConfig{defaultWorkspace = mUserDefault} = userConf`).


## Decision Log

- Decision: Support both `default-workspace` (new) and `workspace` (legacy) in the project
  config decoder, with `default-workspace` taking precedence.
  Rationale: Backward compatibility — existing `.notion-cli.kdl` files using `workspace`
  should continue to work without modification.
  Date: 2026-03-30

- Decision: Make the field `Maybe Text` (optional) rather than keeping it required under a
  new name.
  Rationale: An optional field allows project configs that only set `data-dir` without
  overriding the workspace. This is more composable and avoids forcing users to specify
  something they don't need to change.
  Date: 2026-03-30


## Outcomes & Retrospective

(To be filled during and after implementation.)


## Context and Orientation

The Notion CLI uses a two-layer configuration system in KDL format:

- **User config** (`~/.config/notion-cli/config.kdl`): Defines workspaces (with tokens),
  sets a `default-workspace`, and configures command aliases. This is the authoritative
  source for workspace definitions.

- **Project config** (`.notion-cli.kdl`, searched up the directory tree): Currently
  requires a `workspace` field (workspace name to use) and an optional `data-dir` field.

Workspace resolution order: `--workspace` CLI flag > project config > user config
`default-workspace` > hardcoded fallback `"default"`.

### Key files

| File | Role |
|------|------|
| `src/NotionCli/Config/Types.hs` | Defines `ProjectConfig`, `UserConfig`, `ResolvedConfig`, and KDL decoders |
| `src/NotionCli/Config/ProjectConfig.hs` | Finds and loads `.notion-cli.kdl` from the directory tree |
| `src/NotionCli/Config/Resolve.hs` | Layers all config sources into a single `ResolvedConfig` |
| `src/NotionCli/Commands/Config/Handler.hs` | Implements `config show` display logic |
| `help/config.md` | User-facing documentation for the config system |

### Key types

```haskell
-- Current (before this change)
data ProjectConfig = ProjectConfig
    { workspace :: !Text         -- REQUIRED
    , dataDir   :: !(Maybe Text) -- optional
    }
```

The KDL decoder uses `KDL.argAt @Text "workspace"` (non-optional) to parse the field.


## Plan of Work

### Milestone 1: Update types and decoder

In `src/NotionCli/Config/Types.hs`:

1. **Rename the `ProjectConfig` field** from `workspace` to `defaultWorkspace` and change
   its type from `!Text` to `!(Maybe Text)`.

2. **Update `projectConfigDecoder`** to:
   - Parse `default-workspace` as optional via `KDL.optional $ KDL.argAt @Text "default-workspace"`
   - Parse `workspace` as optional via `KDL.optional $ KDL.argAt @Text "workspace"` (legacy)
   - Combine with `<|>`, preferring `default-workspace`

After this milestone, the decoder accepts three project config shapes:
```kdl
// New style
default-workspace "work"

// Legacy style (still works)
workspace "work"

// Data-dir only (new capability)
data-dir ".notion-cli"
```

### Milestone 2: Update resolution logic

In `src/NotionCli/Config/Resolve.hs`:

1. **Update the pattern match** on `loadProjectConfig` result. Currently extracts
   `workspace = ws` and wraps in `Just ws`. Change to extract `defaultWorkspace = mWs` and
   pass through as-is (already `Maybe Text`).

The resolution chain remains: CLI flag > project config > user default > fallback. The only
change is that the project config layer can now yield `Nothing`, which falls through to the
user default.

### Milestone 3: Update documentation

In `help/config.md`:

1. Change the project config example from `workspace "work"` to
   `default-workspace "work"`.
2. Note that the field is optional and that the legacy `workspace` name is also accepted.


## Concrete Steps

All commands run from the repository root: `/Users/shinzui/Keikaku/bokuno/notion-cli`

**Step 1 — Edit `src/NotionCli/Config/Types.hs`:**

Change `ProjectConfig` record field and decoder (see Plan of Work, Milestone 1).

**Step 2 — Edit `src/NotionCli/Config/Resolve.hs`:**

Update the pattern match in `resolveConfig` where `ProjectConfig` is destructured.

**Step 3 — Edit `help/config.md`:**

Update the project config documentation section.

**Step 4 — Format and build:**

```bash
nix fmt
nix build
```

Expected: clean build, no warnings.

**Step 5 — Verify with `config show`:**

```bash
# With a .notion-cli.kdl using the new field name:
echo 'default-workspace "personal"' > /tmp/test-proj/.notion-cli.kdl
cd /tmp/test-proj && notion-cli config show
```

Expected output includes `Active workspace: personal (from project config)`.


## Validation and Acceptance

1. **New field name works**: A `.notion-cli.kdl` containing only
   `default-workspace "work"` resolves to workspace "work" (from project config).

2. **Legacy field name works**: A `.notion-cli.kdl` containing only `workspace "work"`
   still resolves to workspace "work" (from project config).

3. **Optional behavior works**: A `.notion-cli.kdl` containing only
   `data-dir ".notion-cli"` resolves the workspace from the user config's
   `default-workspace` (not from project config).

4. **Precedence works**: A `.notion-cli.kdl` containing both `default-workspace "a"` and
   `workspace "b"` resolves to workspace "a" (default-workspace wins).

5. **`config show`** displays the correct workspace source in all cases.

6. **No existing `.notion-cli.kdl` files break** — the `workspace` field is still accepted.


## Idempotence and Recovery

All steps are edits to source files and are safe to repeat. If the build fails after
editing, fix the compilation error and re-run `nix build`. No destructive operations.


## Interfaces and Dependencies

No new dependencies. The change stays within the existing modules.

**Modified types:**

In `src/NotionCli/Config/Types.hs`:
```haskell
data ProjectConfig = ProjectConfig
    { defaultWorkspace :: !(Maybe Text)
    , dataDir :: !(Maybe Text)
    }
```

**Modified decoder signature** (unchanged, implementation changes):
```haskell
projectConfigDecoder :: KDL.DocumentDecoder ProjectConfig
```

**No changes to public module exports** — `ProjectConfig` is already exported with `(..)`.
