# Engineering Core (`Strict` Profile)

`bloodirino` follows the **`Strict`** profile on Blood **`v0.0.24`**.
Its external bottlenecks are Twitch IRC/Helix rate limits, TLS handshakes,
7TV/emote CDN latency, and terminal redraw throughput. Local hot paths (IRC
line parsing, badge/emote span layout, message filtering, ring-buffer scrollback,
and Kitty APC frame encoding) are kept lean, pure, and zero-allocation where
practical.

## Standing Rules

1. **Minimal visibility and earned symbols.** Default to `priv`; widen to `pub`
   only when another module or package genuinely consumes the symbol. Do not
   widen visibility to quiet lint warnings and avoid speculative abstractions.
2. **No "what" comments.** Skip comments that restate code, section banners,
   commented-out code, and untracked `TODO`s. Keep inline comments short and
   focused on non-obvious *why* (IRC quirks, Kitty protocol hazards, OS/FD
   safety notes). Doc comments (`///`) state contracts on public items.
3. **Clear names and shallow control flow.** Queries name what they return;
   side-effecting functions carry verbs. Return early on refusals and model
   connection, auth, view, and input flows with explicit enums instead of
   parallel `bool`/`Option` flags.
4. **Validate before compute; refuse before touch.** Check bounds, URL schemes,
   UTF-8 codepoint boundaries, IRC tag escaping, and image dimensions before
   arithmetic, terminal output, or disk mutations. Propagate failures explicitly
   with `Result`/`Option`, `?`, `try`/`catch`, and `fails`. Keep
   `blood/blood-lint.json` at zero allowlist suppressions (`"allow": []`).
5. **Enforce rules in build config and CI.** Prefer the type system, compiler
   lints, `bloodirino_tool guards`, `@budget` proofs, and `pkg/verify` invariant
   tests over prose reminders. Static gates must fail closed on missing data or
   parse errors.
6. **Document architectural measurements.** Record rationale and rejected
   alternatives for non-obvious protocol, concurrency, or layout decisions.
   Every PR answers: *What did you prove?*
7. **Pure view rule.** `blood/bloodirino_tui/view*.blood` modules render immutable
   state snapshots only. They must never touch the filesystem, spawn processes,
   open sockets, call HTTP APIs, invoke `bloodirino_platform_fs_*` FFI, or
   `sleep`.

## Blood `v0.0.24` Performance & Memory Discipline

- **Avoid needless cloning.** Use `[u8]` / `view str` / `get_view` borrows,
  `Bytes`, and `@derive(Copy)` on small value structs across IRC parsing,
  layout, and Kitty encoding loops.
- **Zero-allocation hot helpers.** Guard tight pure helpers with
  `@budget(max_heap_allocs: 0)` test wrappers where practical.
- **Measure before optimizing further.** Use `blood profile` and `blood bench`
  when investigating frame-time or allocation regressions.
- **Bounded memory.** Chat scrollback, emote caches, and image placement tables
  must enforce explicit caps and O(1) or deterministic eviction so busy Twitch
  chats never grow memory unboundedly.
- **C-shim hardening.** `blood/bloodirino_platform/fs_private.c` must use
  `O_CLOEXEC`, retry `EINTR`, verify non-symlink regular files (`lstat` /
  `S_ISDIR`), enforce `0600` file / `0700` directory permissions, and `fsync`
  parent directories on atomic writes.

## Trust Boundaries

- **Twitch IRC / Helix:** treat every inbound IRC line, tag value, display name,
  and badge/emote field as untrusted input. Strip terminal control sequences
  (ESC/CSI/OSC/DCS/APC) before rendering text to the TTY so malicious chat
  messages cannot inject terminal escapes.
- **7TV / Emote CDNs:** restrict image/metadata fetches to expected `https`
  origins, enforce strict response size and pixel-dimension caps before
  decoding, and never pass untrusted bytes straight to Kitty APC sequences.
- **Kitty graphics protocol:** sanitize image IDs, dimensions, and base64
  payloads; gate emission on detected terminal capability so non-Kitty terminals
  degrade cleanly to text labels.
- **Private credential store:** persist OAuth tokens and client secrets only in
  the `0700` config/state directory as `0600` atomically replaced files via
  `bloodirino_platform`, never logged or echoed in errors or diagnostics.
