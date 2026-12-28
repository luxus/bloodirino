{ pkgs, ... }:
{
  packages = [
    pkgs.git
    pkgs.just
    pkgs.clang
    pkgs.pkg-config
  ];

  enterShell = ''
    echo "Capillary — modular multi-platform live chat client written in Blood"
    echo "just ci            — check, lint (14 pkgs), test, guards"
    echo "just build         — build capillary and capillary-headless"
    echo "just demo          — launch TUI in multi-platform demo mode"
    echo "just overlay-demo  — launch OBS overlay server on 127.0.0.1:8787"
    echo "just headless-demo — launch AI/script NDJSON stdio bridge"
  '';
}
