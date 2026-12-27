# Code Quality & Bug-to-Enforcer Registry

This document maps standing `bloodirino` engineering rules to their automated
enforcers in the pure-Blood workspace (`blood/`).

| Rule | Enforcer |
|---|---|
| Type safety, ownership, zero warnings, empty `allow` list | `blood check && blood lint bloodirino_core bloodirino_platform bloodirino_kitty bloodirino_net bloodirino_tui bloodirino_tool` (`just blood-check`) + `blood/blood-lint.json` (`"allow": []`) |
| Dead-code / unused export hygiene | `just blood-dead` (advisory) |
| Pure Blood repository (no `Cargo.toml`, no `crates/`) | `run_all_checks` in `blood/bloodirino_tool/guards.blood` (`just blood-guards`) |
| Strict package boundaries (`bloodirino_core`, `bloodirino_kitty`, `bloodirino_platform`, `bloodirino_net` never depend on `bloodirino_tui`, `tui`, `terminal`, `ui`, or `bloodirino_tool`; `bloodirino_core` has no internal deps) | `check_blood_boundaries` in `blood/bloodirino_tool/guards.blood` |
| Single 40-char `anomalyco/blood.git` revision pin across all manifests and `blood/package.lock` parity | `check_blood_rev_pin` + `check_blood_lock_rev_parity` in `blood/bloodirino_tool/guards.blood` |
| `blood/blood-lint.json` `"allow"` list stays empty (`[]`) | `check_blood_lint_config` in `blood/bloodirino_tool/guards.blood` |
| No blocking I/O, HTTP/net, FFI, or `sleep` in `blood/bloodirino_tui/view*.blood` | `check_view_event_loop_guards` in `blood/bloodirino_tool/guards.blood` |
| CI & `justfile` lint coverage covers all 6 workspace packages | `check_lint_coverage` in `blood/bloodirino_tool/guards.blood` |
| No WebView/Electron/CEF/OpenSSL packages or untrusted git URLs in `blood/package.lock` | `check_blood_lock_text` in `blood/bloodirino_tool/dep_budget.blood` (`bloodirino-tool dep-budget` and `just blood-guards`) |
| File size (`<= 1500` lines on `.blood` & `.c`) and folder shape (`<= 40` `.blood` files/dir) | `check_blood_file_sizes` and `check_blood_folder_shapes` in `blood/bloodirino_tool/guards.blood` |
| No private hostnames, CGNAT IPs, or personal `/home/<user>` paths (`blood/`, `.github/workflows/`, `docs/`) | `check_private_strings` in `blood/bloodirino_tool/guards.blood` |
| Reproducible dependency resolution | Committed `blood/package.lock` + `flake.lock` |

## Honest Error Variants

Error types must preserve the real failure cause instead of collapsing distinct
conditions into generic strings:

- **IRC / Auth / Network (`bloodirino_net`):** distinguish authentication
  failures (missing/expired/invalid OAuth token), rate limiting, TLS/network
  transport errors, protocol parse errors, and remote HTTP status codes
  (checking status before decoding response bodies so non-UTF-8 bodies never
  mask auth or rate-limit errors).
- **Emote & Image loading (`bloodirino_net`):** distinguish network/HTTP
  errors, oversize responses, unsupported formats, and malformed image payloads.
- **Platform storage (`bloodirino_platform`):** distinguish missing files,
  permission/ownership refusals, symlink rejections, and OS I/O errors.
- **Terminal / Kitty (`bloodirino_kitty`):** degrade gracefully when Kitty
  graphics are unavailable rather than emitting raw escape bytes.

## Trust Boundaries

- **IRC input:** strip control/escape bytes before rendering; enforce line and
  tag length limits during parsing.
- **7TV & emote CDNs:** allow only `https` URLs from expected hosts, cap byte
  sizes before reading into memory, and validate decoded image dimensions before
  sending frames to Kitty.
- **Kitty graphics output:** frame payloads strictly with valid APC delimiters,
  deterministic image IDs, and bounded placement counts so runaway channels do
  not exhaust terminal memory.
- **Private `0600` credential store:** `blood/bloodirino_platform/fs_private.c`
  creates parent directories with mode `0700`, writes temp files with `O_CLOEXEC`
  and mode `0600`, retries `EINTR`, refuses symlinks via `lstat`, and `fsync`s
  file and parent directory before atomic `rename`.
- **Pure view rule:** keep all filesystem, network, process, HTTP, FFI, and
  `sleep` operations out of `blood/bloodirino_tui/view*.blood`; run them in
  background workers and deliver immutable updates to the UI loop.
- **Testing:** combine `pkg/verify` invariant/property tests on pure core logic
  with `std.sys.MemFs` guardrail tests in `bloodirino_tool/tool_tests.blood`.
