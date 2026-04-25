{ pkgs
, gitRev
, notion-client-src
}:
let
  inherit (pkgs.haskell.lib.compose) doJailbreak dontCheck overrideCabal;
in
final: prev: {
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
