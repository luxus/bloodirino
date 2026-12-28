# Engineering Core (`Strict` Profile)

`capillary` follows the **`Strict`** profile on Blood **`v0.0.24`**.
Its external bottlenecks are platform rate limits (Twitch IRC/Helix, Kick API/Pusher,
YouTube Live Chat/InnerTube, X API/WS), TLS handshakes, emote CDN latency, and
terminal/overlay redraw throughput. Local hot paths (IRC/JSON/Pusher/protobuf
parsing, capability negotiation, badge/emote span layout, message filtering,
merged-feed deduplication, ring-buffer scrollback, and Kitty APC frame encoding)
are kept lean, pure, and zero-allocation where practical.

## Standing Rules

1. **Minimal visibility and earned symbols.** Default to `priv`; widen to `pub`
   only when another module or package genuinely consumes the symbol. Do not
   widen visibility to quiet lint warnings and avoid speculative abstractions.
2. **No "what" comments.** Skip comments that restate code, section banners,
   commented-out code, and untracked `TODO`s. Keep inline comments short and
   focused on non-obvious *why* (protocol quirks, Kitty escape hazards, OS/FD
   safety notes). Doc comments (`///`) state contracts on public items.
3. **Clear names and shallow control flow.** Queries name what they return;
   side-effecting functions carry verbs. Return early on refusals and model
   connection, auth, view, capability, and input flows with explicit enums and
   `CapSet` flags instead of parallel `bool`/`Option` flags.
4. **Validate before compute; refuse before touch.** Check bounds, URL schemes,
   UTF-8 codepoint boundaries, IRC tag escaping, and image dimensions before
   arithmetic, terminal output, or disk mutations. Propagate failures explicitly
   with `Result`/`Option`, `?`, `try`/`catch`, and `fails`. Keep
   `blood/blood-lint.json` at zero allowlist suppressions (`"allow": []`).
5. **Enforce rules in build config and CI.** Prefer the type system, compiler
   lints, `capillary_tool guards`, `@budget` proofs, and `pkg/verify` invariant
   tests over prose reminders. Static gates must fail closed on missing data or
   parse errors.
6. **Document architectural measurements.** Record rationale and rejected
   alternatives for non-obvious protocol, concurrency, or layout decisions.
   Every PR answers: *What did you prove?*
7. **Pure view rule.** `blood/capillary_tui/view*.blood` modules render immutable
   state snapshots only. They must never touch the filesystem, spawn processes,
   open sockets, call HTTP APIs, invoke `capillary_platform_fs_*` FFI, or `sleep`
   — neither in direct code nor inside `${...}` string interpolations.
8. **File size & formatting discipline.** Keep every `.blood` and `.c` file
   `<= 800` lines and every package directory `<= 40` `.blood` files. Write one
   statement per line with zero semicolon-packed lines and zero `.copy()` calls.

## Blood `v0.0.24` Performance & Memory Discipline

- **Avoid needless cloning.** Use `[u8]` / `view str` / `get_view` borrows,
  `Bytes`, and `@derive(Copy)` on small value structs across parsing, capability
  negotiation, layout, and Kitty encoding loops. Use `.len()` method calls.
- **Zero-`Unsafe` ABI handles.** Expose engine state across WASM/C11/iOS
  boundaries (`capillary_wasm`) via `std.hot` opaque handles rather than raw
  pointers or `std.Unsafe`.
- **Zeroize sensitive buffers.** Call `Bytes.zeroize()` on temporary auth/token
  buffers after use where practical.
- **Zero-allocation hot helpers.** Guard tight pure helpers with
  `@budget(max_heap_allocs: 0)` test wrappers where practical.
- **Bounded memory.** Chat scrollback, emote caches (512-entry LRU in
  `capillary_hub`), overlay DOM items (40 max), and Kitty image placement tables
  enforce explicit caps and deterministic eviction.
- **Linear handle cleanup.** Close sockets and worker handles deterministically
  with `defer` (e.g., `defer std.sys.Net.close_quiet(move fd)`).
- **C-shim hardening.** `blood/capillary_platform/fs_private.c` must use
  `O_CLOEXEC`, retry `EINTR`, verify non-symlink regular files (`lstat` /
  `S_ISDIR`), enforce `0600` file / `0700` directory permissions, and `fsync`
  parent directories on atomic writes.

## Trust Boundaries

- **Chat sources (Twitch / Kick / YouTube / X):** treat every inbound line,
  tag value, display name, JSON field, and badge/emote descriptor as untrusted
  input. Strip terminal control sequences (ESC/CSI/OSC/DCS/APC) before TTY
  rendering and render overlay fields via `textContent` only (zero `innerHTML`).
- **Emote CDNs:** restrict image/metadata fetches strictly to `https://` on the
  allowlisted origins (`cdn.7tv.app`, `cdn.betterttv.net`,
  `cdn.frankerfacez.com`, `static-cdn.jtvnw.net`, `files.kick.com`,
  `yt3.ggpht.com`). Enforce strict size and pixel-dimension caps before decoding.
- **Kitty graphics protocol:** sanitize image IDs, dimensions, and base64
  payloads; gate emission on negotiated `OutputCaps` / `EmoteCaps` so
  non-Kitty terminals degrade cleanly to text labels.
- **OBS overlay HTTP/SSE server:** bind strictly to `127.0.0.1`
  (`std.sys.Ipv4Addr.LOCALHOST`), emit `X-Content-Type-Options: nosniff` and
  `Cache-Control: no-store`, and never bind `0.0.0.0`.
- **Private credential store:** persist multi-platform OAuth tokens and API keys
  only in the `0700` config directory as `0600` atomically replaced files via
  `capillary_platform`, never logged or echoed in errors or diagnostics.
