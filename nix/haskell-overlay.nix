{ pkgs
, gitRev
}:
let
  inherit (pkgs.haskell.lib.compose) doJailbreak dontCheck dontHaddock overrideCabal disableLibraryProfiling;

  # Building the profiling variant of ghcide's Development.IDE.Core.Shake
  # triggers a GHC 9.12.4 simplifier panic (lookupIdSubst, GHC.Core.Subst).
  # HLS is a dev-shell tool that is never run under profiling, so disable
  # library profiling across the whole HLS subtree (ghcide + every hls-*
  # package + haskell-language-server). Disabling it on ghcide alone is not
  # enough: downstream packages are still built with profiling and then fail
  # to find ghcide's missing profiling libraries.
  hlsNoProfiling = prev: builtins.listToAttrs (map
    (name: { inherit name; value = disableLibraryProfiling prev.${name}; })
    (builtins.filter
      (name: builtins.match "(ghcide|haskell-language-server|hls-.*)" name != null)
      (builtins.attrNames prev)));
in
final: prev: hlsNoProfiling prev // {
  # The sibling first-party libraries below get `dontHaddock` for the same
  # reason as the local packages: they are shinzui-owned sources built here
  # from a pinned revision, so every pin bump pays a Haddock pass nobody
  # reads.

  notion-client = dontHaddock (dontCheck (doJailbreak (final.callHackageDirect
    {
      pkg = "notion-client";
      ver = "0.8.0.0";
      sha256 = "09nn353ribgcgvxw8r5h9hwb26va8hgcj0zf0djj4jvywdw2bb9n";
    }
    { })));

  notion-client-effectful = dontHaddock (dontCheck (doJailbreak (final.callHackageDirect
    {
      pkg = "notion-client-effectful";
      ver = "0.2.0.0";
      sha256 = "0cv9irx8v1lzpn2ssmnnmkzvlbq49ihswm08fqkns7jb5nw8as43";
    }
    { })));

  # `dontHaddock` below: notion-cli ships a CLI, not a library anyone reads Haddock
  # for, and these are exactly the derivations that rebuild on every `nix build`
  # here and on every `darwin-rebuild` in mori://shinzui/dotfiles.nix. nixpkgs'
  # builder defaults `doHaddock` to true, which adds a `doc` output plus a
  # Haddock pass over the package and its dependencies' interfaces — pure
  # repeated cost. Scoped to these packages rather than the whole scope (which
  # is what `disableHaddock = true` on mori://shinzui/haskell-nix's
  # `mkChannelExtension` would do) so the dependency closure keeps its hashes
  # instead of needing a one-time full rebuild.

  notion-cli-core = dontHaddock (dontCheck (doJailbreak (final.callCabal2nix "notion-cli-core"
    ../notion-cli-core
    { })));

  notion-cli-exe = overrideCabal
    (drv: {
      configureFlags = (drv.configureFlags or [ ]) ++ [
        "--ghc-option=-DGIT_HASH=\"${builtins.substring 0 7 gitRev}\""
      ];
    })
    (dontHaddock (dontCheck (doJailbreak (final.callCabal2nix "notion-cli-exe"
      ../notion-cli-exe
      { }))));
}
