# Sakshi Architecture

> The silent witness. Zero-alloc tracing, error handling, and structured logging for Cyrius.

## Module Map

```
sakshi
├── syscalls   — arch-dispatched syscall numbers (x86_64 / aarch64 / AGNOS / cx)
├── clock      — cycle-counter timestamps (rdtsc / cntvct_el0), calibrated and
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

The pre-2.0 slim/full split is retired. `CYRIUS_DCE=1` removes the API fns a program never calls (the setup fns and readers: `sakshi_output_buffer`, `sakshi_ring_*`, `sakshi_output_udp`, `sakshi_output_atomic_ring`, the chrome trace and its JSON writer, ...), not the targets it never selects: every program that logs or opens a span keeps the three binary writers (about 1.8 KB on x86_64), because the dispatcher calls them by name, and every program that includes sakshi carries the 8 KiB of ring storage, because DCE keeps every global. Since 2.6.1 the chrome writer is published as a closure rather than `&_sk_chrome_write`, which cyrius 6.7.18's DCE roots even inside a dead fn, so a program that never opens a trace drops it (about 4.7 KB of code). Measured on x86_64 (cyrius 6.7.18, 2.6.1): including sakshi without calling it costs 1.8 KB of code; logging one line, 12.2 KB of code and 9 KB of static data.

## Design Constraints

- Zero heap allocation on error/trace hot path
- Compiled contribution: as small as DCE allows (measured above); 2-3 KB was the
  original target
- No external dependencies (this IS the foundation)
- Defaults (log level INFO, output stderr) are baked into `src/trace.cyr` and `src/output.cyr`. Override at runtime via `sakshi_set_level` / `sakshi_set_output` before the first emit.
