# Sakshi Development Roadmap

> **Current: v2.7.3** (pin: cyrius 6.8.1; the bundle needs cyrius ≥ 6.7.3, for `const` and,
> since 2.7.0, `bool`, and ≥ 6.7.21 for the sizes the README gives). One portable source
> builds for Linux x86_64, aarch64 and riscv64, Windows PE, macOS (x86_64 and arm64), AGNOS
> and the cx bytecode target. CI runs every test file natively, under qemu-aarch64, under wine
> (PE) and on cxvm, compiles them for AGNOS and both Mach-O targets, and runs the clock
> fallback under `qemu-x86_64 -cpu qemu64` (an x86 CPU with no invariant TSC). riscv64 has no
> CI lane yet (2.7.x below); 2.7.3's test files passed under qemu-riscv64 and on an Orange Pi
> RV2. 2.7.2's also passed on a Raspberry Pi 4, Windows, and an Apple silicon and an Intel
> Mac. The public API has been stable since 2.2.0.
>
> Shipped history lives in [`CHANGELOG.md`](../../CHANGELOG.md), audit findings in
> [`docs/audit/`](../audit/). This file tracks only what's ahead.

---

## Constraints on every release

- **Private names consumers call.** Keep their names and signatures in any refactor:
  - `_sk_log` (about 30 files across the ecosystem) and `_sk_log_level`;
  - `_sk_now_ns` (vidya, four sites);
  - `_sk_cpuid_invariant_tsc` and `_sk_clock_init` (vani up to 1.3.1; 1.3.2 calls
    `sakshi_clock_init`);
  - `_sk_clock_init_done` (yukti up to 2.5.0 sets it from a top-level initializer; 2.5.1 does
    not);
  - `_sk_tsc_scale`, `_sk_tsc_freq_hz` and `_sk_open`;
  - `_sk_file_fd` (thoth calls `exec_fd_cloexec` on it);
  - `_sk_emit_hook` (an agnosai test).

  They become `private` only in 3.0, once their callers have public replacements.
- **cyrius's fold rule.** The six functions `lib/log.cyr` calls never change, nor do the
  `SK_*` values it maps. The six are `sakshi_set_level` and `sakshi_error` / `_warn` /
  `_info` / `_debug` / `_trace`.
- **Patch vs minor.** A patch changes no public API and no output a correct program sees.
  New symbols, and any output change, are a minor. A minor gets the closeout pass.
- **No new dependencies.** sakshi's stdlib leaves stay `fnptr` and `atomic`
  (`dist/sakshi.deps`). An item that needs another leaf waits, or finds another way.

---

## 2.7.x — patches

- **A riscv64 lane, at the first pin whose cyrius release has `cycc_riscv64`** (planned for
  cyrius 6.8.2; 6.8.1's archive has no such compiler, and `cyrius build` no flag for it).
  - `scripts/check.sh riscv64`, beside `aarch64`: every `tests/tcyr` file built for riscv64 and
    run under qemu-riscv64, `sakshi.tcyr` held to 453 rows; and a CI job like `build-aarch64`.
  - Drop the stand-in then: the half of the `xcompile` gate that gives the riscv64 arms
    x86_64's name and compiles them.
  - qemu cannot stand for a board here. Its time CSR runs at the host's rate (about 2 GHz),
    so a test that expects a fast counter passes there and fails at 24 MHz.

No sakshi code change is queued. The hardware runs 2.6.2 asked for are done (2.7.2's CHANGELOG),
and vani 1.3.2 and yukti 2.5.1 have dropped the sakshi privates they used. Still open elsewhere:
**vidya** moves off `_sk_now_ns` once 2.8.0 has a public timestamp; nothing to file before then.

## 2.8.0 — errors meet logs: structured events

Planned for 2.7.0 until 2.6.2 split that minor in two.

- **`sakshi_log_err(level, msg, len, err)`.** A message logged with its unpacked code,
  category and context.
  - The binary header has a u8 category and no slot for a code or context, while a packed
    error's category is 16 bits. So the ring, atomic ring and UDP get the error flattened
    into the text, as `sakshi_log_kv` does. The hook and the chrome trace get it as fields.
  - Until then `category` is 0 on every event (documented in 2.6.1).
- **`sakshi_log_fields(level, msg, msg_len, fields)` plus field accessors.** Consumers stop
  hand-parsing the hook's fields block with `load64`, and `sakshi_log_kv`'s one-pair limit
  ends.
  - The chrome record (`rec[1024]`) holds one full-size pair (803 B at most), so N pairs
    need a total args budget.
- **`sakshi_log_kv` catches up** in the same pass:
  - honour `SAKSHI_LEVEL` / `SAKSHI_DISABLE_<LEVEL>`, as the level-gated spans do;
  - count the text targets' second cut in its return, not only the 256-byte scratch's.
- **A public timestamp accessor**, so vidya can stop calling `_sk_now_ns` (one of the
  privates 3.0 needs replaced).

## 2.9.0 — per-module log levels

Filtering is one global, `_sk_log_level`.

- Add a per-module override, `sakshi_set_module_level(mod, level)`, backed by a small
  `_sk_module_level[]` table.
- Add a module-aware log path that honours the override and falls back to the global. It
  must cover the six level fns, `sakshi_log_kv`, `sakshi_log_fields` and
  `sakshi_span_enter_at`, and through them what reaches the chrome trace.
- The consumer supplies `mod` as its own small int constant (e.g. `#define MOD_NET 3`):
  **explicit ids, no `__FILE__` / `#module`**. sakshi is the logger, so it provides the knob
  rather than waiting on an upstream feature.
- Composes with the compile-time `SAKSHI_LEVEL` elimination.

## 2.10.0 — the chrome trace and UDP off Linux

- **Real pid/tid in chrome traces off Linux.** Every non-Linux trace writes pid/tid 1 today.
  - PE: `GetCurrentProcessId` / `GetCurrentThreadId` (testable under wine);
  - macOS: both Mach-O backends already route the Linux numbers sakshi uses (needs a Mac);
  - AGNOS: getpid #2;
  - cx: getpid.
- **fork with an open trace.** Re-read the pid when it changes, so a child's records carry
  its own, and make a child's close leave the parent's file alone (2.6.2 documents both).
- **Name the process in the trace's metadata record.** It says `sakshi` today.
- **UDP output on macOS.** 2.7.2's runs met the condition: on arm64 and on Intel, a `sendto`
  through the stdlib delivered its datagram to a local listener.
  - Lift the refusal in `sakshi_output_udp`.
  - Write Darwin's `sockaddr_in`, whose first two bytes are `sin_len` and `sin_family`. Both
    Macs also delivered a datagram sent with the Linux layout sakshi builds, which holds
    length 2 and family 0 there, but that is not the documented layout.
  - A call that returned -1 then returns an fd, which is why this is not a patch.

## Later 2.x — each waits for a consumer that needs it

- **Span fields and a span's target.** pravash's stand-in writer wanted both, as Rust's
  `tracing` spans carry them: fields (`sph::step{n=10}`) and a target (the span's module,
  which the hook cannot see). A fields block on enter, like `sakshi_log_kv`'s, would reach
  the hook and the trace alike. Detail:
  [`issues/archive/2026-11-11-no-chrome-trace-export.md`](issues/archive/2026-11-11-no-chrome-trace-export.md).
- **A per-thread re-entrancy guard for the hook target.** 2.6.1's guard is one flag for the
  process, so it applies only until a program starts a thread. A per-thread one needs
  thread-local state, which sakshi does not have; the stdlib's TLS slots are in
  `lib/thread.cyr`, outside sakshi's two leaves.
- **Escape C1 controls and bidi / format characters on the text targets** (SK-2026-12-24,
  2.7.0 audit). 2.7.0 escapes C0 and DEL. U+0080-U+009F (`C2 9B` is CSI) and U+202A-U+202E /
  U+2066-U+2069 (Trojan Source) pass as UTF-8. None ends a record, but some terminals honour
  C1, and bidi characters reorder a displayed line. It changes the output of valid UTF-8 text.
- **Rate limiting and sampling:** drop repeated events and/or sample 1 in K on high-volume
  paths. spdlog's `dup_filter_sink` is the same idea.
- **A level from the environment.** The old plan, `sakshi_init_from_env` on cyrius's
  `getenv`, no longer fits. `getenv` returns a heap copy (cyrius 6.8.0), which would add
  `io` and `alloc` to `dist/sakshi.deps` and heap allocation to a library that promises
  none. Prefer a level-name parser the caller feeds.
- **journald priority.** Under systemd, stderr lines without an sd-daemon `<N>` prefix are
  stored at `info`, so `journalctl -p err` never sees a sakshi error. Either fix works:
  - an opt-in prefix on the stderr target (`<3>` for ERROR, ...);
  - a native-protocol sink when `$JOURNAL_STREAM` matches stderr, as spdlog and systemd do.
- **Wall-clock time.** Every timestamp is the reference clock since boot. A file appended
  across a reboot goes backwards, and no line matches journald or another host.
  - Record the epoch offset at calibration, in a META event and through an accessor, so a
    reader can convert.
  - An OTel bridge on the hook needs the same.
- **Trace and span ids in the output.** `sakshi_trace_set` stores an id that no output
  carries, and spans have no ids (OTel SpanId, W3C parent-id). Also document a mapping from
  `SK_*` levels to OTel SeverityNumber, whose order is inverted.
- **Longer text lines.** 256 bytes is far below RFC 5424's 2048 SHOULD and journald's 48K.
  The buffer is a stack local in `_sk_emit_ts`, so a larger cap costs no static data.
- **Recalibration that removes a lead.** `sakshi_clock_recalibrate` never steps the clock
  back. So a lead (from a fast scale, or one bad window) is kept forever and random-walks
  over recalibrations. Slewing it out keeps timestamps monotonic and returns to the
  reference.
- **Atomic ring layout v2.** A producer can still be lapped while it copies. Closing that
  needs generation-stamped slots or a CAS commit, versioned through the ring metadata
  event's format byte. The same stamps give the atomic ring what the plain ring got in 2.7.0:
  a read that starts on its oldest whole event. A lock-free tail without them could read a
  header a producer has reserved but not yet written, so 2.7.0 documents the limit instead.
- **An acquire load for the clock's first calibration.** On aarch64 and riscv64, a timestamp
  another thread takes at the instant the first calibration is published can be off (see
  `_sk_clock_install`).
  `atomic_load_acquire` (cyrius 6.7.20) on the scale closes that, and raises the bundle's
  minimum toolchain from 6.7.3 to 6.7.20, so it waits for a minor that raises it anyway. No run
  has shown the race; `sakshi_clock_init` before starting threads avoids it.

## Blocked on cyrius (upstream)

Of the eight filings 2.6.1 made, seven shipped in cyrius 6.7.20 to 6.7.22 (2.7.2 checked each on
6.8.0). One is open:

- **Constant `if` arms are not folded.** `2026-10-08-constant-if-arms-not-folded.md` (DEAD-10,
  placed on cyrius's DCE compaction arc). sakshi uses `#ifdef _SK_ANY_OFF` around the level-off
  mask since 2.6.1.

## 3.0 — breaking changes

- **Binary event header v2:** a u16 category, a slot for the error code and context, and
  the atomic ring's generation stamps. UDP packets carry no version marker, so this breaks
  existing readers.
- **File-level `private` for internals**, once every caller under Constraints has a public
  replacement (vani and yukti have moved already).
  - Cross-file internals in `src/` then need `public`, or `src/` is consolidated.
  - This also ends the `_sk_` name-collision class. mabda and vani renamed helpers to
    avoid it, and sankhya and shravan define `_sk_*` functions of their own.
- **Possibly retire `sakshi_set_output_fd`** (legacy compatibility).
