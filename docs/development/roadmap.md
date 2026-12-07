# Sakshi Development Roadmap

> **Released: v2.6.1. In development: v2.6.2** (pin: cyrius 6.7.18; the bundle uses `const`, so it
> needs cyrius ≥ 6.7.2). One portable source builds for Linux x86_64 and aarch64, Windows PE,
> macOS (x86_64 and arm64), AGNOS and the cx bytecode target. CI runs every test file natively,
> under qemu-aarch64, under wine (PE) and on cxvm, compiles them for AGNOS and both Mach-O
> targets, and runs the clock fallback under `qemu-x86_64 -cpu qemu64` (an x86 CPU with no
> invariant TSC). The public API has been stable since 2.2.0.
>
> Shipped history lives in [`CHANGELOG.md`](../../CHANGELOG.md), audit findings in
> [`docs/audit/`](../audit/). This file tracks only what's ahead.

---

## Constraints on every release

- **Private names consumers call.** Keep their names and signatures in any refactor:
  - `_sk_log` (about 30 files across the ecosystem) and `_sk_log_level`;
  - `_sk_now_ns` (vidya, four sites);
  - `_sk_cpuid_invariant_tsc` and `_sk_clock_init` (vani 1.3.1);
  - `_sk_clock_init_done` (yukti 2.5.0 sets it from a top-level initializer);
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

## 2.6.2 — the patch batch

Patch-sized: CI, docs, hardware runs and upstream filings. None changes the public API or what
a correct program sees. Done so far (CHANGELOG [2.6.2]): the actions on their Node 24 majors
and pinned by SHA, one composite action for the toolchain install, row floors on every run lane,
the fork and fd-2 limits documented, the CHANGELOG's headings matched to the tags, and every
upstream item below filed as an issue in its own repo. What is left needs hardware:

- **Windows** (e.g. cyrius's cass). The append fix and the QPC clock were verified under wine
  only. 2.5.3 checked the append: a DCE-off PE built by cyrius 6.6.2 left 1 line after two
  sessions, and one built by 6.6.6 left 2. 2.5.4 moved the reference clock to
  QueryPerformanceCounter. Run the two-session probe: the log must hold both lines, the second
  timestamp later than the first by the real gap. The same run can confirm that `Sleep(10)`
  calibration windows clear 2.6.1's 5 ms floor. Tests that write `/tmp/...` resolve to `C:\tmp`
  there.
- **macOS** (arm64 and Intel, e.g. cyrius's ecb and ach). cyrius 6.6.5 and later route `sendto`
  on both Mach-O arches. A run that sends a datagram through the stdlib on each unblocks lifting
  sakshi's UDP refusal (2.10.0).

Neither changes code, so 2.6.2 can be tagged without them; they then move to 2.6.3 or ride
2.7.0.

### Filed in other repos (no sakshi code; tracked there)

- **vani: `sakshi_clock_init()` in place of `_sk_cpuid_invariant_tsc` / `_sk_clock_init`.**
  vani `docs/development/issues/2026-12-07-observability-enable-uses-sakshi-privates.md`.
  Waits on a cyrius stdlib with sakshi ≥ 2.6.0 (6.7.18 carries 2.5.10).
- **yukti: drop `_yk_sakshi_clock_guard`**, which writes `_sk_clock_init_done` to work around
  the exit 2.6.0 removed. yukti
  `docs/development/issues/2026-12-07-sakshi-clock-guard-obsolete-after-sakshi-2-6.md`. Waits on
  the same.
- **vidya** moves off `_sk_now_ns` once 2.8.0 has a public timestamp; nothing to file before then.

## 2.7.0 — the output-changing hardening

The fixes the 2.6.1 audit deferred because they change output. Each is a small, separate
change; ship them as one minor, with its closeout pass.

- **Neutralise control bytes on the text targets (CWE-117 / CWE-150).** Leads the release:
  rated MEDIUM in the [2.6.1 audit](../audit/2026-12-07-2.6.1-audit.md) (SK-2026-12-03).
  - The stderr and file targets, and `sakshi_ring_decode_event`, copy message bytes as
    they are. Under journald a NUL or LF ends the record, and a following `<N>` sets the
    priority of the next one. `<0>` is wall-broadcast to every terminal.
  - Escape C0 bytes and DEL in messages and span names (`\n`, `\r`, `\t`, `\x00`, ...),
    reusing the chrome trace's escape table.
  - Scan a word at a time, so a clean message costs a few instructions per 8 bytes.
  - tracing-subscriber made the same change for ANSI escapes (CVE-2025-58160).
  - README and `docs/architecture/overview.md` say this is planned for 2.7.0; update both.
- **Saturate an out-of-range error code or category at 0xFFFF instead of masking it**
  (SK-2026-12-19). Then `sakshi_err_new(0x10000, ERR_CAT_NONE)` can no longer pack to success.
- **Decode a wrapped ring** (the rest of SK-2026-08).
  - Once the 4 KiB ring has wrapped, `sakshi_ring_read_raw` returns a window that starts
    mid-event. The decoder refuses it, or first decodes a NUL run as fabricated FATAL
    records.
  - Track the oldest whole event (a ring tail, advanced past the headers about to be
    overwritten), and start reads on it.
  - The atomic ring needs a CAS-advanced tail, or the limit documented.
- **Closing a target that is not the active one leaves the active target alone.**
  `sakshi_output_file_close`, `sakshi_output_udp_close` and `sakshi_clear_emit_hook` today
  reset to stderr whatever is selected.
- **Small API that rides the minor:**
  - public `sakshi_spans_dropped_count` and `sakshi_aring_dropped_count`, one-line aliases
    of the private counters;
  - `: bool` returns on `sakshi_is_err` / `sakshi_is_ok`. Source-compatible; the minimum
    toolchain becomes cyrius 6.7.3.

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
- **UDP output on macOS**, after the 2.6.2 Mac runs.
  - Lift the refusal in `sakshi_output_udp`.
  - Write Darwin's `sockaddr_in`, whose first two bytes are `sin_len` and `sin_family`. The
    Linux layout sakshi builds reads there as length 2, family 0.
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
- **Rate limiting and sampling:** drop repeated events and/or sample 1 in K on high-volume
  paths. spdlog's `dup_filter_sink` is the same idea.
- **A level from the environment.** The old plan, `sakshi_init_from_env` on cyrius's
  `getenv`, no longer fits. In 6.7.18 `getenv` reads `/proc/self/environ` and returns a
  heap copy, which would add `io` and `alloc` to `dist/sakshi.deps` and heap allocation to a
  library that promises none. Prefer a level-name parser the caller feeds.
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
  event's format byte.

## Blocked on cyrius (upstream)

All filed in cyrius's `docs/development/issues/`, each reproduced on cyrius 6.7.18 and checked
against cyrius's open and archived issues, roadmaps and CHANGELOG for an existing filing.

- **Constant `if` arms are not folded.** `2026-10-08-constant-if-arms-not-folded.md` (DEAD-10,
  placed on cyrius's DCE compaction arc). sakshi uses `#ifdef _SK_ANY_OFF` around the level-off
  mask since 2.6.1.
- **DCE roots every `&fn`, even one inside a dead fn.**
  `2026-12-07-dce-roots-an-address-taken-in-a-dead-fn.md`. sakshi works around it since 2.6.1 by
  publishing the chrome writer as a closure, which DCE follows only from a live host.
- **DCE keeps a global that only dead fns use.** `2026-12-07-dce-keeps-globals-only-dead-fns-use.md`
  (the globals side of the open `2026-10-29-anuenue-dce-keeps-literals-of-dead-code.md`). The two
  4 KiB rings ship in every binary that includes sakshi, whether or not a ring target is selected.
- **Zero-initialised globals are written into the file.**
  `2026-12-07-zero-initialised-globals-are-written-into-the-file.md`. About 9 KB of sakshi's
  binary contribution is zero bytes. binutils' `size` reports them as bss, which is the number
  `scripts/check.sh`'s static-data budget reads.
- **Frame-trim drops the dead callee-saved restores but not the saves.**
  `2026-12-07-frame-trim-keeps-dead-callee-saved-saves.md`.
- **`-D NAME=VALUE` and a bare `-D SAKSHI_LEVEL` are silent.**
  `2026-12-07-cli-define-name-equals-value-is-silent.md`. The first defines a name containing
  `=`; the second reads as 0 in `#if`. Both are documented since 2.6.1.
- **No acquire load.** `2026-12-07-atomic-has-no-acquire-load.md`. `atomic_load` is a plain
  `ldr` on aarch64. An `ldar` would close the one aarch64 timestamp that can be off at the
  instant the first calibration is published (see `_sk_clock_install`).
- **The runtime does not reopen fds 0-2 at start.**
  `2026-12-07-runtime-does-not-reopen-closed-std-fds-at-start.md`. A process started with fd 2
  closed gives fd 2 to its first open file, and sakshi's default target logs into it (documented
  in the README since 2.6.2).

## 3.0 — breaking changes

- **Binary event header v2:** a u16 category, a slot for the error code and context, and
  the atomic ring's generation stamps. UDP packets carry no version marker, so this breaks
  existing readers.
- **File-level `private` for internals**, once vani, yukti and vidya have public
  replacements for the names they call (see Constraints).
  - Cross-file internals in `src/` then need `public`, or `src/` is consolidated.
  - This also ends the `_sk_` name-collision class. mabda and vani renamed helpers to
    avoid it, and sankhya and shravan define `_sk_*` functions of their own.
- **Possibly retire `sakshi_set_output_fd`** (legacy compatibility).
