{ pkgs, ... }:
{
  packages = [
    pkgs.git
    pkgs.just
    pkgs.clang
    pkgs.pkg-config
  ];

  enterShell = ''
    echo "Bloodirino — Twitch chat client written in Blood"
    echo "just ci    — check, lint, test, guards"
    echo "just build — build blood/target/bloodirino"
    echo "just demo  — launch in demo mode"
  '';
}
