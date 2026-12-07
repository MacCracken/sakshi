# The first event on an x86 host without an invariant TSC exits the calling thread

**Filed:** 2026-12-06 (from vani 1.3.1, cyrius 6.7.18, sakshi 2.5.10 as vendored in `lib/sakshi.cyr`)
**Severity:** Medium. A logging call terminates the program with status 1, or once threads exist only the calling
thread, on QEMU TCG CPU models and on KVM guests without `+invtsc`. Nothing in the API says a log call can exit, and
every consumer that logs is exposed the moment it first logs.
**Status:** RESOLVED in sakshi **2.6.0** (cyrius 6.7.18), as proposed. (1) No invariant TSC now installs nothing and
falls back to the reference clock, the same path a failed calibration takes; no exit is left anywhere in sakshi
(`_sk_clock_panic` and `_SK_SYS_EXIT` are gone). (2) and (3): `sakshi_clock_init()` runs the clock setup once, at a
moment the caller chooses, and answers which clock is in force, `SK_CLOCK_COUNTER` (0) or `SK_CLOCK_REFERENCE` (1).
Later calls only answer, so it is also the query. vani can drop its calls to `_sk_cpuid_invariant_tsc` and
`_sk_clock_init` for it. This filing's repro under `qemu-x86_64 -cpu qemu64` now prints `after` and exits 0, and
`tests/tcyr/clock_init.tcyr` checks both branches: the counter natively, the reference clock under qemu64 (a CI step
in `build-aarch64`) and on cx. See CHANGELOG [2.6.0].
**Component:** `src/clock.cyr`: `_sk_clock_init` (line 319) calls `_sk_clock_panic` (line 123,
`syscall(_SK_SYS_EXIT, 1)`) at :346 when `_sk_cpuid_invariant_tsc` (line 102) answers 0. `_sk_now_ns` (line 466) runs
that init lazily, inside the first event. Separately, the 10 ms calibration window (up to 8 tries, so 10–80 ms) also
runs inside that first event, and there is no public way to run it earlier.
**sakshi's role:** the fix owner. The panic and the lazy init are sakshi's. A consumer can only work around them
through sakshi privates.
**Repos:** vani 1.3.1 (`src/error.cyr`, `vani_observability_enable`).

## Summary

The first event a program logs initialises sakshi's clock (`_sk_now_ns` → `_sk_clock_init`). On x86, not agnos, that
init reads CPUID 0x80000007 EDX bit 8. When the bit is clear, it writes a panic line to fd 2 and calls `exit(1)`:

```cyr
# src/clock.cyr:345-347, inside _sk_clock_init
    if (_sk_cpuid_invariant_tsc() == 0) {
        _sk_clock_panic("sakshi: clock_init: invariant TSC absent (CPUID 0x80000007 EDX bit 8 = 0)\n", 75);
    }
```

So `sakshi_error("…")`, `sakshi_warn`, `sakshi_info`, a span, or any event at all, ends the caller on such a host. The
call never returns. Because `_SK_SYS_EXIT` is `exit(2)`, not `exit_group(2)`, a threaded program loses only the
logging thread, and the process keeps running, or hangs, without it.

sakshi already degrades instead of panicking when calibration *fails*: `_sk_now_ns` falls back to the reference clock
(`_sk_clock_now_ns_raw`) when `_sk_tsc_scale == 0`. A missing invariant TSC takes the exit path instead.

On every other x86 host, the same first event pays the calibration: a 10 ms nanosleep window, retried up to 8 times.
For vani that event was typically an XRUN or disconnect report on the audio thread, the worst place to stall.

## Reproduction

```cyr
include "lib/syscalls.cyr"
include "lib/string.cyr"
include "lib/alloc.cyr"
include "lib/sakshi.cyr"
fn main() {
    alloc_init();
    sys_write(1, "before\n", 7);
    sakshi_error("first event", 11);
    sys_write(1, "after\n", 6);
    return 0;
}
var ec = main();
sys_exit(ec);
```

Built with cyrius 6.7.18 and run natively, then under a CPU model without an invariant TSC:

```
$ ./r.out
before
[399284556701930] [ERROR] first event
after
$ echo $?
0
$ qemu-x86_64 -cpu qemu64 ./r.out
before
sakshi: clock_init: invariant TSC absent (CPUID 0x80000007 EDX bit 8 = 0)
$ echo $?
1
```

"after" never prints: the log call ended the program.

## Root cause

`_sk_clock_init` treats a missing invariant TSC as fatal. Since 2.5.0 that is no longer necessary, because the
reference clock is already a working fallback for every other way calibration can fail. The init is also reachable
only lazily, from `_sk_now_ns`. `sakshi_clock_recalibrate` is public, but it clears `_sk_clock_init_done` and
recalibrates and re-anchors on every call, so it cannot serve as an idempotent "init now".

## Proposed fix

1. **Fall back, don't exit.** With no invariant TSC, leave `_sk_tsc_scale` at 0 and mark the init done, so
   `_sk_now_ns` uses `_sk_clock_now_ns_raw()`, as it already does when calibration fails. Timestamps on such hosts are
   then coarser, and the call always returns. If an exit is kept anywhere, make it `exit_group`.
2. **A public, idempotent init.** For example, `sakshi_clock_init(): i64` would run `_sk_clock_init` once and return
   0 when the TSC path is armed, or 1 when the reference-clock fallback is in force. A consumer could then pay the
   10–80 ms calibration at a moment it chooses, at startup or at an opt-in call, rather than inside its first event.
3. A public "is the clock usable / which clock is in force" query would let a consumer report the degradation.

## Consumer-side workaround

vani 1.3.1 (`src/error.cyr`, `vani_observability_enable`) calls the privates directly. Under `#ifdef CYRIUS_ARCH_X86`
/ `#ifndef CYRIUS_TARGET_AGNOS` it checks `_sk_cpuid_invariant_tsc()` and refuses with -1, leaving observability off,
when the bit is clear. Otherwise it calls `_sk_clock_init()` up front, so the calibration happens at the opt-in call
and not in vani's first error. Both names are sakshi privates: renaming either breaks vani's build at its next
cyrius pin move. A public API (fix 2) would let vani drop the coupling.
