# AGENTS.md — `bloodirino`

**Bloodirino — Twitch chat client written in Blood.**

Fast, keyboard-driven Twitch chat TUI with Kitty graphics protocol emote
support (7TV/BTTV/FFZ/Twitch emotes), modeled after Chatterino2 and written in
pure Blood (`.blood`) with minimal C shims for private credential storage.

Profile: **`docs/engineering-core.md` (`Strict`)**.

> [!WARNING]
> **Toolchain trap:** check `blood --version` before building. Bloodirino
> targets Blood **`v0.0.24`** (`41b020de0f8213cccfbd1d538d937ca0eb4b9c1a`).
> Prefer `nix develop path:.` when available so `blood`, `clang`, `just`, and
> `pkg-config` match CI.

## Read First, in Order

1. `docs/engineering-core.md` — rule core (`Strict` profile).
2. `docs/code-quality.md` — bug-to-enforcer registry and trust boundaries.

## Workspace

| Package | Tier | Responsibility |
|---|---|---|
| `bloodirino_tui` | First-Party (`strict`) | Native terminal client binary (`bloodirino_tui.main`): `pkg/tui` + `pkg/terminal` event loop, layout, views, input handling, Kitty image output, background worker orchestration. |
| `bloodirino_net` | First-Party (`strict`) | Twitch IRC/TLS client, Helix/OAuth authentication, 7TV/BTTV/FFZ/Twitch emote fetching and image decoding, reconnect/backoff policies. |
| `bloodirino_kitty` | First-Party (`strict`) | Pure Kitty graphics protocol encoder, terminal capability detection, APC framing, image placement/deletion commands, animated frame scheduling. |
| `bloodirino_platform` | First-Party (`strict`) | XDG config/cache/state path resolution and private atomic file storage (`0600` file / `0700` dir via `fs_private.c`). |
| `bloodirino_core` | First-Party (`strict`) | Pure domain model: IRC parsing, message/badge/emote spans, tabs/splits, highlights, filters, slash commands, state machines, rate limits. Zero internal dependencies. |
| `bloodirino_tool` | First-Party (`strict`) | Repository guardrails (`guards`) and dependency budget (`dep-budget`) enforced in CI. |

Future GUI path: a native desktop frontend (`bloodirino_gui`) can be added
alongside `bloodirino_tui` using Blood's `pkg/ui` toolkit (and `blood-ui` from
`blood-nix`), reusing `bloodirino_core`, `bloodirino_platform`, and
`bloodirino_net` unchanged because library packages never depend on `tui`,
`terminal`, `ui`, or `bloodirino_tui`.

Dependency direction:
`bloodirino_tui` → `bloodirino_core`, `bloodirino_platform`, `bloodirino_kitty`, `bloodirino_net`.
`bloodirino_net` → `bloodirino_core`, `bloodirino_platform`.
`bloodirino_platform` → `bloodirino_core`.
`bloodirino_kitty` → `bloodirino_core`.
`bloodirino_core` has no internal dependencies.
Library packages never depend on `bloodirino_tui`, `tui`, `terminal`, `ui`, or `bloodirino_tool`.

## Common Mistakes & Anti-Bug Rules

- **Zero lint suppressions.** Keep `blood/blood-lint.json` clean (`"allow": []`).
  Fix findings at the root instead of adding allowlist entries or widening
  visibility.
- **Zero-copy & value types on hot paths.** Prefer `[u8]` / `view str` borrows,
  `get_view`, `Bytes`, and `@derive(Copy)` for small PODs over cloning strings
  or `Vec`s in rendering/parsing loops. Guard hot helpers with
  `@budget(max_heap_allocs: 0)` tests where practical.
- **Never block the TUI event loop.** Keep filesystem, process, network, HTTP,
  `bloodirino_platform_fs_*` FFI, and `sleep` calls out of
  `blood/bloodirino_tui/view*.blood`. Route side effects through background
  workers and channels.
- **C-shim safety.** `blood/bloodirino_platform/fs_private.c` must use
  `O_CLOEXEC`, retry `EINTR`, verify non-symlink regular files (`lstat` /
  `S_ISDIR`), enforce `0600` file / `0700` directory modes, and `fsync` parent
  directories on atomic writes.
- **UTF-8 safety.** Never slice strings at raw byte offsets when truncating,
  wrapping, or highlighting chat messages; split on valid UTF-8 codepoint
  boundaries.
- **Single pinned Blood revision.** All `anomalyco/blood.git` `rev:` pins across
  `blood/*/package.blood` and `commit:` entries in `blood/package.lock` must
  agree on `41b020de0f8213cccfbd1d538d937ca0eb4b9c1a` (`v0.0.24`).
- **File size & shape.** Keep every `.blood` and `.c` file `<= 1500` lines and
  every package directory `<= 40` `.blood` files.
- **No Rust, no Cargo.** Bloodirino is pure Blood plus minimal C shims.

## Rules

| Rule | Enforcer |
|---|---|
| Type safety, zero warnings, empty `allow` list | `blood check` + `blood lint` + `blood/blood-lint.json` (`just blood-check`) |
| Strict package boundaries & single pinned Blood release (`v0.0.24` / `41b020de0`) | `blood/package.lock` + `bloodirino_tool guards` |
| No blocking I/O, HTTP/net, FFI, or `sleep` in `view*.blood` | `bloodirino_tool guards` (`check_view_event_loop_guards`) |
| No Rust, no Cargo | `bloodirino_tool guards` (`run_all_checks`) |
| No WebView/Electron/CEF/OpenSSL or untrusted git URLs | `bloodirino_tool dep-budget` / `guards` |
| File size (`<= 1500`), folder shape (`<= 40`), no private paths/hosts/CGNAT IPs | `bloodirino_tool guards` |
| CI & `justfile` lint all 6 workspace packages | `bloodirino_tool guards` (`check_lint_coverage`) |

## Verification

Run from the repository root (or inside `nix develop path:.`):

- `just blood-check` — `blood check` + `blood lint` across all 6 packages
- `just blood-dead` — advisory dead-code audit
- `just blood-test` — `blood test` across the workspace (including `pkg/verify` and `std.sys.MemFs` tests)
- `just blood-guards` — builds `bloodirino-tool` and runs `guards .`
- `just build` — builds `blood/target/bloodirino` (`bloodirino_tui.main`)
- `just ci` — runs `blood-check`, `blood-test`, and `blood-guards`
- `nix build path:.#default` — hermetic Nix package build
