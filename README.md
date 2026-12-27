# Bloodirino

A fast, keyboard-driven Twitch chat TUI with Kitty Graphics Protocol emote
support (7TV global/channel and Twitch emotes), modeled after Chatterino2 and
written in pure **Blood (`v0.0.24`)** with a minimal hardened C shim for private
credential storage.

## Features

- **Pure-Blood core & TUI:** built on Blood's `pkg/tui`, `pkg/terminal`,
  `pkg/http`, `pkg/image`, and `pkg/verify` — no Rust, no Cargo, no WebView or
  Electron.
- **Kitty Graphics Protocol emotes & badges:** `Auto`, `Direct`, `Unicode`, and
  `Off` modes (`bloodirino_kitty`) render inline 7TV/BTTV/FFZ/Twitch emotes and
  full global/channel Twitch chat badge icons (broadcaster, mod, VIP, subscriber,
  founder, partner, Prime, Turbo, bits, sub-gifter, hype train, artist, predictions,
  and more), degrading cleanly to colored shorthand tags (`[B]`, `[M]`, `[V]`,
  `[S12]`, `[Pr]`, `[♦]`, etc.) when graphics are unavailable.
- **7TV & Twitch support:** anonymous read-only IRC by default, optional
  authenticated Twitch chat via OAuth Device Code flow or pasted token, with
  credentials stored atomically as `0600` files inside a `0700` directory.
- **Zero-layout-shift image loading & 3-tier item cache:** reserves exact
  2-cell badge stubs (`B `, `M `, `V `, `S `, ...) and emote-width placeholders
  (`··`, `····`) while images decode so chat text never jumps. Caches catalog
  JSON responses (15-min TTL under `$XDG_CACHE_HOME/bloodirino/catalogs`),
  pre-decoded raw RGBA8 bitmaps (`BRGBA1` under `$XDG_CACHE_HOME/bloodirino/rgba`),
  and in-memory decoded assets in the worker (plus core badge pre-warming and a
  1024-slot Kitty image cache).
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
- **GitHub Pages browser helper:** run `bloodirino auth --web [--client-id ID]`
  (or open `https://luxus.github.io/bloodirino/` directly). 100% client-side
  Implicit Grant flow — your token never leaves the browser and is sent over
  loopback straight to `bloodirino` (or copied via `bloodirino auth --token TOKEN`).
- **OAuth Device Code flow:** run `bloodirino auth --device` (or `/login`) with
  your Twitch Client ID configured in `config.json` (`twitch_client_id`) or via
  `--client-id ID`.
- **Existing token:** pass `bloodirino auth --token TOKEN` or sign in with
  `/auth <token>`. Credentials are written atomically with `0600` permissions
  inside a `0700` directory via `bloodirino_platform`.

### First-class Rex support

Inside [Rex](https://www.superlogical.com/rex), Bloodirino automatically integrates:

- **Native tabs, splits, and atomic layouts:** hides the internal tab bar (`--pane`),
  names each pane `#channel`, opens `/join #chan` in a Rex tab, `/split #chan [dir]`
  in a Rex split, and launches multi-channel layouts atomically with
  `bloodirino rex layout <tabs|splits|vsplits|grid> <chan1> [chan2...]` (or
  `--layout=grid|splits|vsplits`).
- **Program Status (OSC 7501):** reports `working` (connecting), `idle` (watching),
  `blocked` (`kind=question` on mentions, `kind=auth` on login), `error` (disconnect),
  and `clear` on exit.
- **Program Resume (OSC 7577):** reports signed resume records (`pid`, `time`,
  `argv`, SHA-256 `mac` with `$OSC7577_TOKEN`) and clears on clean exit.
- **Lua config snippet:** copy [contrib/rex/bloodirino.lua](contrib/rex/bloodirino.lua)
  into `~/.config/rex/init.lua` for the `resume.trust.bloodirino` rule and custom
  actions bound to:
  - `Ctrl+Shift+T` (`bloodirino_open`) — open a channel in a new Rex tab
  - `Ctrl+Shift+S` (`bloodirino_split`) — split a channel beside the focused pane
  - `Ctrl+Shift+G` (`bloodirino_grid`) — open a balanced multi-channel split grid
  - `Ctrl+Shift+J` (`bloodirino_jump`) — jump to an open Bloodirino block (mentions first)
  - `Ctrl+Shift+M` (`bloodirino_send`) — send a sanitized message or slash command to a block
  - `Ctrl+Shift+N` (`bloodirino_next_mention`) — jump straight to the next unread mention across sessions
  - `Ctrl+Shift+O` (`bloodirino_hud`) — open the floating Bloodirino channel overview HUD
  - *(No restart needed — run `rex config reload`. Note: on remote sessions,
    Rex for Mac/Windows loads keybindings and custom actions from the local
    client's `~/.config/rex/init.lua`, while the remote Linux server's
    `~/.config/rex/init.lua` handles `resume.trust.bloodirino`.)*

- **Mention & stream-live sounds:**
  - Synthesizes a 140ms dual-tone WAV chime (`880 Hz -> 1320 Hz`) cached in
    `$XDG_CACHE_HOME/bloodirino/mention.wav` for mentions, and a 240ms ascending
    3-note triad chime (`523 -> 659 -> 784 Hz`) cached in `stream_live.wav` when
    a watched channel goes live.
  - Toggle with `/sound on|off|test`, `--no-sound`, or `"mention_sound"` /
    `"live_sound"` in `config.json` (and interactively in `/settings`).

### CLI options

- `--help` — print usage and exit
- `--demo` — launch built-in offline showcase (`#bloodirino`, `#forsen`, `#lirik`)
- `--dump-demo-frame` — print deterministic frame summary + Kitty escape sequences
- `--probe-live CHANNEL` — connect over TLS 1.2 IRC, test 7TV/BTTV/FFZ/Twitch emotes, and exit
- `--channels a,b` — override initial channel tabs
- `--pane` / `--internal-tabs` — force single-pane mode or keep internal tab bar in Rex
- `--layout=tabs|splits|vsplits|grid` — choose Rex multi-channel layout
- `--no-sound` — disable mention chime sound
- `--overlay` / `--hide-input` — hide input bar for clean streamer overlay mode (toggle anytime with `Ctrl+B` or `/overlay`)
- `--no-clock` — hide `HH:MM` message timestamps globally (override per channel with `/clock`)
- `--kitty=auto|direct|unicode|off` — set Kitty Graphics Protocol mode
- `rex layout <tabs|splits|vsplits|grid> <chan1> [chan2...]` — launch Rex layout window
- `auth [--web | --token TOKEN | --device] [--client-id ID]` — configure Twitch OAuth credentials

## Keybindings & Slash Commands

| Action | Default |
|---|---|
| Send message / command | `Enter` |
| Input cursor & line editing | `Left` / `Right` / `Home` / `End` / `Delete` / `Ctrl+A` / `Ctrl+E` / `Ctrl+W` / `Ctrl+U` |
| Sent-message history | `Ctrl+P` / `Ctrl+N` (restores draft) |
| Bracketed paste | `Cmd+V` / `Ctrl+Shift+V` (sanitized single-line paste) |
| Cycle autocomplete candidates / tabs | `Tab` / `Shift+Tab` |
| Switch tabs | Click tab / `Tab` / `Shift+Tab` / `/tab <n>` |
| Reorder tabs left / right | `Ctrl+PageUp` / `Ctrl+PageDown` (or `/move left|right`) |
| Toggle streamer overlay (hide input bar) | `Ctrl+B` (or `/overlay`) |
| Toggle `HH:MM` clock prefix | `Ctrl+T` (or `/clock`) |
| Reply to latest / cycle reply target | `Ctrl+R` / `Ctrl+Up` / `Ctrl+Down` (or left-click a message; click again to deselect) |
| User context menu (profile, reply, filter, ignore, mod) | Right-click a chat message (`Up`/`Down`/`Enter`, `1`–`7`, or `Esc`) |
| Search / filter chat scrollback | `Ctrl+F` (supports `is:mention`, `is:first`, `is:event`, `is:link`, `@user`) |
| Open latest link in chat | `Ctrl+O` (or `/open`) |
| Cancel active reply / clear search | `Esc` (or `/cancel`) |
| Scroll chat history | Mouse wheel / `Up` / `Down` / `PgUp` / `PgDn` (`End` to resume auto-scroll) |
| Quit | `Ctrl+Q` / `/quit` |

Slash commands:

- `/join #chan` — join a Twitch channel tab
- `/part [#chan]` — leave the current or named channel tab
- `/details` (or `/detail`) — open channel details (stream status, viewers, pinned message, account, Kitty mode, sound, emotes/badges, Rex info; press `w` to watch stream)
- `/settings` (or `/config`) — open the interactive settings floating pane (global mention/live sound, clock, hide-input overlay mode, Kitty mode, default layout, startup tab reordering with `[`/`]`/`r`, and per-channel overrides saved to `config.json`)
- `/clock [on|off|inherit | global on|off]` — toggle or save `HH:MM` timestamps globally or per channel
- `/overlay [on|off|inherit | global on|off]` (or `/hideinput`, `Ctrl+B`) — hide/show the input bar for streamer overlays
- `/chsound <mention|live> <on|off|inherit>` — override mention or stream-live sounds for the current channel
- `/move <left|right>` (or `Ctrl+PageUp` / `Ctrl+PageDown`) — reorder the current tab (uses Rex `session.move_window` inside Rex)
- `/sort` — resort open tabs (live channels first, then A–Z)
- `/user <name>` (or `/u`) — open floating usercard popup (IVR profile, roles, followers, bio, recent channel messages)
- `/emotes [filter]` — open floating emote picker (search and insert directly into the active Rex block)
- `/mentions` — open floating unified mentions log across all channels (`c` to clear)
- `/search [query]` — filter chat scrollback (`is:mention`, `is:first`, `is:event`, `is:link`, `@user`, substrings)
- `/highlight <word>` / `/unhighlight <word>` / `/highlights` — manage custom highlight rules saved in `config.json`
- `/ignore <user>` / `/unignore <user>` / `/ignores` — manage ignored users saved in `config.json`
- `/timeout <user> [seconds=600] [reason]` / `/ban <user> [reason]` / `/unban <user>` / `/delete [msg-id]` — Twitch Helix moderation commands
- `/watch [chan]` — open channel in configured `stream_player` (e.g. `mpv` / `streamlink`) or browser
- `/open` — open the latest `http://` or `https://` link in chat
- `/r [@user] [message]` (or `/reply`) — select a reply target or send a one-shot native Twitch reply
- `/cancel` — cancel the active reply target (or press `Esc` / click `[Esc / ×]`)
- `/tab <n>` — switch to tab number `<n>`
- `/login` — start Twitch OAuth Device Code flow
- `/auth <token>` — sign in with an existing OAuth token
- `/logout` — clear stored OAuth credentials and return to anonymous mode
- `/clear` — clear messages in the current tab
- `/demo` — toggle/launch offline demo chat traffic
- `/kitty <auto|direct|unicode|off>` — switch Kitty graphics rendering mode
- `/help` — show available commands
- `/quit` — disconnect and exit cleanly

Additional highlights:
- **Animated emotes:** multi-frame 7TV/BTTV WebP and GIF87a/89a LZW decoders, `BRGBA2` multi-frame disk cache, and Kitty Graphics Protocol animation playback (`a=f`/`a=a`).
- **Pre-join chat history:** automatically fetches recent messages from `recent-messages.robotty.de` when joining a channel (same API as Chatterino2), renders them dimmed with ID deduplication, re-tokenizes channel emotes once loaded, and suppresses mention chimes/unread alerts. Configure with `"recent_messages_limit"` in `config.json` (default `50`; set `0` to disable).
- **Styled Twitch events & cosmetics:** `[SUB]`, `[RESUB]`, `[GIFT]`, `[RAID]`, `[ANNOUNCE]` banners, `[1st]` first-time chatter badges, 7TV username paint color support, and EventSub poll/prediction/hype-train banners (`[POLL]`, `[PREDICTION]`, `[HYPE]`).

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
