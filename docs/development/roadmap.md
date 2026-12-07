# Sakshi Development Roadmap

> **Current: v2.6.0** (pin: cyrius 6.7.18 — current; the bundle uses `const`, so it needs cyrius ≥ 6.7.2). ⚠ Until 2.4.10 this repo was pinned to 6.5.0 with a developer `lib/` symlink into **6.4.49**, so it was tested and benchmarked against a language two minors behind the one it is folded into. For a stdlib repo that makes the results describe the wrong compiler; bump the pin as part of any change here, never as a follow-up. Linux x86_64 / aarch64 / AGNOS / macOS, **Windows PE** and (since 2.5.9) the **cx** bytecode target all build from one portable source — as of v2.2.10 the hot timestamp path (`_sk_now_ns`) has no `#ifdef CYRIUS_TARGET_WIN` branch — PE shares the calibrated-rdtsc path; the only Windows branch left in `src/clock.cyr` is the reference clock in `_sk_clock_now_ns_raw`, which calibrates and anchors the TSC (QueryPerformanceCounter since v2.5.4, `GetTickCount64` only as its fallback). The `build-windows` (wine), `build-aarch64` (qemu) and `build-cx` (cxvm, 2.5.9) CI lanes all run the smoke and assert output reaches stderr; `build-cx` also runs every test file on cxvm, and since 2.6.0 `build-aarch64` runs `clock_init.tcyr` under `qemu-x86_64-static -cpu qemu64`, an x86 CPU model with no invariant TSC. Compile-time log-level elimination (`#define SAKSHI_LEVEL <0..5>`) shipped. v2.3.0 adds the lock-free multi-producer `SK_OUT_ATOMIC_RING` target. v2.2.0 public API is stable.
>
> Shipped history lives in [`CHANGELOG.md`](../../CHANGELOG.md). This file tracks only what's ahead.

---

## Minor arcs — ahead

Feature arcs, **each a self-contained minor (`x.Y.0`), not a bundle.** Per-module
levels is the recommended next; the rest sequence by consumer pull.

### Per-module log levels — next up

Filtering today is a single global `_sk_log_level` (`trace.cyr:55`, checked in
`_sk_log` at `:70`). Add a per-module override: `sakshi_set_module_level(mod,
level)` backed by a small `_sk_module_level[]` table, and a module-aware log path
that honors the override and falls back to the global. The consumer supplies
`mod` as its own small int constant (e.g. `#define MOD_NET 3`) — **explicit ids,
no `__FILE__`/`#module`.** That is the design the retired blockers doc rejected
("a consumer-threaded `mod_id` … an API change we don't want") while waiting on an
upstream feature that may never ship; reversed here — sakshi is the logger, so it
provides the knob. Composes with the compile-time `SAKSHI_LEVEL` elimination.

### Error + log composition — `sakshi_log_err`

`error.cyr` (packed i64 errors) and `trace.cyr` (leveled logging) don't meet: no
single call logs a message *with* its decoded error. Add `sakshi_log_err(level,
msg, len, err)` that emits the message plus the unpacked code / category / context
(reusing the `sakshi_log_kv` field path). Additive; the two halves of sakshi's
remit finally compose.

### Multi-field logging — `sakshi_log_fields`

2.4.9 gave the emit hook a **fields block** (count-prefixed
`{key, key_len, val, val_len}` records) so a subscriber can recover structured
fields instead of a flattened string. `sakshi_log_kv` builds a one-record block;
the wire shape already carries N. What is missing is a public way to *pass* N:
a `sakshi_log_fields(level, msg, msg_len, fields)` entry, plus accessor fns so
consumers stop hand-parsing offsets with `load64`.

Deliberately deferred out of 2.4.9: new public symbols make it a **minor**, and
a minor needs the closeout pass. `sakshi_log_err` above wants the same path, so
the two should land together as one minor — **now `2.7.0`**. The same minor
gives the public predicates `: bool` returns (cyrius 6.7.3), which changes their
declared type, so it waits for that minor rather than a patch (W2 decision, 2026-10-08).
It promotes `_sk_spans_dropped_count` to public API too (a one-line alias). The
`2.6.0` slot went to the cyrius 6.7.18 pin and the four consumer issues filed
against 2.5.10 (level-gated spans, the chrome trace, the cut-line newline, the
invariant-TSC exit; see CHANGELOG). The `2.5.0` slot was
taken by the P(-1) hardening sweep (see CHANGELOG and
[`audit/2026-09-07-audit.md`](../audit/2026-09-07-audit.md)), which is what
P(-1) is for: harden the scaffold *before* the next feature arc, not after.

⚠ Also owed from the same report: `sakshi_log_kv` takes **exactly one pair**,
and its 256-byte scratch is fixed. 2.4.9 made the truncation *reported* rather
than silent; it did not make it go away.

### Neutralise control bytes on the text targets (CWE-117)

The stderr and file targets copy message bytes as they are, so a message holding
`\n[0] [ERROR] …` forges a log line. The chrome trace (2.6.0) escapes every
control byte; the text targets could render them as `\n`, `\x01` and so on. It
changes their output, so it is a minor, and it costs a byte test per message byte
on the hot path, to be measured first. Found by the
[2026-12-07 audit](../audit/2026-12-07-audit.md) (SK-2026-12-03).

### Span fields and a span's target — gated on a consumer driver

The chrome trace (2.6.0) writes a span's name only, because that is all a span
has. pravash's stand-in writer (its M7, before 2.6.0) wanted two more things, as
Rust's `tracing` spans carry them: **fields** (`sph::step{n=10}`, which it renders
into the name and parses back out for the record's `args`), and a **target** (a
span's module, which the emit hook cannot see: `category` is 0 for spans). A
fields block on enter, like `sakshi_log_kv`'s, would reach the hook and the trace
alike. It is new API on the span path, which the level-gated spans just made
cheap, so it waits for a consumer to need it rather than pravash's workaround.
Detail: [`issues/archive/2026-11-11-no-chrome-trace-export.md`](issues/archive/2026-11-11-no-chrome-trace-export.md).

### Rate-limit / sampling — gated on a consumer driver

Drop-repeated (suppress runs of identical events) and/or 1-in-K sampling for
high-volume trace paths. A real logger capability, but **no consumer needs it
yet** — scheduled only when one does, not built on spec.

### Env-driven log level — `sakshi_init_from_env` (deferred)

Read a level name (`trace`/`debug`/…/`off`) from an env var (`SAKSHI_LOG`) via
cyrius's cross-target `getenv` — not the Linux-only `/proc/self/environ` the
agnosys `log_init_from_env` original hand-parsed — and call `sakshi_set_level`.
**Deferred:** no consumer needs it (the agnosys→agnodrm fold dropped its only
caller, `audit`, into kavach).

---

## 3.0 — ecosystem coordination (no sakshi code change)

- **Error-enum namespace ownership: decided (Option B), and closed for sakshi in
  2.5.3.** sakshi, the base logger, keeps the canonical bare `ERR_*`, and downstream
  libs prefix theirs. The cyrlint gate shipped in cyrius 6.4.51
  (`lint_error_enum_namespace`, note-level for now), and the README now declares the
  ownership. **sakshi's own surface does not change.** One thing is left to watch,
  and it is not sakshi's work: the leaf-lib member renames (yukti, ai-hwaccel,
  sigil, bote). The cyrius fix for the gate's owner check, which noted sakshi's own
  `src/error.cyr` when it was linted by relative path, shipped in cyrius 6.6.8
  (struck in 2.5.8; `cyrius lint src/error.cyr` reports 0 warnings on 6.7.5).

  Detail:
  [`issues/archive/2026-06-23-err-timeout-enum-collision-namespace.md`](issues/archive/2026-06-23-err-timeout-enum-collision-namespace.md).

## Patch follow-ups

Struck in 2.5.8: the cyrius 6.6.12 note about the order of the qemu steps (the
install step already runs before the "Run under qemu" step), restoring
`CYRIUS_DCE=1` on `build-windows` (done), and the cyrius 6.6.17 note about the
redundant `-D SAKSHI_SMOKE` (dropped; the CI keeps its `CYRIUS_DCE=1` prefix
rather than `[build] dce = true`, which would also apply to `cyrius test`).

- **`build-cx` builds `cycc_cx` itself when the install has none.** cyrius
  6.7.9's x86_64-linux release tarball ships `cxvm` but not `cycc_cx` (a source
  install builds both), so the lane fetches the pinned tag's source and builds
  it with the installed `cycc` (2.5.9). Once a cyrius release tarball ships
  `cycc_cx`, the lane takes the install's and the fallback can go.
- **CI installs cyrius from `install.sh` on `main`, not from the pinned tag.**
  Every lane fetches `raw.githubusercontent.com/MacCracken/cyrius/main/scripts/install.sh`
  and passes the pin as `CYRIUS_VERSION`. So the toolchain is the pinned one,
  but the installer is whatever `main` holds that day. Fetch it from the pin's
  tag instead (`…/cyrius/<pin>/scripts/install.sh`). bayan and ganita do the
  same; noted by the W2 survey (2026-10-08).
- **UDP output on macOS may now be possible.** `sakshi_output_udp` refuses macOS
  because "the Mach-O ESYSXLAT table … has NO entry for `sendto`"
  (the note above `_sk_udp_fd` in `src/output.cyr`). cyrius 6.6.5 (`a7477256`)
  added Mach-O routes for `sendto` (44). Lifting the refusal needs a run on a real
  Mac of each kind (arm64 and Intel, e.g. cyrius's ecb and ach hosts), since there
  is no macOS CI lane. Until then the refusal stays; it is safe, only no longer
  necessary.
- **Confirm the Windows append fix, and the 2.5.4 clock, on real hardware.** 2.5.3
  verified the append under wine: a DCE-off PE built by 6.6.2 left 1 line after two
  sessions, and one built by 6.6.6 left 2. cyrius pins the flag decoding on real
  Windows through `tests/tcyr/crossos/open_flag_translation.tcyr`. 2.5.4 moved the
  PE reference clock to QueryPerformanceCounter, also verified only under wine
  (where QPC is the host's CLOCK_MONOTONIC). To close both, run the same two-session
  probe once on a real Windows host (e.g. cyrius's cass): the log must hold both lines, with the second
  timestamp later than the first by the real gap between the runs.
