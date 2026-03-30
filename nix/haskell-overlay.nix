{ pkgs
, notion-client-src
}:
let
  inherit (pkgs.haskell.lib.compose) doJailbreak dontCheck;
in
final: prev: {
  notion-client = dontCheck (doJailbreak (final.callCabal2nix "notion-client"
    notion-client-src
    { }));

  notion-cli = dontCheck (doJailbreak (final.callCabal2nix "notion-cli" ../. { }));
}
