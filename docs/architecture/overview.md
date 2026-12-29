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

Measured on x86_64 (cyrius 6.8.6, 2.7.4, dead code left out), against a program that does not include sakshi:

| | code | static data |
|---|---|---|
| included, never called | 0.7 KB | 0.3 KB |
| logging one line | 11.2 KB | 8.8 KB |
| logging one line with a chrome trace open | 16.2 KB | 9.0 KB |

These figures need cyrius 6.7.21 or later, whose DCE drops a global and an `&fn` that only dead code names. An older toolchain keeps both rings and the chrome writer (about 4 KB) in every program that includes sakshi.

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
