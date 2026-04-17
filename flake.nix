{
  description = "OpenPencil desktop app and development shell";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      systems = [
        "x86_64-linux"
      ];
      forAllSystems = lib.genAttrs systems;
      packageFor =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        pkgs.callPackage ./nix/package.nix { };
    in
    {
      packages = forAllSystems (system: {
        openPencil = packageFor system;
        "open-pencil" = packageFor system;
        default = packageFor system;
      });

      apps = forAllSystems (system: {
        openPencil = {
          type = "app";
          program = "${self.packages.${system}.openPencil}/bin/open-pencil";
        };
        "open-pencil" = self.apps.${system}.openPencil;
        default = self.apps.${system}.openPencil;
      });

      overlays.default = final: prev:
        let
          supported = builtins.hasAttr prev.system self.packages;
          pkg =
            if supported then
              self.packages.${prev.system}.openPencil
            else
              throw "open-pencil flake does not support ${prev.system} yet";
        in
        {
          openPencil = pkg;
          "open-pencil" = pkg;
        };

      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              bun
              cargo
              cargo-tauri
              clippy
              nodejs
              pkg-config
              rustc
              rustfmt
            ];

            buildInputs = with pkgs; [
              glib-networking
              libappindicator-gtk3
              librsvg
              openssl
              webkitgtk_4_1
            ];

            shellHook = ''
              export XDG_DATA_DIRS="$GSETTINGS_SCHEMAS_PATH''${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
            '';
          };
        }
      );

      formatter = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        pkgs.nixfmt-rfc-style
      );
    };
}
