{
  description = "Capillary — modular multi-platform live chat client written in Blood";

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

      mkCapillary =
        system: pkgs:
        let
          bloodLib = blood-nix.lib.${system};
        in
        bloodLib.buildBloodPackage {
          pname = "capillary";
          inherit version;
          src = ./blood;
          entry = "capillary_tui.main";
          release = true;
          doCheck = true;

          # When adding a future `capillary_gui` frontend via `pkg/ui`, add
          # `blood-nix.packages.${system}.blood-ui` to `buildInputs`.
          buildInputs = [ ];

          meta = {
            description = "Modular multi-platform live chat TUI (Twitch, Kick, YouTube, X) with Kitty Graphics Protocol emotes written in Blood";
            license = pkgs.lib.licenses.mit;
            mainProgram = "capillary";
          };
        };

      mkCapillaryHeadless =
        system: pkgs:
        let
          bloodLib = blood-nix.lib.${system};
        in
        bloodLib.buildBloodPackage {
          pname = "capillary-headless";
          inherit version;
          src = ./blood;
          entry = "capillary_headless.main";
          release = true;
          doCheck = false;
          buildInputs = [ ];

          meta = {
            description = "Headless NDJSON AI bridge and OBS Browser Source HTTP/SSE overlay server for Capillary";
            license = pkgs.lib.licenses.mit;
            mainProgram = "capillary-headless";
          };
        };
    in
    {
      packages = forAllSystems (system: pkgs: rec {
        capillary = mkCapillary system pkgs;
        capillary-headless = mkCapillaryHeadless system pkgs;
        default = capillary;
      });

      apps = forAllSystems (system: pkgs: rec {
        capillary = {
          type = "app";
          program = "${mkCapillary system pkgs}/bin/capillary";
        };
        capillary-headless = {
          type = "app";
          program = "${mkCapillaryHeadless system pkgs}/bin/capillary-headless";
        };
        default = capillary;
      });

      overlays.default = final: _prev: {
        capillary = mkCapillary final.stdenv.hostPlatform.system final;
        capillary-headless = mkCapillaryHeadless final.stdenv.hostPlatform.system final;
      };

      devShells = forAllSystems (system: pkgs: {
        default = blood-nix.lib.${system}.mkDevShell {
          src = ./blood;
          # When adding a future `capillary_gui` frontend via `pkg/ui`, pass
          # `buildInputs = [ blood-nix.packages.${system}.blood-ui ];` here.
          packages = [
            pkgs.just
            pkgs.pkg-config
            pkgs.clang
          ];
          shellHook = ''
            echo "Capillary — modular multi-platform live chat client written in Blood"
            echo "just ci            — check, lint (14 pkgs), test, guards"
            echo "just build         — build capillary and capillary-headless"
            echo "just demo          — launch TUI in multi-platform demo mode"
            echo "just overlay-demo  — launch OBS overlay server on 127.0.0.1:8787"
            echo "just headless-demo — launch AI/script NDJSON stdio bridge"
          '';
        };
      });
    };
}
