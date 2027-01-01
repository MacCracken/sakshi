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
- **Tiny** — the witness should be invisible. Measured on x86_64 (cyrius 6.8.8, 2.7.5) with dead
  code left out, which is the default since cyrius 6.8.6 and `CYRIUS_DCE=1` before it: a
  program that includes sakshi and logs one line carries about 9.3 KB of sakshi code (6.0 KB in
  an optimized build, below) and 8.7 KB of static data, mostly the two 4 KiB rings, which take
  memory but no bytes in the file. Including sakshi without calling it costs 0.5 KB of code and
  0.3 KB of static data. The 2-3 KB the project started with remains the aspiration.

## Architecture

```
sakshi/
  src/
    lib.cyr         — public API, includes all modules (sakshi's own tests and programs)
    syscalls.cyr    — arch-dispatched syscall numbers (x86_64 / aarch64 / riscv64 / AGNOS / cx)
    clock.cyr       — cycle-counter timestamps (rdtsc / cntvct_el0 / rdtime), calibrated and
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

Every consumer includes the bundle:

```cyrius
include "lib/sakshi.cyr"
```

The cyrius stdlib folds it in as `lib/sakshi.cyr`, and a crate that pulls sakshi via
`[deps.sakshi]` (`modules = ["dist/sakshi.cyr"]`) gets it vendored to the same path. To
build against an unreleased sakshi checkout, point `[deps.sakshi]` at it with
`path = "../sakshi"` (keep `git` and `tag` for CI, then `cyrius deps --local`), and run
`cyrius distlib` in sakshi after editing `src/`. `include "src/lib.cyr"` is for sakshi's
own tests and programs: its module paths resolve only from this repo's root.

A raw include of the bundle also works on its own — `include "dist/sakshi.cyr"`
compiles with nothing included before it, because the bundle opens with a
compile-verified requires block (`include "lib/fnptr.cyr"`, `include "lib/atomic.cyr"`).

The optimized build is your program's own switch, and sakshi is optimized with it: build the
program with `cyrius build --release`, or put `release = true` under `[build]` in its manifest
(cyrius 6.8.8 and later; x86_64 Linux, Intel macOS and AGNOS).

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

# Clock setup now rather than in the first event (10-80 ms on x86 and riscv64), and which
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
include order. It is what every consumer includes (see Usage), and what cyrius
folds as `lib/sakshi.cyr`.

Regenerate it with `cyrius distlib`, and check it with `cyrius distlib --check`
(CI fails on a stale bundle). Never edit it by hand. distlib also writes
`dist/sakshi.deps`, the stdlib leaves the bundle needs — exactly the set its
compile-verify proves on every target, and the leaves its requires block includes.

Constraints the bundle carries (the same as `src/lib.cyr`):

- Single-threaded only, EXCEPT the `SK_OUT_ATOMIC_RING` target, which is
  multi-producer safe. A chrome trace also takes log events from any thread, on
  its own track, and may be closed or reopened while they log. A trace whose
  writers are still in flight when close's bounded wait ends is parked (left
  open, without its `]`) and finished by the next close or open; until then a
  new trace cannot start (`-16`). Its spans are single-threaded like every
  span. The clock's lazy setup is safe when threads' first events coincide, but
  call `sakshi_clock_init()` before starting threads.
- Text lines are at most 256 bytes; a longer one is cut and ends in `...` and a
  newline, never inside a UTF-8 sequence.
- The text targets (stderr, the file, `sakshi_ring_decode_event`) escape a
  message's and a span name's control bytes since 2.7.0: C0 bytes and DEL are
  written `\n`, `\r`, `\t` or `\xHH`, so a logged string cannot start a new
  line or forge a journald record (CWE-117). Every other byte is written as it
  is, a backslash included, so the escape is not reversible. The ring, atomic
  ring and UDP targets and the hook get the bytes as they are; the chrome trace
  escapes them as JSON.
- A span's name is borrowed, not copied: it must stay valid and unchanged until
  the matching exit, which reads it again.
- A subscriber hook runs inside the logging call. In a single-threaded program,
  events it raises itself are written to stderr, not handed back to it. Once
  the program has started a thread, every event goes to the hook as before
  2.6.1, so a hook that logs must guard itself.
- A chrome trace open across a `fork` is shared with the child. The child's
  records carry the parent's pid (read once, when the trace opens), and a close
  in the child writes the closing `]` while the parent's records still follow
  it. Close the trace before forking, or do not log to it from the child.
- The default target is fd 2. A process started with fd 2 closed hands fd 2 to
  the first file it opens, and its log lines then go into that file. As under
  libc, the runtime opens `/dev/null` on a closed fd 0-2 only when a set-id
  program starts (cyrius 6.7.22 and later, on Linux), not in an ordinary start.
  A program that can be started that way should open `/dev/null` onto a closed
  fd 0-2 before it opens anything, or select another target first.
- `sakshi_ring_read_raw` returns the ring's newest whole events (since 2.7.0),
  so `sakshi_ring_decode_event` takes the window from offset 0 to its end, even
  after the ring has wrapped. A `max_len` smaller than the events held leaves the
  oldest out. `sakshi_aring_read_raw` returns the atomic ring's last bytes:
  once it has wrapped, that window starts inside an event, and the decoder
  refuses it.
- UDP output is unencrypted and unauthenticated.
- Monotonic timestamps overflow i64 after ~292 years of uptime.
- Zero heap allocation.

## Compile-time levels

Two knobs compile log levels out entirely (the level's fn becomes `return 0;`):

- `#define SAKSHI_LEVEL <0..5>` before the sakshi include keeps that level and
  the more severe ones: FATAL=0, ERROR=1, WARN=2, INFO=3, DEBUG=4, TRACE=5. From
  the command line or the manifest, write the value after a space:
  `-D 'SAKSHI_LEVEL 3'`, or `[build] defines = ["SAKSHI_LEVEL 3"]`. The value
  must be a decimal literal. `#if` reads anything else as 0, silently: an enum
  name (`#define SAKSHI_LEVEL SK_DEBUG`), a bare `-D SAKSHI_LEVEL` or
  `[build] defines = ["SAKSHI_LEVEL"]` all leave only FATAL. `-D SAKSHI_LEVEL=3`
  defines a different name and leaves every level in; cyrius warns of it since
  6.7.22.
- `-D SAKSHI_DISABLE_<LEVEL>` (FATAL, ERROR, WARN, INFO, DEBUG, TRACE) drops one
  level whatever the threshold.

Both gate the six level fns and the level-gated spans, not `sakshi_log_kv`,
whose level is a run-time argument.

## Error Format

Packed i64: `[63:32 context] [31:16 category] [15:0 error code]`

- `sakshi_err_new(code, cat)` — context = 0
- `sakshi_err_with_ctx(code, cat, ctx)` — caller-defined 32-bit context (source hash, span ID)
- `sakshi_err_at_span(code, cat)` — context = current span depth

A code or category outside 0..0xFFFF, negative included, is stored as 0xFFFF
(since 2.7.0; before, each kept its low 16 bits, so 0x10000 with `ERR_CAT_NONE`
packed to 0, which `sakshi_is_ok` calls success). 0xFFFF is also a valid value, so
map a foreign code (a negative errno, say) into 0..0xFFFE first if you need it back
exactly. The context keeps its low 32 bits, read back unsigned. A context of
0x80000000 or more makes the packed value negative; test it with `sakshi_is_err` /
`sakshi_is_ok`, never a sign compare.

| Category | Value | Domain |
|----------|-------|--------|
| ERR_CAT_NONE | 0x0000 | No category |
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
