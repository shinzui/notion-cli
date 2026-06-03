{ pkgs
, gitRev
, notion-client-src
}:
let
  inherit (pkgs.haskell.lib.compose) doJailbreak dontCheck overrideCabal disableLibraryProfiling;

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
  notion-client = dontCheck (doJailbreak (final.callCabal2nix "notion-client"
    notion-client-src
    { }));

  notion-client-effectful = dontCheck (doJailbreak (final.callCabal2nix "notion-client-effectful"
    "${notion-client-src}/notion-client-effectful"
    { }));

  notion-cli-core = dontCheck (doJailbreak (final.callCabal2nix "notion-cli-core"
    ../notion-cli-core
    { }));

  notion-cli-exe = overrideCabal
    (drv: {
      configureFlags = (drv.configureFlags or [ ]) ++ [
        "--ghc-option=-DGIT_HASH=\"${builtins.substring 0 7 gitRev}\""
      ];
    })
    (dontCheck (doJailbreak (final.callCabal2nix "notion-cli-exe"
      ../notion-cli-exe
      { })));
}
