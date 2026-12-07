# No chrome://tracing (Trace Event JSON) export for spans

**Filed:** 2026-11-11 (from the pravash Rust → Cyrius port, cyrius 6.7.18, sakshi 2.5.10 as vendored in `lib/sakshi.cyr`)
**Severity:** Low (feature request). Nothing is wrong; a profiling output is missing.
**Status:** RESOLVED in sakshi **2.6.0** (cyrius 6.7.18). `sakshi_output_chrome_trace(path)` starts a Trace Event
JSON trace and `sakshi_output_chrome_trace_close()` writes its `]` and closes it. It is a sink **beside** the output
target, not a target, so pravash's `init()` (a level-filtered log) and `init_profiling(path)` work at the same time.
Spans are written as `B` / `E` records rather than `X`, so a trace cut short still shows the open spans. Log events that
pass the level are instants (`"ph":"i","s":"t"`, `"cat"` = the level), and `sakshi_log_kv`'s pair is the instant's
`"args"`. `ts` is microseconds to the nanosecond on sakshi's clock (the reference clock's timeline, so two processes'
traces line up). `pid` / `tid` are getpid / gettid on Linux (x86_64, aarch64) and 1 / 1 elsewhere. Names are
JSON-escaped and cut whole (never inside a UTF-8 sequence) past 400 bytes. Checked by `tests/tcyr/chrome_trace.tcyr`
(36 rows, on x86_64, aarch64, PE and cx) and by CI loading the file with Python's `json`. **Not carried:** span fields
and a span's target (pravash's M7 notes below). sakshi's spans have neither; that is a roadmap arc gated on a consumer
("Span fields and a span's target"). See CHANGELOG [2.6.0].
**Reporter:** pravash 2.0.0 port (conversion ledger L11; `pravash/docs/development/pravash-port-plan.md` §8).

## Summary

pravash 1.3.0's `logging` feature has two entry points. `init()` sets up a level-filtered log, which sakshi covers
(`sakshi_set_level`, the file, buffer, ring and UDP outputs). `init_profiling(path)` writes the solver's tracing spans
as **chrome://tracing JSON** (`tracing-chrome`), which opens in `chrome://tracing`, Perfetto or `inferno` as a flame
graph. sakshi 2.5.10 has spans (`sakshi_span_enter` / `sakshi_span_exit`, trace ids) and text outputs, but no output
in the Trace Event format.

pravash's spans are per solver stage (`sph::solver_step`, `sph::pcisph_iter`, `grid::pressure_solve_cg`, …), so a
trace shows where a step's time goes. That is how the Rust crate's performance work was done.

## Ask

A Trace Event output, for example `sakshi_output_chrome_trace(path)`:
- **Shape:** each `sakshi_span_enter` / `sakshi_span_exit` pair written as a complete event (`{"name":…,"ph":"X",
  "ts":…,"dur":…,"pid":…,"tid":…}`), or as `B` / `E` pairs, into one JSON array;
- **Timestamps:** µs from a monotonic clock;
- **Threads:** the thread id per event, so spans from worker threads land on their own tracks;
- **Close:** `sakshi_output_chrome_trace_close()`, which writes the closing `]` and flushes.

Until it exists, pravash ports `init_profiling` as a small writer of its own over sakshi's span hooks (a marked
stand-in, which it converts when this lands), or as a documented no-op if the hooks can't reach it. That is decided at
pravash's M7.

## Notes from the consumer (pravash M7 part b, 2026-11-12)

Decided: the stand-in is a writer of pravash's own (`pravash/src/logging.cyr`, its ledger L11). `logging_init_profiling`
opens `trace-<unix µs>.json` and installs a sakshi emit hook that writes tracing-chrome 0.7.2's shape: `[`, a
`thread_name` entry for the main thread, `B` / `E` entries for span enters and exits, `i` entries for events, `\n]` on
`PvFlushGuard_drop`. Two things the hook couldn't give it, which an exporter in sakshi would want too:
- **Span fields.** sakshi's span is a name only, so pravash renders the span as tracing's fmt layer does,
  `sph::step{n=10}`, and parses the fields back out of the name for the entry's `args`. A field list on
  `sakshi_span_enter` (like `sakshi_log_kv`'s fields block) would carry them structured.
- **A span's target.** The hook gets no category for a span (`category` is 0), so pravash keeps a side table of the
  target per span depth, recognised by the name pointer lying in its own slots.

The timestamps are the hook's `ts`, made relative to the first entry, since the trace's start isn't on sakshi's
clock. pravash's tracing is single-threaded, as sakshi's span stack is, so every entry is tid 1.
