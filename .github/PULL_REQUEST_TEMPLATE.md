## Summary

-

## What did you prove?

-

## Verification

Run from the repository root (or inside `nix develop path:.`):

- [ ] `just ci` / `just blood-check` passes (all 6 packages and empty `blood/blood-lint.json` `allow`)
- [ ] `just blood-dead` passes (no newly introduced dead code)
- [ ] `just blood-test` passes (`pkg/verify` and `std.sys.MemFs` guardrail tests)
- [ ] `just blood-guards` passes (boundaries, rev pin parity, empty lint allowlist, pure `view*.blood`, private-string scan, dep budget, lint coverage)
- [ ] `just build` builds `blood/target/bloodirino`
- [ ] `nix build path:.#default` succeeds (when flake or dependencies changed)
- [ ] Live terminal check (Kitty graphics + fallback terminal when `bloodirino_kitty` or `bloodirino_tui` changed)
