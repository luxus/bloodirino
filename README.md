# Bloodirino

A fast, keyboard-driven Twitch chat TUI with Kitty Graphics Protocol emote
support (7TV global/channel and Twitch emotes), modeled after Chatterino2 and
written in pure **Blood (`v0.0.24`)** with a minimal hardened C shim for private
credential storage.

## Features

- **Pure-Blood core & TUI:** built on Blood's `pkg/tui`, `pkg/terminal`,
  `pkg/http`, `pkg/image`, and `pkg/verify` — no Rust, no Cargo, no WebView or
  Electron.
- **Kitty Graphics Protocol emotes:** `Auto`, `Direct`, `Unicode`, and `Off`
  modes (`bloodirino_kitty`) so terminals with Kitty graphics render inline
  emotes and other terminals degrade cleanly to text.
- **7TV & Twitch support:** anonymous read-only IRC by default, optional
  authenticated Twitch chat via OAuth Device Code flow or pasted token, with
  credentials stored atomically as `0600` files inside a `0700` directory.
- **GUI-ready architecture:** UI-agnostic `BackendCmd` / `BackendEvent` bus and
  strict package boundaries allow adding a native `bloodirino_gui` frontend via
  Blood's `pkg/ui` later without modifying the core, platform, or network
  libraries.
- **Enforced guardrails:** `bloodirino_tool` verifies package boundaries,
  pinned Blood revision parity, empty `blood-lint.json` allowlist, pure TUI view
  modules, file/directory size caps, private-string hygiene, and dependency
  budget.

## Architecture

```mermaid
flowchart TD
    TUI["bloodirino_tui (pkg/tui, pkg/terminal)"]
    GUI["bloodirino_gui (future, pkg/ui)"]
    KITTY["bloodirino_kitty (Kitty APC encoder & detect)"]
    NET["bloodirino_net (IRC, OAuth, 7TV/Twitch, image)"]
    PLAT["bloodirino_platform (XDG paths, 0600 fs_private.c)"]
    CORE["bloodirino_core (types, parser, state; zero internal deps)"]
    TOOL["bloodirino_tool (guards & dep-budget)"]

    TUI --> CORE
    TUI --> PLAT
    TUI --> KITTY
    TUI --> NET
    GUI -.-> CORE
    GUI -.-> PLAT
    GUI -.-> NET
    NET --> CORE
    NET --> PLAT
    PLAT --> CORE
    KITTY --> CORE
```

- `bloodirino_core` has zero internal dependencies.
- Library packages (`bloodirino_core`, `bloodirino_kitty`,
  `bloodirino_platform`, `bloodirino_net`) never depend on `bloodirino_tui`,
  `tui`, `terminal`, `ui`, or `bloodirino_tool`.
- `blood/bloodirino_tui/view*.blood` modules stay pure (no filesystem, process,
  network, HTTP, `bloodirino_platform_fs_*` FFI, or `sleep` calls).

## Quick Start

### Nix (recommended)

```sh
nix develop path:.
just ci        # check, lint (all 6 packages), test, and guards
just demo      # launch in offline demo mode
just run       # build and launch Bloodirino
```

Or build the package directly:

```sh
nix build path:.#default
./result/bin/bloodirino
```

### Host build (Linux)

Requirements: Blood **`v0.0.24`** (`41b020de0`), Clang 16+ (or compatible C
compiler via `BLOOD_HOST_CC`), `just`, and `pkg-config`.

```sh
just blood-check
just blood-test
just blood-guards
just build
./blood/target/bloodirino
```

### Authentication options

- **Anonymous (default):** connects read-only with no token required.
- **OAuth Device Code flow:** run `bloodirino auth --device` (or `/login`) with
  your Twitch Client ID configured in `config.json` (`twitch_client_id`) or via
  `--client-id ID`.
- **Existing token:** pass `bloodirino auth --token TOKEN` or sign in with
  `/auth <token>`. Credentials are written atomically with `0600` permissions
  inside a `0700` directory via `bloodirino_platform`.

### CLI options

- `--help` — print usage and exit
- `--demo` — launch built-in offline showcase (`#bloodirino`, `#forsen`, `#lirik`)
- `--dump-demo-frame` — print deterministic frame summary + Kitty escape sequences
- `--channels a,b` — override initial channel tabs
- `--kitty=auto|direct|unicode|off` — set Kitty Graphics Protocol mode
- `auth [--token TOKEN | --device | --client-id ID]` — configure Twitch OAuth credentials

## Keybindings & Slash Commands

| Action | Default |
|---|---|
| Send message / command | `Enter` |
| Jump to tab 1–9 | `Alt+1..9` |
| Cycle channel tab | `Tab` |
| Scroll chat history | `PgUp` / `PgDn` (`End` to resume auto-scroll) |
| Quit | `Ctrl+Q` / `/quit` |

Slash commands:

- `/join #chan` — join a Twitch channel tab
- `/part [#chan]` — leave the current or named channel tab
- `/tab <n>` — switch to tab number `<n>`
- `/login` — start Twitch OAuth Device Code flow
- `/auth <token>` — sign in with an existing OAuth token
- `/logout` — clear stored OAuth credentials and return to anonymous mode
- `/clear` — clear messages in the current tab
- `/demo` — toggle/launch offline demo chat traffic
- `/kitty <auto|direct|unicode|off>` — switch Kitty graphics rendering mode
- `/help` — show available commands
- `/quit` — disconnect and exit cleanly

## Verification

```sh
just blood-check    # blood check + blood lint (all 6 packages)
just blood-dead     # advisory dead-code report
just blood-test     # blood test (incl. pkg/verify & MemFs guardrail tests)
just blood-guards   # bloodirino-tool guards .
just build          # blood build bloodirino_tui.main -o target/bloodirino
```

See [AGENTS.md](AGENTS.md), [docs/engineering-core.md](docs/engineering-core.md),
and [docs/code-quality.md](docs/code-quality.md) for standing rules and trust
boundaries.

## License

MIT — see [LICENSE](LICENSE).
