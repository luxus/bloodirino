# AGENTS.md — `capillary`

**Capillary — modular multi-platform live chat client written in Blood.**

Fast, keyboard-driven live chat engine and frontends supporting **Twitch**,
**Kick**, **YouTube**, and **X** with merged feeds, capability negotiation,
Kitty Graphics Protocol emotes (7TV/BTTV/FFZ/Twitch/Kick/YouTube), Rex native
blocks, OBS Browser Source HTTP/SSE overlay, headless AI NDJSON stdio bridge,
and a zero-`Unsafe` WASM/C11 ABI — written in pure Blood (`.blood`) with a
minimal hardened C shim for private credential storage.

Profile: **`docs/engineering-core.md` (`Strict`)**.

> [!WARNING]
> **Toolchain trap:** check `blood --version` before building. Capillary
> targets Blood **`v0.0.24`** (`41b020de0f8213cccfbd1d538d937ca0eb4b9c1a`).
> Always prefer `nix develop path:.` so `blood`, `clang`, `just`, and
> `pkg-config` match CI.

## Read First, in Order

1. `docs/engineering-core.md` — rule core (`Strict` profile).
2. `docs/code-quality.md` — bug-to-enforcer registry and trust boundaries.

## Workspace (14 Packages)

| Package | Tier | Responsibility |
|---|---|---|
| `capillary_caps` | First-Party (`strict`) | Pure capability model (`caps: []`, zero internal deps): `CapSet`, `Platform`, `EmoteProvider`, `EmoteCaps`, `OutputCaps`, `SourceCaps`, `FeedCaps`, `ModCaps`, `SendValidation`, negotiation. |
| `capillary_core` | First-Party (`strict`) | Pure domain model (`caps: []`, internal dep: `capillary_caps` only): `ChannelId`, merged `FeedState`, `SendTarget`, `AppState`, slash commands, filters, badges, emotes, overlay frames, JSON wire codec. |
| `capillary_platform` | First-Party (`strict`) | XDG paths, multi-platform v2 `AuthStore` (with legacy single-Twitch fallback), `CAPILLARY_*` env overrides, WAV chimes, private atomic `0600`/`0700` storage (`fs_private.c`). |
| `capillary_kitty` | First-Party (`strict`) | Pure Kitty graphics protocol encoder, animated frames, capability detection, and Rex OSC 7501/7577/8 helpers. |
| `capillary_media` | First-Party (`strict`) | Shared emote/badge catalog, 15-min TTL JSON cache, `BRGBA1`/`BRGBA2` disk cache, WebP/GIF decoders, strict HTTPS CDN allowlist (7TV/BTTV/FFZ/Twitch/Kick/YouTube). |
| `capillary_source_twitch` | First-Party (`strict`) | Twitch IRCv3/TLS 1.2/WS, OAuth Device Code & token validation, Helix moderation & usercards, EventSub, IVR stream status/pins, recent messages. |
| `capillary_source_kick` | First-Party (`strict`) | Kick.com Pusher WebSocket client, `[emote:id:name]` parser, v1/v2 channel info & send/ban REST helpers, `slug@chatroom_id` override. |
| `capillary_source_youtube` | First-Party (`strict`) | YouTube Live Chat API v3 + InnerTube protobuf/JSON fallback, SuperChat monetary pills, custom emotes & channel discovery. |
| `capillary_source_x` | First-Party (`strict`) | X API v2 live reply polling/posting and `wss://` broadcast chat adapter. |
| `capillary_hub` | First-Party (`strict`) | Lazy multi-source orchestrator: spawns source workers only when joined, maintains `SourceRegistry`, gates commands by `SourceCaps`, caches emotes (512-entry LRU), debounces sound chimes. |
| `capillary_tui` | First-Party (`strict`) | Native terminal client (`capillary_tui.main` -> `capillary`): `pkg/tui` + `pkg/terminal`, merged feeds, `Ctrl+G` send routing, pure `view*.blood` modules, Rex integration, multi-platform demo. |
| `capillary_headless` | First-Party (`strict`) | Headless daemon (`capillary_headless.main` -> `capillary-headless`): NDJSON AI/script stdio bridge and loopback-only (`127.0.0.1`) OBS Browser Source HTTP/SSE overlay server. |
| `capillary_wasm` | First-Party (`strict`) | Zero-`std.Unsafe` WASM/C11 ABI (`cdylib_root`, `capillary_*` exports) using `std.hot` opaque handles for web, desktop, and iOS embedding (`caps: []`, internal deps: `capillary_caps`, `capillary_core` only). |
| `capillary_tool` | First-Party (`strict`) | Repository guardrails (`guards`) and dependency budget (`dep-budget`) enforced in CI. |

### Strict Dependency Direction

- `capillary_caps`: zero internal (`capillary_*`) dependencies.
- `capillary_core`: may depend only on `capillary_caps` internally.
- `capillary_wasm`: may depend only on `capillary_caps` and `capillary_core` internally.
- `capillary_source_*`: never depend on another `capillary_source_*` or `capillary_hub`.
- All 11 library packages never depend on `capillary_tui`, `capillary_headless`, `tui`, `terminal`, `ui`, or `capillary_tool`.
- Future GUI frontend (`capillary_gui` via `pkg/ui`) reuses `capillary_caps`, `capillary_core`, `capillary_platform`, and `capillary_hub` unchanged.

## Common Mistakes & Anti-Bug Rules

- **Zero lint suppressions.** Keep `blood/blood-lint.json` clean (`{"allow": [], "affine": []}`). Fix findings at the root instead of adding allowlist entries or widening visibility.
- **File size & shape.** Every `.blood` and `.c` file MUST be `<= 800` lines (tightened from 1500) and every package directory `<= 40` `.blood` files.
- **Zero packed semicolons.** One statement per line, no trailing `;` outside strings, raw strings, char literals, `//` comments, and `[T; N]` brackets.
- **Zero `.copy()` calls.** Use `move`, borrows/views (`[u8]` / `view str` / `get_view`), or explicit `.clone()`. Always use `.len()` method calls.
- **Zero-`Unsafe` ABI handles.** `capillary_wasm` uses `std.hot` opaque handles (`box_new_shared` / `box_take` / `box_put` / `try_with_box` / `try_box_drop`) instead of raw pointers.
- **Wipe secrets.** Call `Bytes.zeroize()` to wipe auth/token buffers after use where practical.
- **Never block the TUI event loop.** Keep `std.sys.Fs.`, `std.sys.Process.`, `std.sys.Net.`, `http.`, `std.sys.Clock.sleep`, `std.time.sleep`, and `capillary_platform_fs_` out of `blood/capillary_tui/view*.blood` (both direct code and `${...}` interpolations).
- **C-shim safety.** `blood/capillary_platform/fs_private.c` must use `O_CLOEXEC`, retry `EINTR`, verify non-symlink regular files (`lstat` / `S_ISDIR`), enforce `0600` file / `0700` directory modes, and `fsync` parent directories on atomic writes.
- **Loopback-only overlay & XSS safety.** `capillary_headless` binds strictly to `127.0.0.1` (`Ipv4Addr.LOCALHOST`) and renders untrusted chat fields via `textContent` only (never `innerHTML`, `outerHTML`, or `document.write`).
- **Single pinned Blood revision.** All `anomalyco/blood.git` `rev:` pins across `blood/*/package.blood` and `commit:` entries in `blood/package.lock` must agree on `41b020de0f8213cccfbd1d538d937ca0eb4b9c1a` (`v0.0.24`).
- **No Rust, no Cargo, no legacy name.** Capillary is pure Blood plus minimal C shims.

## Rules

| Rule | Enforcer |
|---|---|
| Type safety, zero warnings, empty `allow` list | `blood check` + `blood lint` + `blood/blood-lint.json` (`just blood-check`) |
| 14-package DAG boundaries & single pinned Blood release (`v0.0.24` / `41b020de0`) | `blood/package.lock` + `capillary_tool guards` |
| Zero packed semicolons (incl. `${...}` interpolations) | `capillary_tool guards` (`check_packed_semicolons`) |
| No blocking I/O, HTTP/net, FFI, or `sleep` in `view*.blood` (interpolation-aware) | `capillary_tool guards` (`check_view_event_loop_guards`) |
| No retired legacy project name across repo | `capillary_tool guards` (`check_no_legacy_name`) |
| No Rust, no Cargo | `capillary_tool guards` (`run_all_checks`) |
| No WebView/Electron/CEF/OpenSSL or untrusted git URLs | `capillary_tool dep-budget` / `guards` |
| File size (`<= 800`), folder shape (`<= 40`), no private paths/hosts/CGNAT IPs | `capillary_tool guards` |
| CI & `justfile` lint all 14 workspace packages | `capillary_tool guards` (`check_lint_coverage`) |

## Verification

Run from the repository root (or inside `nix develop path:.`):

- `just blood-check` — `blood check` + `blood lint` across all 14 packages
- `just blood-dead` — advisory dead-code audit
- `just blood-test` — `blood test` across the workspace (including `pkg/verify` and `std.sys.MemFs` tests)
- `just blood-guards` — builds `capillary-tool` and runs `guards .`
- `just build` — builds `blood/target/capillary` and `blood/target/capillary-headless`
- `just build-wasm` — builds `blood/target/capillary.wasm`
- `just build-cdylib` — builds `blood/target/libcapillary.so` and `blood/target/capillary.h`
- `just ci` — runs `blood-check`, `blood-test`, and `blood-guards`
- `nix build path:.#default` — hermetic Nix package build (`capillary`)
- `nix build path:.#capillary-headless` — hermetic Nix build (`capillary-headless`)
