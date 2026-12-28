# Code Quality & Bug-to-Enforcer Registry

This document maps standing `capillary` engineering rules to their automated
enforcers in the pure-Blood 14-package workspace (`blood/`).

| Rule | Enforcer |
|---|---|
| Type safety, ownership, zero warnings, empty `allow` list | `blood check && blood lint <all 14 packages>` (`just blood-check`) + `blood/blood-lint.json` (`"allow": []`) |
| Dead-code / unused export hygiene | `just blood-dead` (advisory) |
| Pure Blood repository (no `Cargo.toml`, no `crates/`) | `run_all_checks` in `blood/capillary_tool/guards.blood` (`just blood-guards`) |
| Strict 14-package DAG (`capillary_caps` zero internal deps; `capillary_core` -> `capillary_caps` only; `capillary_wasm` -> `capillary_caps` + `capillary_core` only; `capillary_source_*` forbid other sources & `capillary_hub`; all 11 libs forbid `capillary_tui`, `capillary_headless`, `tui`, `terminal`, `ui`, `capillary_tool`) | `check_blood_boundaries` in `blood/capillary_tool/guards.blood` |
| Single 40-char `anomalyco/blood.git` revision pin across all manifests and `blood/package.lock` parity | `check_blood_rev_pin` + `check_blood_lock_rev_parity` in `blood/capillary_tool/guards.blood` |
| `blood/blood-lint.json` `"allow"` list stays empty (`[]`) | `check_blood_lint_config` in `blood/capillary_tool/guards.blood` |
| Zero semicolon-packed lines across all 14 packages (incl. `${...}` interpolations, ignoring literals, raw strings, comments, `[T; N]`) | `check_packed_semicolons` in `blood/capillary_tool/guards_purity.blood` |
| No blocking I/O, HTTP/net, FFI, or `sleep` in `blood/capillary_tui/view*.blood` (interpolation-aware) | `check_view_event_loop_guards` in `blood/capillary_tool/guards_purity.blood` |
| No retired legacy project name across `blood/capillary_*`, `contrib/`, `docs/`, `.github/workflows/`, and top-level files | `check_no_legacy_name` in `blood/capillary_tool/guards_purity.blood` |
| CI & `justfile` lint coverage covers all 14 workspace packages | `check_lint_coverage` in `blood/capillary_tool/guards.blood` |
| No WebView/Electron/CEF/OpenSSL packages or untrusted git URLs in `blood/package.lock` | `check_blood_lock_text` in `blood/capillary_tool/dep_budget.blood` (`capillary-tool dep-budget` and `just blood-guards`) |
| File size (`<= 800` lines on `.blood` & `.c`) and folder shape (`<= 40` `.blood` files/dir) | `check_blood_file_sizes` and `check_blood_folder_shapes` in `blood/capillary_tool/guards.blood` |
| No private hostnames, CGNAT IPs, or personal `/home/<user>` paths (`blood/`, `.github/workflows/`, `docs/`) | `check_private_strings` in `blood/capillary_tool/guards.blood` |
| Reproducible dependency resolution | Committed `blood/package.lock` + `flake.lock` |

## Honest Error Variants

Error types preserve the real failure cause instead of collapsing distinct
conditions into generic strings:

- **Source adapters (`capillary_source_twitch`, `capillary_source_kick`, `capillary_source_youtube`, `capillary_source_x`):** distinguish missing/expired/invalid auth (`Unauthorized`), rate limiting (`RateLimited`), TLS/network transport failures, protocol parse errors, and remote HTTP status codes (checked before decoding bodies).
- **Emote & Image loading (`capillary_media`):** distinguish network/HTTP errors, oversize responses, disallowed origins, unsupported formats, and malformed image payloads.
- **Platform storage (`capillary_platform`):** distinguish missing files, permission/ownership refusals, symlink rejections, and OS I/O errors.
- **Capability negotiation (`capillary_caps`):** `validate_send` and `EmoteCaps.negotiate` return explicit typed outcomes (e.g., auth required, read-only, message length exceeded) rather than silent drops.
- **Terminal / Kitty (`capillary_kitty`):** degrade gracefully when Kitty graphics are unavailable rather than emitting raw escape bytes.
- **WASM / C11 ABI (`capillary_wasm`):** return explicit status codes (`ERR_HANDLE = -1`, `ERR_BUFFER = -2`, `ERR_INPUT = -3`) using `std.hot` opaque handles with zero `std.Unsafe`.

## Trust Boundaries

- **Chat input:** strip control/escape bytes before TTY rendering; enforce line and tag length limits during parsing.
- **Emote CDNs:** allow only `https://` URLs from `cdn.7tv.app`, `cdn.betterttv.net`, `cdn.frankerfacez.com`, `static-cdn.jtvnw.net`, `files.kick.com`, and `yt3.ggpht.com`; cap byte sizes and decoded pixel dimensions before Kitty transmission.
- **OBS overlay server (`capillary_headless`):** bind strictly to `127.0.0.1` (`Ipv4Addr.LOCALHOST`), set `X-Content-Type-Options: nosniff` and `Cache-Control: no-store`, cap DOM items at 40, and render untrusted text solely via `textContent` (zero `innerHTML`, `outerHTML`, or `document.write`).
- **Private `0600` credential store:** `blood/capillary_platform/fs_private.c` creates parent directories with mode `0700`, writes temp files with `O_CLOEXEC` and mode `0600`, retries `EINTR`, refuses symlinks via `lstat`, and `fsync`s file and parent directory before atomic `rename`.
- **Pure view rule:** keep all filesystem, network, process, HTTP, FFI, and `sleep` operations out of `blood/capillary_tui/view*.blood`; run them inside `capillary_hub` and source workers.
- **Testing:** combine `pkg/verify` invariant/property tests on pure core logic with `std.sys.MemFs` guardrail tests in `capillary_tool/tool_tests.blood`, XSS assertions in `capillary_headless/headless_tests.blood`, and capability matrix tests in `capillary_caps/caps_tests.blood`.
