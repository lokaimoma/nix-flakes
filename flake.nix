{
  description = "Flake packages, overlays, and NixOS modules for tools not yet in nixpkgs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          # This repository intentionally packages proprietary/unfree software.
          config.allowUnfree = true;
        };
    in
    {
      packages = forAllSystems (system: {
        free-download-manager = (pkgsFor system).callPackage ./free-download-manager/package.nix { };
        default = self.packages.${system}.free-download-manager;
      });

      nixosModules = {
        free-download-manager = import ./free-download-manager/module.nix;
        default = self.nixosModules.free-download-manager;
      };

      homeModules = {
        free-download-manager = import ./free-download-manager/home-module.nix;
        default = self.homeModules.free-download-manager;
      };

      overlays.default = final: _prev: {
        free-download-manager = final.callPackage ./free-download-manager/package.nix { };
      };

      checks = forAllSystems (system: {
        free-download-manager = self.packages.${system}.free-download-manager;
      });
    };
}
