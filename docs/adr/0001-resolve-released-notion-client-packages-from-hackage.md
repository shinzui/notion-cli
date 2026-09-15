# 0001. Resolve released Notion client packages from Hackage

Date: 2026-09-15

Status: Accepted

## Context

`notion-cli` depends on `mori://shinzui/notion-client/packages/notion-client` and
`mori://shinzui/notion-client/packages/notion-client-effectful`. The repository previously
supplied these packages through a pinned Git flake input and also allowed neighboring local
checkouts through `cabal.project`. Those paths could make Cabal and Nix compile different source
trees and required this repository to manage an upstream source checkout after releases already
existed in the package registry.

## Decision

Released Notion client packages used by `notion-cli` are resolved from Hackage. Cabal files use
compatible major-version bounds, `cabal.project` does not add local Notion client package paths,
and Nix uses `callHackageDirect` with exact versions and unpacked fixed-output hashes when the
selected nixpkgs set does not yet contain those releases.

Upstream tags and Hackage metadata are both verified before changing versions or bounds. Local or
Git source overrides may still be used explicitly for temporary diagnosis, but they are not the
committed dependency source.

## Consequences

- Cabal and Nix builds consume the same published releases.
- Nix remains reproducible even before nixpkgs packages the selected versions.
- A release upgrade requires updating Cabal bounds, the two `callHackageDirect` versions, and
  their unpacked hashes.
- Unreleased Notion client changes cannot enter normal builds through the workspace layout; they
  require an explicit temporary override.

## References

- `mori://shinzui/notion-client/packages/notion-client`
- `mori://shinzui/notion-client/packages/notion-client-effectful`
- `docs/plans/49-upgrade-notion-cli-to-notion-client-0-8-and-adopt-its-new-apis.md`
