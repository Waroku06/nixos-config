{ lib, ... }:
{
  perSystem =
    { pkgs, system, ... }:
    {
      packages = lib.optionalAttrs (system == "x86_64-linux") {
        win4wine = pkgs.callPackage ./_package.nix { };
      };
    };
}
