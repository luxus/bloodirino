{
  description = "Bloodirino — Twitch chat TUI with Kitty Graphics Protocol emotes written in Blood";

  nixConfig = {
    extra-substituters = [
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  inputs = {
    blood-nix.url = "github:grisetio/blood-nix";
    nixpkgs.follows = "blood-nix/nixpkgs";
  };

  outputs =
    { self, blood-nix, nixpkgs }:
    let
      version = "0.1.0";
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});

      mkBloodirino =
        system: pkgs:
        let
          bloodLib = blood-nix.lib.${system};
        in
        bloodLib.buildBloodPackage {
          pname = "bloodirino";
          inherit version;
          src = ./blood;
          entry = "bloodirino_tui.main";
          release = true;
          doCheck = true;

          # When adding a future `bloodirino_gui` frontend via `pkg/ui`, add
          # `blood-nix.packages.${system}.blood-ui` to `buildInputs`.
          buildInputs = [ ];

          meta = {
            description = "Twitch chat TUI with Kitty Graphics Protocol emotes written in Blood";
            license = pkgs.lib.licenses.mit;
            mainProgram = "bloodirino";
          };
        };
    in
    {
      packages = forAllSystems (system: pkgs: rec {
        bloodirino = mkBloodirino system pkgs;
        default = bloodirino;
      });

      apps = forAllSystems (system: pkgs: rec {
        bloodirino = {
          type = "app";
          program = "${mkBloodirino system pkgs}/bin/bloodirino";
        };
        default = bloodirino;
      });

      overlays.default = final: _prev: {
        bloodirino = mkBloodirino final.stdenv.hostPlatform.system final;
      };

      devShells = forAllSystems (system: pkgs: {
        default = blood-nix.lib.${system}.mkDevShell {
          src = ./blood;
          # When adding a future `bloodirino_gui` frontend via `pkg/ui`, pass
          # `buildInputs = [ blood-nix.packages.${system}.blood-ui ];` here.
          packages = [
            pkgs.just
            pkgs.pkg-config
            pkgs.clang
          ];
          shellHook = ''
            echo "Bloodirino — Twitch chat client written in Blood"
            echo "just ci    — check, lint, test, guards"
            echo "just build — build blood/target/bloodirino"
            echo "just demo  — launch in demo mode"
          '';
        };
      });
    };
}
