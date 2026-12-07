# `sakshi_span_enter` / `_exit` take no level and never test one, so a filtered-out debug span costs a clock read and an emit on every call — open

**Status:** ✅ **RESOLVED in sakshi 2.6.0** (cyrius 6.7.18), as proposed below: `sakshi_span_enter_at(level, name,
name_len)` and `sakshi_span_exit_at(level)`. A span whose level is filtered out returns before the clock read, at the
cost of a compare and a counter. Levels compiled out by `#define SAKSHI_LEVEL` or `-D SAKSHI_DISABLE_<LEVEL>` return at
once. The level-less pair keeps its meaning (always on). The stack stays balanced even if the level changes while a
span is open: each skipped enter is recorded per stack depth, and the exit consumes that record rather than testing
the level again. A refused enter on a full stack is recorded the same way, so its exit does not pop the span below it.
Measured (x86_64, cyrius 6.7.18, median of 5 interleaved runs): a filtered-out `_at` pair costs **13 ns**, against
**122 ns** for a level-less pair into the ring buffer on the same host; a filtered-out `sakshi_debug` is 7 ns. The repro
in `repros/` now runs both forms: the level-less pair still emits 20 events (by design), the `_at` pair none. See
CHANGELOG [2.6.0].
**Placement:** unpinned.
**Discovered:** 2026-11-11, by ushma's Rust → Cyrius port (M0 probe 8, `ushma/docs/development/port-parity.md` §3).
**Reporter:** ushma 2.0.0 port (`ushma/docs/development/ushma-port-plan.md` §8)
**Severity:** Low–Medium. Performance only, and only for libraries that instrument hot functions. Each such library
writes the same level-gated wrapper today.
**Affects:** sakshi 2.5.10, `sakshi_span_enter` (`lib/sakshi.cyr:2037`) and `sakshi_span_exit` (:2070).

## Summary

Rust libraries instrument their public functions with `#[tracing::instrument(level = "debug")]`. Under the default
INFO filter that costs almost nothing: Rust 1.4.0's `ideal_gas_volume` takes 3.7 ns with its debug span. sakshi's span
API has no level:
- `sakshi_span_enter` reads the clock, pushes the span stack and emits an ENTER event on every call, whatever
  `sakshi_set_level` says;
- `sakshi_span_exit` emits the EXIT.

Under the default output, that is a formatted line to stderr per span: an INFO-level program prints every span.

M0 probe 8 measured n·R·T/P (8.1 ns plain):

| Variant | ns per call |
|---|---|
| no span | 8.1 |
| `if (sakshi_get_level() >= SK_DEBUG)` around enter and exit, DEBUG filtered out | 9.7 |
| sakshi span into its ring buffer (`sakshi_output_buffer`, its cheapest output) | 192 |

So every port wraps the span calls in its own level test (ushma: `_us_span_enter` / `_us_span_exit`).

## Reproduction

`repros/2026-11-11-span-enter-has-no-level-check.cyr` sets the level to `SK_ERROR` and the output to the ring buffer,
then opens and closes 10 spans. It prints `events in the ring after 10 spans at level SK_ERROR: 20` and exits 1.

## Root cause

By design: the span functions predate a level parameter, and `_sk_emit_span` doesn't consult `_sk_log_level`.

## Proposed fix

Additive:
- `sakshi_span_enter_at(level, name, name_len)` and a matching `sakshi_span_exit_at(level)`. Each returns before the
  clock read when `level > _sk_log_level`, or when `level > SAKSHI_LEVEL` at compile time, which makes it free.
- Keep the stack balanced: an `_at` exit skips exactly what its `_at` enter skipped.
- The existing `sakshi_span_enter` / `_exit` keep their meaning, as level-less (always-on) spans.

## Consumer-side workaround

The level-gated wrapper above: about 1.6 ns when DEBUG is off.

## Also measured: rasayan (2026-11-16, sakshi 2.5.10)

rasayan's M0 probe 8 (`rasayan/docs/development/port-parity.md` §3) timed the same pair around Michaelis-Menten (Rust's
`michaelis_menten` is 1.45 ns), 10⁶ calls per variant on x86_64: a raw `sakshi_span_enter` / `_exit` costs **+204 ns**
with TRACE filtered out, the same as with it on; behind a level test first (`if (sakshi_get_level() >= SK_TRACE)`), +11
ns; a raw `sakshi_trace` event, which tests the level inside, +12 ns. rasayan 1.2.0 opens no span (31 `tracing`
events, no `span!`), so its port needs none and routes every event through a level-gated helper. A span API that
tested the level would let a library add spans without that helper, and the ask stands as filed.
