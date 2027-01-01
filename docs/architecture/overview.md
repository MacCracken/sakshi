# Sakshi Architecture

> The silent witness. Zero-alloc tracing, error handling, and structured logging for Cyrius.

## Module Map

```
sakshi
├── syscalls   — arch-dispatched syscall numbers (x86_64 / aarch64 / riscv64 / AGNOS / cx)
├── clock      — cycle-counter timestamps (rdtsc / cntvct_el0 / rdtime), calibrated and
│                anchored to the platform monotonic clock (comparable across processes);
│                AGNOS, cx and x86 without an invariant TSC read that clock directly
├── error      — packed i64 error codes (code + category + optional context)
├── trace      — log levels (fatal/error/warn/info/debug/trace), structured output
├── span       — enter/exit function tracking with timing; level-gated `_at` spans
├── format     — fixed-buffer text formatting + the 12-byte binary event header
└── output     — six targets: stderr, file, ring, atomic ring, UDP, subscriber hook;
                 and a chrome trace (Trace Event JSON) written beside the target
```

## Data Flow

```
Application code
  → sakshi_error() / sakshi_info() / sakshi_log_kv() / sakshi_span_enter()
    → _sk_emit() / _sk_emit_span()          — read the clock once
      │
      ├─ CHROME TRACE, when one is open — ALSO, before the target: one Trace Event
      │    JSON record (B / E for spans, an instant for a log event)
      │    → fncall5(_sk_chrome_writer, ts, level, name, name_len, kv)
      │
      └─ _sk_emit_ts()                      — the one target dispatcher (2.6.1)
           │
           ├─ BINARY targets — no text formatting at all, 12-byte header + raw bytes
           │    → ring buffer   (4KB circular, evicts whole oldest events, in-memory)
           │    → atomic ring   (4KB, lock-free multi-producer reservation writer)
           │    → UDP           (sendto; Linux only: unavailable on Windows PE,
           │                     macOS, AGNOS and cx)
           │
           ├─ HOOK target — the event is passed to the subscriber fn unformatted
           │    → fncall6(hook, ts, level, category, msg, msg_len, sixth)
           │    (an event the hook raises itself goes to the text branch: stderr)
           │
           └─ TEXT targets — _sk_fmt_span into a 256-byte buffer (a longer line is
                cut to 256 bytes ending in "...\n"), then _sk_write()
                  → stderr (default)
                  → file (append mode, close-on-exec, opened by sakshi_output_file)

sakshi_log_kv writes its own chrome record (with "args") and its own hook call
(with a fields block), then enters _sk_emit_ts with the composed text. Only the
text branch goes through the formatter, and _sk_write() dispatches between
stderr and file.
```

## Error Format

Packed i64: `[63:32 context] [31:16 category] [15:0 error code]`

Creation: `sakshi_err_new(code, category)` — single OR + shift, no heap.
Extraction: `sakshi_err_code(err)`, `sakshi_err_category(err)` — single AND + shift.

Matches the agnosys packed error pattern that benchmarks at 6ns (1.8x faster than Rust Result<T,E>).

## Trace Format

Fixed buffer output: `[timestamp] [LEVEL] message`

No heap. No serde. No format strings. Bulk copies into a 256-byte buffer. Since
2.7.0 a message's or span name's control bytes (C0 and DEL) are escaped as `\n`,
`\r`, `\t` or `\xHH`, so one event is one line (CWE-117). A word-at-a-time scan
finds them, and a message without any is still one bulk copy. The binary targets
and the hook keep the bytes as they are.

## Consumers

Every AGNOS Cyrius project. This is the first `include` in every crate.

Every consumer writes `include "lib/sakshi.cyr"`: the cyrius stdlib folds the generated `dist/sakshi.cyr` bundle in under that name, and `[deps.sakshi] modules = ["dist/sakshi.cyr"]` vendors it there. Building against an unreleased checkout is `[deps.sakshi] path = "../sakshi"` plus `cyrius distlib` in sakshi. `include "src/lib.cyr"` is for sakshi's own tests and programs; its module paths resolve only from this repo's root.

The pre-2.0 slim/full split is retired. The dead-code pass, which `cyrius build` runs by default since cyrius 6.8.6 and with `CYRIUS_DCE=1` before that, removes the API fns a program never calls (the setup fns and readers: `sakshi_output_buffer`, `sakshi_ring_*`, `sakshi_output_udp`, `sakshi_output_atomic_ring`, the chrome trace and its JSON writer, ...), not the targets it never selects: every program that logs or opens a span keeps the three binary writers and the 8 KiB of ring storage they name, because the dispatcher, which picks the target at run time, calls them by name. The rings take memory, not bytes in the file. The chrome writer is reached only through a pointer that `sakshi_output_chrome_trace` sets to `&_sk_chrome_write`, so a program that never opens a trace drops it.

Measured on x86_64 (cyrius 6.8.8, 2.7.5, dead code left out) with `size`, against a program that does not include sakshi. The optimized build is `cyrius build --release`, the program's own switch:

| | code | code, optimized | static data |
|---|---|---|---|
| included, never called | 0.5 KB | 0.5 KB | 0.3 KB |
| logging one line | 9.3 KB | 6.0 KB | 8.7 KB |
| logging one line with a chrome trace open | 13.9 KB | 9.6 KB | 8.7 KB |

2.7.4 on cyrius 6.8.6, measured the same way: 0.7, 11.3 and 16.5 KB of code.

These figures need cyrius 6.7.21 or later, whose DCE drops a global and an `&fn` that only dead code names. An older toolchain keeps both rings and the chrome writer (about 4 KB) in every program that includes sakshi.

## Speed

User instructions and time of one call, each row of `tests/bcyr/sakshi.bcyr` on x86_64 Linux (2.7.5):

| | 2.7.4, cyrius 6.8.6 | 2.7.5, cyrius 6.8.8 | 2.7.5, optimized |
|---|---|---|---|
| `err_new` | 68 · 3 ns | 47 · 2 ns | 35 · 2 ns |
| `err_with_ctx` | 81 · 3 ns | 54 · 3 ns | 39 · 3 ns |
| `err_unpack` | 126 · 6 ns | 92 · 6 ns | 56 · 6 ns |
| `timestamp` | 84 · 20 ns | 70 · 20 ns | 59 · 20 ns |
| `clock_now_ticks` | 45 · 9 ns | 39 · 9 ns | 33 · 9 ns |
| `trace_info` | 1,849 · 167 ns | 1,227 · 121 ns | 825 · 109 ns |
| `trace_filtered` | 54 · 3 ns | 39 · 3 ns | 29 · 3 ns |
| `span_cycle` | 4,018 · 339 ns | 2,686 · 257 ns | 1,772 · 221 ns |
| `span_at_filtered` | 142 · 6 ns | 101 · 5 ns | 62 · 5 ns |
| `span_at_cycle` | 4,093 · 358 ns | 2,749 · 260 ns | 1,802 · 223 ns |
| `hook_emit` | 239 · 16 ns | 180 · 12 ns | 151 · 10 ns |
| `log_kv_hook` | 241 · 14 ns | 190 · 11 ns | 137 · 10 ns |
| `log_kv_hook_wide` | 241 · 14 ns | 190 · 11 ns | 137 · 10 ns |
| `ring_write` | 511 · 26 ns | 312 · 13 ns | 198 · 9 ns |
| `aring_write` | 494 · 30 ns | 305 · 22 ns | 211 · 20 ns |
| `log_kv_ring` | 1,087 · 55 ns | 692 · 31 ns | 464 · 23 ns |
| `log_kv_ring_wide` | 1,415 · 72 ns | 859 · 39 ns | 534 · 25 ns |
| `span_cycle_ring` | 1,288 · 74 ns | 829 · 41 ns | 605 · 29 ns |
| `span_cycle_chrome` | 5,886 · 588 ns | 3,972 · 442 ns | 2,739 · 401 ns |
| `fmt_line` | 1,488 · 78 ns | 962 · 38 ns | 631 · 27 ns |
| `timestamp_reference` | 74 · 75 ns | 56 · 73 ns | 42 · 71 ns |

- The three builds ran in turns, pinned to one Zen 5 core: times are the median of 11 runs, on a machine that did other
  work too, so small differences in time say little. The instructions hold the call from the bench loop.
- The same run gives the same instructions to within one, but two kinds of row follow the digits they print. A span's
  line holds its duration: `span_cycle` and `span_at_cycle` move by up to about 20. A trace record holds the process and
  the thread id: `span_cycle_chrome` was counted with a pid of four digits, and with one of seven it is 6,473, 4,392 and
  3,011.
- The source is the same in all three columns. The plain column is what a program gets by moving its pin, the optimized
  one what it gets with `cyrius build --release`.
- Where a system call or `rdtsc` is most of the work (`trace_info`, `span_cycle`, the `timestamp` rows), fewer
  instructions save less time.
- Five functions hold `asm` on x86_64: the one that reads the counter, the two that ask CPUID and the two that turn ticks
  into ns. An optimized build leaves such a function as it is. Without `asm` a timestamp costs 9 instructions more in a
  plain build and 4 fewer in an optimized one, so the multiply keeps it.

## Architectures

Two files know the architecture: `src/syscalls.cyr` (numbers, `_sk_open`) and `src/clock.cyr` (the counter, its
frequency, the tick-to-ns multiply). Each choice is one `#ifdef .. #else` ladder, and its last `#else` is one of three:

- a refusal by name, where nothing general is right: `#assert 0 == 1, "<fn> has no arm for this architecture"`;
- portable code (the multiply);
- a comment that says why nothing is right there (CPUID, `CNTFRQ_EL0`).

So a new architecture stops the build at each place that needs an arm: the number table, `_sk_open`, `_sk_now_ticks`
and `_sk_clock_init`. `scripts/check.sh xcompile` builds the bundle for an architecture with no arm and checks the four
messages (2.7.3).

riscv64 Linux (2.7.3) needs cyrius 6.8.2 or later, the first release with the riscv64 compiler. Its counter, the time
CSR, runs at one constant rate, but no register says which, so sakshi measures it as it measures x86's: 24 MHz on an
Orange Pi RV2, 42 ns a tick.

## Design Constraints

- Zero heap allocation on error/trace hot path
- Compiled contribution: as small as DCE allows (measured above); 2-3 KB was the
  original target
- No external dependencies (this IS the foundation)
- Defaults (log level INFO, output stderr) are baked into `src/trace.cyr` and `src/output.cyr`. Override at runtime via `sakshi_set_level` / `sakshi_set_output` before the first emit.
