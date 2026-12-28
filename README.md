# Capillary

A modular, multi-platform live chat engine and client written in pure **Blood (`v0.0.24`)**
with a minimal hardened C shim for private credential storage. Supports **Twitch**,
**Kick**, **YouTube**, and **X** with merged feeds, negotiated capabilities,
Kitty Graphics Protocol emotes, Rex native blocks, an OBS Browser Source HTTP/SSE
overlay server, a headless AI/script NDJSON stdio bridge, and a zero-`Unsafe`
WASM/C11 ABI.

## Features

- **14-package pure-Blood architecture:** built on Blood's `pkg/tui`,
  `pkg/terminal`, `pkg/http`, `pkg/tls`, `pkg/image`, `pkg/regex`, and
  `pkg/verify` — no Rust, no Cargo, no WebView or Electron.
- **4 live chat sources (lazily activated by `capillary_hub`):**
  - **Twitch (`capillary_source_twitch`):** IRCv3 over TLS 1.2 / WebSocket, OAuth Device Code & web helper, Helix moderation & usercards, EventSub polls/predictions/hype trains, IVR stream status & pinned messages, `recent-messages.robotty.de` history.
  - **Kick (`capillary_source_kick`):** Pusher WebSocket client, `[emote:id:name]` parsing, 7TV Kick user emotes, v1/v2 channel lookup & `slug@chatroom_id` override, send/ban REST helpers.
  - **YouTube (`capillary_source_youtube`):** Live Chat API v3 + InnerTube fallback, SuperChat monetary pills, custom emotes & badges.
  - **X (`capillary_source_x`):** X API v2 live reply polling/posting and `wss://` broadcast chat adapter.
- **Modular capability model (`capillary_caps`):** `CapSet`, `EmoteCaps`,
  `OutputCaps`, `SourceCaps`, `FeedCaps`, `ModCaps`, `MessageLimits`, and
  `SendValidation` negotiate features cleanly between any source and any output
  (TUI, Rex block, OBS overlay, headless stdio, WASM, future desktop GUI / iOS).
- **Merged multi-platform feeds & send routing:** combine any set of sources
  into a single feed (`--feed multichat=twitch:a,kick:b,yt:c,x:d` or `/merge`).
  Platform pills (`[TW]`, `[KC]`, `[YT]`, `[X]`) identify each message; press
  `Ctrl+G` or run `/target` to route outbound messages to a single source or fan
  out to all writable sources.
- **Kitty Graphics Protocol emotes & 3-tier cache (`capillary_kitty`, `capillary_media`):**
  `Auto`, `Direct`, `Unicode`, and `Off` modes render static and animated
  7TV/BTTV/FFZ/Twitch/Kick/YouTube emotes and badges with zero layout shift,
  15-min catalog caching, `BRGBA1`/`BRGBA2` disk caches, and a 512-entry LRU
  worker cache.
- **Multiple outputs from one core:**
  - **TUI (`capillary`):** keyboard-driven terminal UI with first-class Rex block integration.
  - **OBS overlay (`capillary-headless --overlay-http [PORT]`):** loopback-only (`127.0.0.1`) transparent HTTP/SSE Browser Source overlay with strict `textContent`-only XSS safety.
  - **Headless AI bridge (`capillary-headless --stdio`):** newline-delimited JSON command/event loop for scripts and agents.
  - **WASM / C11 / iOS ABI (`capillary_wasm`):** `cdylib` (`libcapillary.so` + `capillary.h` and `capillary.wasm`) using `std.hot` opaque handles with zero `std.Unsafe`.
- **Enforced guardrails (`capillary_tool`):** verifies 14-package DAG
  boundaries, pinned Blood `v0.0.24` revision parity, empty `blood-lint.json`
  allowlist, `<= 800`-line file limit, zero packed semicolons, pure TUI view
  modules (interpolation-aware), zero legacy names, private-string hygiene, and
  dependency budget.

## Architecture

```mermaid
flowchart TD
    TUI["capillary_tui (binary: capillary)"]
    HEADLESS["capillary_headless (stdio + OBS SSE)"]
    GUI["capillary_gui (future, pkg/ui)"]
    WASM["capillary_wasm (WASM / C11 ABI)"]
    HUB["capillary_hub (lazy multi-source orchestrator)"]
    TW["capillary_source_twitch"]
    KC["capillary_source_kick"]
    YT["capillary_source_youtube"]
    XS["capillary_source_x"]
    MEDIA["capillary_media (emotes, badges, cache, decoders)"]
    KITTY["capillary_kitty (Kitty APC & Rex OSC)"]
    PLAT["capillary_platform (XDG, v2 auth, 0600 fs_private.c)"]
    CORE["capillary_core (feeds, state, wire, overlay)"]
    CAPS["capillary_caps (CapSet & capability negotiation)"]
    TOOL["capillary_tool (guards & dep-budget)"]

    TUI --> HUB
    TUI --> TW
    TUI --> KITTY
    TUI --> PLAT
    TUI --> CORE
    TUI --> CAPS
    HEADLESS --> HUB
    HEADLESS --> PLAT
    HEADLESS --> CORE
    HEADLESS --> CAPS
    GUI -.-> HUB
    GUI -.-> PLAT
    GUI -.-> CORE
    GUI -.-> CAPS
    WASM --> CORE
    WASM --> CAPS
    HUB --> TW
    HUB --> KC
    HUB --> YT
    HUB --> XS
    HUB --> MEDIA
    HUB --> PLAT
    HUB --> CORE
    HUB --> CAPS
    TW --> MEDIA
    TW --> PLAT
    TW --> CORE
    TW --> CAPS
    KC --> CORE
    KC --> CAPS
    YT --> CORE
    YT --> CAPS
    XS --> CORE
    XS --> CAPS
    MEDIA --> PLAT
    MEDIA --> CORE
    MEDIA --> CAPS
    KITTY --> CORE
    KITTY --> CAPS
    PLAT --> CORE
    PLAT --> CAPS
    CORE --> CAPS
```

- `capillary_caps` has zero internal dependencies.
- `capillary_core` depends only on `capillary_caps` internally.
- `capillary_wasm` depends only on `capillary_caps` and `capillary_core` internally.
- Source packages (`capillary_source_*`) never depend on each other or `capillary_hub`.
- All 11 library packages never depend on `capillary_tui`, `capillary_headless`, `tui`, `terminal`, `ui`, or `capillary_tool`.

## Quick Start

### Nix (recommended)

```sh
nix develop path:.
just ci              # check, lint (all 14 packages), test, and guards
just demo            # launch TUI in 4-platform offline demo mode
just overlay-demo    # start OBS overlay server on http://127.0.0.1:8787
just headless-demo   # start AI/script NDJSON stdio bridge in demo mode
```

Direct Nix builds:

```sh
nix build path:.#default             # capillary TUI
nix build path:.#capillary-headless  # capillary-headless daemon
```

### Host build (Linux)

Requirements: Blood **`v0.0.24`** (`41b020de0f8213cccfbd1d538d937ca0eb4b9c1a`),
Clang 16+ (or compatible C compiler via `BLOOD_HOST_CC`), `just`, and `pkg-config`.

```sh
just blood-check
just blood-test
just blood-guards
just build
just build-cdylib    # optional: target/libcapillary.so + target/capillary.h
just build-wasm      # optional: target/capillary.wasm
```

## Authentication & Environment Variables

Credentials are stored atomically in a `0600` multi-platform v2 `auth.json` inside
a `0700` `$XDG_CONFIG_HOME/capillary/` directory (legacy single-Twitch `auth.json`
is still read automatically).

- **Twitch:** `capillary auth --platform twitch [--web | --token TOKEN | --device] [--client-id ID]` (or browser helper at `https://luxus.github.io/capillary/`)
- **Kick:** `capillary auth --platform kick --token TOKEN`
- **YouTube:** `capillary auth --platform youtube --token TOKEN` (or `--api-key KEY`)
- **X:** `capillary auth --platform x --token TOKEN`

Supported environment overrides:

| Variable | Purpose |
|---|---|
| `CAPILLARY_CHANNELS` | Comma-separated initial channels (e.g. `twitch:a,kick:b,yt:c,x:d`) |
| `CAPILLARY_FEEDS` | Merged feed specs (`name=src1+src2;other=src3+src4`) |
| `CAPILLARY_TWITCH_TOKEN` | Twitch OAuth token override |
| `CAPILLARY_TWITCH_USER` | Twitch username override |
| `CAPILLARY_TWITCH_CLIENT_ID` | Twitch application Client ID |
| `CAPILLARY_KICK_TOKEN` | Kick bearer token override |
| `CAPILLARY_YOUTUBE_TOKEN` | YouTube OAuth token override |
| `CAPILLARY_YOUTUBE_API_KEY` | YouTube Data API v3 key |
| `CAPILLARY_X_TOKEN` | X API v2 bearer token override |
| `CAPILLARY_X_CHAT_ENDPOINT` | X broadcast chat `wss://` endpoint |

## CLI Options

### `capillary` (TUI)

- `--help` — print usage and exit
- `--demo` — launch built-in 4-platform showcase (`multichat`, `twitch:forsen`, `kick:xqc`)
- `--dump-demo-frame` — print deterministic frame summary with `TW`/`KC`/`YT`/`X` messages and Kitty `\x1b_G` sequences
- `--probe-live CHANNEL` — connect live over TLS 1.2 IRC, test emote loading, and exit
- `--channels a,b` — override initial sources (supports `twitch:`, `kick:`, `youtube:`/`yt:`, `x:`)
- `--feed name=src1,src2` — repeatable merged multi-platform feed definition
- `--pane` / `--internal-tabs` — force single-pane mode or keep internal tab bar in Rex
- `--layout=tabs|splits|vsplits|grid` — choose Rex multi-channel layout
- `--no-sound` — disable mention and stream-live chimes
- `--overlay` / `--hide-input` — hide input bar for streamer overlay mode (`Ctrl+B` / `/overlay`)
- `--no-clock` — hide `HH:MM` message timestamps globally (`Ctrl+T` / `/clock`)
- `--kitty=auto|direct|unicode|off` — set Kitty Graphics Protocol mode
- `rex layout <tabs|splits|vsplits|grid> <chan1> [chan2...]` — launch Rex layout window
- `auth [--platform twitch|kick|youtube|x] [--web | --token TOKEN | --device] [--client-id ID] [--api-key KEY]` — configure credentials

### `capillary-headless` (AI bridge & OBS overlay)

- `--stdio` — run newline-delimited JSON command/event loop on stdin/stdout
- `--overlay-http [PORT]` — serve transparent OBS Browser Source overlay on `http://127.0.0.1:PORT` (default `8787`)
- `--demo` — populate a merged 4-platform demo feed
- `--channels a,b` / `--feed name=src1,src2` — configure initial sources and merged feeds
- `--help` / `-h` — print usage and exit

HTTP overlay endpoints (loopback-only): `/` or `/overlay` (OBS HTML), `/events` (live SSE), `/snapshot` (JSON), `/caps` (JSON), `/health`.

## Keybindings & Slash Commands

| Action | Default |
|---|---|
| Send message / command | `Enter` |
| Cycle send target on merged feeds | `Ctrl+G` |
| Input editing | `Left` / `Right` / `Home` / `End` / `Delete` / `Ctrl+A` / `Ctrl+E` / `Ctrl+W` / `Ctrl+U` |
| Sent-message history | `Ctrl+P` / `Ctrl+N` |
| Cycle autocomplete / tabs | `Tab` / `Shift+Tab` |
| Reorder tabs left / right | `Ctrl+PageUp` / `Ctrl+PageDown` |
| Toggle streamer overlay / clock | `Ctrl+B` / `Ctrl+T` |
| Reply target / cycle | `Ctrl+R` / `Ctrl+Up` / `Ctrl+Down` |
| Search / filter (`platform:`, `p:`, `is:mention`, `@user`) | `Ctrl+F` |
| Open latest link | `Ctrl+O` |
| Cancel reply / clear search | `Esc` |
| Scroll history | Mouse wheel / `Up` / `Down` / `PgUp` / `PgDn` (`End` for live) |
| Quit | `Ctrl+Q` / `/quit` |

Key slash commands: `/join`, `/part`, `/split`, `/merge <name> <src...>`, `/add <src>`,
`/remove <src>`, `/target <src|all>`, `/sources`, `/caps [platform]`, `/details`,
`/settings`, `/user`, `/emotes`, `/mentions`, `/search`, `/highlight`, `/ignore`,
`/timeout`, `/ban`, `/unban`, `/delete`, `/clock`, `/overlay`, `/chsound`, `/move`,
`/sort`, `/watch`, `/open`, `/reply`, `/login`, `/auth`, `/logout`, `/clear`, `/demo`,
`/kitty`, `/help`, `/quit`.

## Rex Integration

Copy [contrib/rex/capillary.lua](contrib/rex/capillary.lua) into
`~/.config/rex/init.lua` and run `rex config reload` for `resume.trust.capillary`
and custom actions (`capillary_open`, `capillary_split`, `capillary_grid`,
`capillary_merge`, `capillary_jump`, `capillary_send`, `capillary_next_mention`,
`capillary_hud`). Capillary emits OSC 7501 status updates and signed OSC 7577
resume records inside Rex.

## Verification

```sh
just blood-check    # blood check + blood lint (all 14 packages)
just blood-dead     # advisory dead-code report
just blood-test     # blood test (incl. pkg/verify & MemFs guardrail tests)
just blood-guards   # capillary-tool guards .
just build          # build capillary and capillary-headless
just build-cdylib   # build libcapillary.so and capillary.h
just build-wasm     # build capillary.wasm
```

See [AGENTS.md](AGENTS.md), [docs/engineering-core.md](docs/engineering-core.md),
and [docs/code-quality.md](docs/code-quality.md) for standing rules and trust
boundaries.

## License

MIT — see [LICENSE](LICENSE).
