# Sakshi

> **Sakshi** (Sanskrit: साक्षी — the witness) — Tracing, error handling, and structured logging for the Cyrius ecosystem.

In Advaita Vedanta, the *sakshi* is pure observer-consciousness — always present, never interfering, simply recording what is. That is what this crate does for every AGNOS binary.

## What It Does

- **Error codes** — Packed i64 error representation (code + category in a single integer). Zero-alloc error creation and propagation.
- **Tracing** — Structured log output with levels (fatal, error, warn, info, debug, trace). Fixed-buffer formatting. No heap allocation on the hot path.
- **Spans** — Function enter/exit tracking with timing. Nestable context for tracing call chains. Level-gated spans (`sakshi_span_enter_at(SK_DEBUG, …)`) cost a compare when their level is filtered out.
- **Output targets** — stderr, file, ring buffer, lock-free atomic ring, UDP, and a subscriber hook. Runtime-selectable via `sakshi_set_output`.
- **Chrome trace** — Spans and log events written as Trace Event JSON for chrome://tracing and Perfetto, beside whichever output target is selected (`sakshi_output_chrome_trace`).

## Design Principles

- **Zero allocation on the hot path** — fixed buffers, packed integers, no heap in the error/trace fast path
- **Cyrius-native** — first crate designed for Cyrius, not ported from Rust. No serde, no thiserror, no tracing crate abstractions
- **Foundational** — every AGNOS Cyrius project includes sakshi. It is the first dependency.
- **Tiny** — target compiled size: 2-3KB. The witness should be invisible.

## Architecture

```
sakshi/
  src/
    lib.cyr         — public API, includes all modules (internal consumers start here)
    syscalls.cyr    — arch-dispatched syscall numbers (x86_64 / aarch64 / AGNOS / cx)
    clock.cyr       — cycle-counter timestamps (rdtsc / cntvct_el0), calibrated and
                      anchored to the platform monotonic clock (cx, and x86 with no
                      invariant TSC, read that clock)
    error.cyr       — packed error codes, categories, context
    trace.cyr       — log levels, structured output, fixed buffers
    span.cyr        — enter/exit tracking, timing
    format.cyr      — timestamp, level, and message formatting; binary event header
    output.cyr      — stderr, file, ring, atomic ring, UDP, hook targets; chrome trace
  dist/
    sakshi.cyr      — generated single-file bundle (external consumers)
    sakshi.deps     — the stdlib leaves the bundle needs (fnptr, atomic)
```

## Usage

Sibling checkout (Cyrius stdlib, AGNOS crates):

```cyrius
include "sakshi/src/lib.cyr"
```

External consumers pulling via `[deps.sakshi]`:

```cyrius
include "lib/sakshi.cyr"   # resolved from the bundle at dist/sakshi.cyr
```

A raw include of the bundle also works on its own — `include "dist/sakshi.cyr"`
compiles with nothing included before it, because the bundle opens with a
compile-verified requires block (`include "lib/fnptr.cyr"`, `include "lib/atomic.cyr"`).

Then the API is the same:

```cyrius
# Errors — packed i64
var err = sakshi_err_new(ERR_NOT_FOUND, ERR_CAT_IO);
var code = sakshi_err_code(err);
var cat = sakshi_err_category(err);

# Tracing — zero-alloc
sakshi_info("service started", 15);
sakshi_error("bind failed", 11);
sakshi_debug("fd=", 3);

# Spans — timing
sakshi_span_enter("boot_init", 9);
# ... work ...
sakshi_span_exit();

# Level-gated spans: filtered out at the default INFO level, so no clock read
# and no event. Close with the same level.
fn parse_header(p) {
    sakshi_span_enter_at(SK_DEBUG, "parse_header", 12);
    defer { sakshi_span_exit_at(SK_DEBUG); }
    # ... work ...
}

# Clock setup now rather than in the first event (10-80 ms on x86), and which
# clock is in force: SK_CLOCK_COUNTER, or SK_CLOCK_REFERENCE on a host with no
# usable cycle counter.
var clock = sakshi_clock_init();

# Chrome trace: every span and log event also goes to trace.json
sakshi_output_chrome_trace("trace.json");
# ...
sakshi_output_chrome_trace_close();
```

## The dist bundle

`dist/sakshi.cyr` is the single-file equivalent of `src/lib.cyr`: the modules
listed under `[lib] modules` in `cyrius.cyml`, concatenated in `src/lib.cyr`'s
include order. Internal consumers (Cyrius stdlib, sibling AGNOS crates) should
prefer `include "src/lib.cyr"` against a sibling checkout; the bundle exists for
crates that pull sakshi via `[deps.sakshi] modules = [...]`, and it is what cyrius
folds as `lib/sakshi.cyr`.

Regenerate it with `cyrius distlib`, and check it with `cyrius distlib --check`
(CI fails on a stale bundle). Never edit it by hand. distlib also writes
`dist/sakshi.deps`, the stdlib leaves the bundle needs — exactly the set its
compile-verify proves on every target, and the leaves its requires block includes.

Constraints the bundle carries (the same as `src/lib.cyr`):

- Single-threaded only, EXCEPT the `SK_OUT_ATOMIC_RING` target, which is
  multi-producer safe. (A chrome trace takes log events from any thread on its
  own track; its spans are single-threaded like every span.)
- Text lines are at most 256 bytes; a longer one is cut and ends in `...`.
- UDP output is unencrypted and unauthenticated.
- Monotonic timestamps overflow i64 after ~292 years of uptime.
- Zero heap allocation.

## Error Format

Packed i64: `[63:32 context] [31:16 category] [15:0 error code]`

- `sakshi_err_new(code, cat)` — context = 0
- `sakshi_err_with_ctx(code, cat, ctx)` — caller-defined 32-bit context (source hash, span ID)
- `sakshi_err_at_span(code, cat)` — context = current span depth

| Category | Value | Domain |
|----------|-------|--------|
| ERR_CAT_SYSCALL | 0x0001 | Kernel syscall failures |
| ERR_CAT_IO | 0x0002 | File/network I/O |
| ERR_CAT_PARSE | 0x0003 | Config/data parsing |
| ERR_CAT_CONFIG | 0x0004 | Configuration errors |
| ERR_CAT_RUNTIME | 0x0005 | Runtime logic errors |
| ERR_CAT_ALLOC | 0x0006 | Memory allocation |
| ERR_CAT_NET | 0x0007 | Network protocol |
| ERR_CAT_AUTH | 0x0008 | Authentication/authorization |

| Code | Value |
|------|-------|
| ERR_OK | 0 |
| ERR_UNKNOWN | 1 |
| ERR_INVALID | 2 |
| ERR_NOT_FOUND | 3 |
| ERR_PERMISSION | 4 |
| ERR_TIMEOUT | 5 |
| ERR_OVERFLOW | 6 |
| ERR_BUSY | 7 |

### Who owns the bare `ERR_*` names

Cyrius enum members are flat globals: `enum ErrCode` does not namespace `ERR_TIMEOUT`.
If two libraries both define `ERR_TIMEOUT`, they collide by name, the last definition
wins, and `sakshi_err_new` then packs the other library's value into the code field.

sakshi is the base logger that every AGNOS Cyrius project includes, so **it owns the
unprefixed `ERR_*` set** above (codes and `ERR_CAT_*` categories). Every other library
prefixes its error-enum members with its own name, as `SANDHI_ERR_TIMEOUT` does. It
must never define a bare `ERR_*`. `cyrius lint` enforces this with its
`lint_error_enum_namespace` rule, added in cyrius 6.4.51. For now it only prints a note;
it becomes a warning once the ecosystem migration completes.

## License

GPL-3.0-only

## Project

Part of [AGNOS](https://agnosticos.org) — the AI-native operating system.
