# Sakshi Development Roadmap

> **Current: v2.6.1** (pin: cyrius 6.7.18; the bundle uses `const`, so it needs cyrius ≥ 6.7.2).
> One portable source builds for Linux x86_64 and aarch64, Windows PE, macOS (x86_64 and
> arm64), AGNOS and the cx bytecode target. CI runs every test file natively, under
> qemu-aarch64, under wine (PE) and on cxvm, compiles them for AGNOS and both Mach-O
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

---

## 2.6.x — patches

What is left in the 2.6 line needs hardware or another repo; no sakshi code change is queued.

- **UDP output on macOS.** cyrius 6.6.5 and later route `sendto` on both Mach-O arches.
  - The refusal in `sakshi_output_udp` stays until a run on a real Mac of each kind (arm64
    and Intel, e.g. cyrius's ecb and ach hosts), since there is no macOS CI lane.
  - Lifting it also means writing Darwin's `sockaddr_in`, whose first two bytes are
    `sin_len` and `sin_family`. The Linux layout sakshi builds reads there as length 2,
    family 0.
  - Lifting it turns a -1 into an fd, so it may ride 2.7.0 instead.
- **Confirm the Windows append fix and the QPC clock on real hardware.**
  - Both were verified under wine only. 2.5.3 checked the append: a DCE-off PE built by
    cyrius 6.6.2 left 1 line after two sessions, and one built by 6.6.6 left 2. 2.5.4 moved
    the reference clock to QueryPerformanceCounter.
  - Run the two-session probe once on a real Windows host (e.g. cyrius's cass). The log
    must hold both lines, the second timestamp later than the first by the real gap.
  - The same run can confirm that `Sleep(10)` calibration windows clear 2.6.1's 5 ms floor.
  - Tests that write `/tmp/...` resolve to `C:\tmp` there.
- **Coordination (no sakshi code):**
  - **Ask cyrius to refold sakshi 2.6.x as `lib/sakshi.cyr`.** cyrius 6.7.18 still ships
    sakshi 2.5.10. Every consumer that lists sakshi in `[deps].stdlib` therefore lacks
    2.6.0's exit fix (SK-2026-12-01) and the 2.6.1 fixes. That includes pravash, ushma,
    sigil and hisab, and cyrius's own log, mabda, patra, sandhi, vani, yantra and yukti.
    cyrius refuses a `[deps.sakshi]` package while sakshi is also a stdlib leaf.
  - **Point vani and yukti at `sakshi_clock_init()`** (2.6.0) in place of the privates
    above. Point vidya at a public timestamp once 2.7.0 has one.

## 2.7.0 — the next minor: errors meet logs, and the output-changing hardening

One minor, with its closeout pass. Everything here adds public API or changes output, which
is why none of it went into a patch.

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
  - Make `sakshi_log_kv` honour `SAKSHI_LEVEL` / `SAKSHI_DISABLE_<LEVEL>` too, as the
    level-gated spans do.
  - Its return could count the text targets' second cut as well.
- **Neutralise control bytes on the text targets (CWE-117 / CWE-150).** Rated MEDIUM in the
  [2.6.1 audit](../audit/2026-12-07-2.6.1-audit.md) (SK-2026-12-03, re-rated).
  - The stderr and file targets, and `sakshi_ring_decode_event`, copy message bytes as
    they are. Under journald a NUL or LF ends the record, and a following `<N>` sets the
    priority of the next one. `<0>` is wall-broadcast to every terminal.
  - Escape C0 bytes and DEL in messages and span names (`\n`, `\r`, `\t`, `\x00`, ...),
    reusing the chrome trace's escape table.
  - Scan a word at a time, so a clean message costs a few instructions per 8 bytes.
  - tracing-subscriber made the same change for ANSI escapes (CVE-2025-58160).
- **Public `sakshi_spans_dropped_count` and `sakshi_aring_dropped_count`**, one-line aliases
  of the private counters.
- **`: bool` returns on `sakshi_is_err` / `sakshi_is_ok`.** Source-compatible; the minimum
  toolchain becomes cyrius 6.7.3.
- **Saturate an out-of-range error code or category at 0xFFFF instead of masking it.** Then
  `sakshi_err_new(0x10000, ERR_CAT_NONE)` can no longer pack to success. 2.6.1 documents
  the masking.
- **Closing a target that is not the active one leaves the active target alone.**
  `sakshi_output_file_close`, `sakshi_output_udp_close` and `sakshi_clear_emit_hook` today
  reset to stderr whatever is selected.
- **Decode a wrapped ring.**
  - Once the 4 KiB ring has wrapped, `sakshi_ring_read_raw` returns a window that starts
    mid-event. The decoder refuses it, or first decodes a NUL run as fabricated FATAL
    records.
  - Track the oldest whole event (a ring tail, advanced past the headers about to be
    overwritten), and start reads on it.
  - The atomic ring needs a CAS-advanced tail, or the limit documented.
- **Candidates for the same minor:**
  - A public timestamp accessor; vidya calls `_sk_now_ns`.
  - A per-thread re-entrancy guard for the hook target. 2.6.1's guard is one flag for the
    process, so it applies only until a program starts a thread. A per-thread one needs
    thread-local state, which sakshi does not have; the stdlib's TLS slots are in
    `lib/thread.cyr`, outside sakshi's two leaves.
  - Name the process in the chrome trace's metadata record. It says `sakshi` today.
  - Real pid/tid in chrome traces off Linux:
    - PE: `GetCurrentProcessId` / `GetCurrentThreadId` (testable under wine);
    - macOS: both Mach-O backends already route the Linux numbers sakshi uses (needs a Mac);
    - AGNOS: getpid #2;
    - cx: getpid.

## 2.8.0 — per-module log levels

Filtering is one global, `_sk_log_level`.

- Add a per-module override, `sakshi_set_module_level(mod, level)`, backed by a small
  `_sk_module_level[]` table.
- Add a module-aware log path that honours the override and falls back to the global. It
  must cover the six level fns, `sakshi_log_kv` and `sakshi_span_enter_at`, and through them
  what reaches the chrome trace.
- The consumer supplies `mod` as its own small int constant (e.g. `#define MOD_NET 3`):
  **explicit ids, no `__FILE__` / `#module`**. sakshi is the logger, so it provides the knob
  rather than waiting on an upstream feature.
- Composes with the compile-time `SAKSHI_LEVEL` elimination.

## Later 2.x — each waits for a consumer that needs it

- **Span fields and a span's target.** pravash's stand-in writer wanted both, as Rust's
  `tracing` spans carry them: fields (`sph::step{n=10}`) and a target (the span's module,
  which the hook cannot see). A fields block on enter, like `sakshi_log_kv`'s, would reach
  the hook and the trace alike. Detail:
  [`issues/archive/2026-11-11-no-chrome-trace-export.md`](issues/archive/2026-11-11-no-chrome-trace-export.md).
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

## Blocked on cyrius (upstream; not filed yet)

- **DCE roots every `&fn`, even one inside a dead fn.** sakshi works around it since 2.6.1
  by publishing the chrome writer as a closure, which DCE follows only from a live host.
- **DCE never removes static data.** The two 4 KiB rings ship in every binary that includes
  sakshi, whether or not a ring target is selected.
- **Zero-initialised statics are written into the file.** About 9 KB of sakshi's binary
  contribution is zero bytes.
- **Frame-trim drops the dead callee-saved restores but not the saves** (cyrius 6.7.18).
- **Constant `if` arms are not folded.** sakshi uses `#ifdef _SK_ANY_OFF` around the
  level-off mask since 2.6.1.
- **`-D NAME=VALUE` and a bare `-D SAKSHI_LEVEL` are silent.** The first defines a name
  containing `=`; the second reads as 0 in `#if`. Both are documented since 2.6.1. A warning
  would close it, or treating `NAME=VALUE` as `#define NAME VALUE`.
- **No acquire load.** `atomic_load` is a plain load. An `ldar`-based acquire load would
  close the one aarch64 timestamp that can be off at the instant the first calibration is
  published (see `_sk_clock_install`).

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
