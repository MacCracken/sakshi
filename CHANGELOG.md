# Changelog

All notable changes to Sakshi will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.7.5] - 2027-01-01

A patch release on cyrius 6.8.8, whose compiler can make an optimized build. `dist/sakshi.cyr` is 2.7.4's but for its
version line and two comments, so nothing a program does with sakshi changes. It runs faster: the bench program takes a
third fewer instructions than with 2.7.4 on its pin, and 55 % fewer as an optimized build.

### Changed

- **A program can have sakshi optimized** (x86_64 Linux, Intel macOS, AGNOS; cyrius 6.8.8). The switch is the program's
  own: `cyrius build --release`, or `release = true` under `[build]` in its manifest. Nothing in sakshi has to be set,
  and every line, record and event is the same.
- **What it gives.** User instructions and time of one call, for nine rows of `tests/bcyr/sakshi.bcyr`. All 21 are in
  `docs/architecture/overview.md`.

  | | 2.7.4, cyrius 6.8.6 | 2.7.5 | 2.7.5, optimized |
  |---|---|---|---|
  | `ring_write`, one event into the ring | 511 · 26 ns | 312 · 13 ns | 198 · 9 ns |
  | `log_kv_ring_wide`, a message with a pair into the ring | 1,415 · 72 ns | 859 · 39 ns | 534 · 25 ns |
  | `span_cycle_ring`, a span into the ring | 1,288 · 74 ns | 829 · 41 ns | 605 · 29 ns |
  | `fmt_line`, one text line, not written | 1,488 · 78 ns | 962 · 38 ns | 631 · 27 ns |
  | `trace_info`, the same, written to `/dev/null` | 1,849 · 167 ns | 1,227 · 121 ns | 825 · 109 ns |
  | `span_cycle_chrome`, a span with a chrome trace open | 5,886 · 588 ns | 3,972 · 442 ns | 2,739 · 401 ns |
  | `hook_emit`, one event to a hook | 239 · 16 ns | 180 · 12 ns | 151 · 10 ns |
  | `span_at_filtered`, a span below the level | 142 · 6 ns | 101 · 5 ns | 62 · 5 ns |
  | `timestamp` | 84 · 20 ns | 70 · 20 ns | 59 · 20 ns |

  The three builds ran in turns, pinned to one Zen 5 core: times are the median of 11 runs, on a machine that did other
  work too. The instructions hold the call from the bench loop. Each record of a chrome trace carries the process id:
  `span_cycle_chrome` was counted with a pid of four digits, and takes about 10 % more with one of seven. A timestamp
  stays at 20 ns because the time goes into `rdtsc`.
- **Smaller:** a program that logs one line carries 9.3 KB of sakshi's code, and 6.0 KB in an optimized build. It was
  11.3 KB with 2.7.4 on cyrius 6.8.6. The static data stays at 8.7 KB.
- **The cyrius pin is 6.8.8** (was 6.8.6). `cyrius.lock` has the same 23 rows, 10 of them with new hashes.
  `dist/sakshi.deps` is still `fnptr` and `atomic`, and the bundle's minimum toolchain is still 6.7.3.

### Tests

- **CI runs the tests and the fuzz harnesses in the optimized build too.** `scripts/check.sh optimized`, in the default
  run and a step of the build job. It is red when the switch changes nothing, as with cyrius 6.8.6, and so cannot pass by
  testing the plain build twice.
- Every test file passes plain on x86_64 and, under emulators, on aarch64, riscv64, Windows, cx and an x86 CPU with no
  invariant TSC. Optimized they pass on x86_64, with an invariant TSC and without.
- 1,000,000 random inputs through the line, number and JSON writers, both rings, the decoder, the tick-to-ns multiply and
  the error packing give the same bytes in 2.7.4, 2.7.5 and 2.7.5 optimized, on aarch64 and on riscv64.
- The optimized code for Intel macOS and AGNOS was compiled and not run. No hardware run was made for this release; the
  library code is 2.7.3's.

### Considered and not taken

- **The tick-to-ns multiply without its `asm`,** as riscv64 has it: 59 → 55 instructions for a timestamp in an optimized
  build, but 70 → 79 in a plain one.
- **The control-byte test as an `#inline` function** in place of two copies written out: 4 to 7 instructions more per 8
  bytes of text in an optimized build and 6 to 9 in a plain one, by how the function is written. The comment beside it
  said that cyrius does not inline; it inlines a function of this shape since 6.7.23.
- **`_SK_ANY_OFF` stays.** An `if` on a constant is still tested at run time, in the optimized build too.

## [2.7.4] - 2026-12-29

A patch release on cyrius 6.8.6. `dist/sakshi.cyr` is 2.7.3's but for its version line, so nothing a program does with
sakshi changes. CI now builds the tests for riscv64 and runs them.

### Changed

- **The cyrius pin is 6.8.6** (was 6.8.1). `cyrius.lock` has the same 23 rows, 17 of them with new hashes.
  `dist/sakshi.deps` is still `fnptr` and `atomic`, and the bundle's minimum toolchain is still 6.7.3.
- **`cyrius build` leaves out the API functions a program never calls without being asked**, from cyrius 6.8.6 on. With an
  older toolchain `CYRIUS_DCE=1` does it. Sizes on 6.8.6 are those of 6.8.1 to within 0.1 KB (README,
  `docs/architecture/overview.md`).
- **A cyrius release can build sakshi for riscv64 Linux** (`cyrius build --riscv64`). 2.7.3 had the code, but cyrius's
  releases have the compiler since 6.8.2 only.

### Tests

- **CI has a riscv64 lane.** `scripts/check.sh riscv64`, a step beside the aarch64 one, builds every `tests/tcyr` file for
  riscv64 and runs it under qemu-riscv64. All 12 pass, `sakshi.tcyr` with 453 rows, as on x86_64 and aarch64; fewer rows
  turn it red.
- It replaces a stand-in in `scripts/check.sh xcompile`, which compiled the riscv64 code with the x86_64 compiler, under
  x86_64's name, and ran nothing.
- qemu is not a board: its time CSR runs at about 2 GHz, a board's at 24 MHz. The hardware runs are 2.7.3's, whose library
  code this is. None was made for this release.

## [2.7.3] - 2026-12-23

A patch release on cyrius 6.8.1. sakshi builds for riscv64 Linux, and an architecture it does not know is refused by
name. No public or `_sk_*` name is added, removed or changed, and no program for x86_64, aarch64, Windows, macOS or
AGNOS changes by a byte.

### Fixed

- **An architecture sakshi does not know no longer falls through ten `#ifdef` ladders.** Each gave anything but x86_64
  and aarch64 nothing (cyrius issue `2026-12-23-five-folds-leave-a-third-architecture-out-of-38-ladders`).
  - **Before:** the build stopped at *undefined variable '_SK_SYS_WRITE'* in the output code. Behind that error the
    counter read 0, the clock set up nothing and the tick-to-ns multiply answered 0, all without a word.
  - **Now:** the number table, `_sk_open`, `_sk_now_ticks` and `_sk_clock_init` each stop the build with *<name> has no
    arm for this architecture*. The multiply has portable code as its last arm. The readers of x86's CPUID and
    aarch64's `CNTFRQ_EL0` still answer 0 elsewhere, and say why.
- **The tick-to-ns multiply is right on cx**, where it answered 0. No output changes there: cx has no counter, so nothing
  used the answer.

### Added

- **riscv64 Linux.** It needs cyrius's riscv64 compiler, which builds from cyrius's source since 6.8.1 and is in no
  release yet.
  - Every output target works, UDP and the chrome trace's pid and tid included.
  - Timestamps come from the time CSR (`rdtime`). It counts at one constant rate, but no register says which, so the
    first event measures it for 10 ms, as on x86; `sakshi_clock_init()` does it at startup.
  - On an Orange Pi RV2 the counter runs at 24 MHz, so timestamps move in steps of 42 ns. One costs 88 ns there; a
    `clock_gettime` call costs 386 ns (one million calls of each).

### Changed

- **The cyrius pin is 6.8.1** (was 6.8.0). `cyrius.lock` has 23 rows: `syscalls_riscv64_linux.cyr` is new.
  `dist/sakshi.deps` is still `fnptr` and `atomic`, and the bundle's minimum toolchain is still 6.7.3. The unmodified
  2.7.2 sources passed every gate and lane on 6.8.1 first.
- **The security scan reads `asm` by token, as the compiler does**, where a `;` is optional. It knew only x86's and
  aarch64's bytes, in hex, with a `;` between them and on one line. Now riscv64's `ecall` and the mnemonics (`ecall`,
  `svc`, `int 0x80`) count too, and so do bytes in decimal, without a `;` or over several lines. `src/` has none of them.
  `scripts/check.sh security` also tests the rule, on 30 such forms.

### Tests

- `tests/tcyr/tick_scale.tcyr` is new: 10 exact rows of the multiply, on every target. On 2.7.2 eight are red on cx.
- `tests/tcyr/syscall_consts.tcyr` pins riscv64's numbers, and `sakshi.tcyr` allows its counter 1 MHz, as aarch64's.
- `tests/tcyr/threads.tcyr` finishes a trace that its close left parked before it judges the file. A close waits a bounded
  time for the writers already in, and a busy machine can keep one off its CPU for longer: about one run in ten under
  qemu-aarch64 on four CPUs, with 2.7.2 as with this release. No code changed for it.
- **CI has no riscv64 lane yet**, because no cyrius release has the compiler. Until one does, `scripts/check.sh xcompile`
  compiles the riscv64 arms with the x86_64 compiler and checks their numbers. It also builds the bundle for an
  architecture with no arm and expects the four refusals. The roadmap has the lane.

### Verified on hardware

- **All 12 test files pass** on an Orange Pi RV2 (`sakshi.tcyr` 453 rows) and under qemu-riscv64, on a Raspberry Pi 4
  (453), Windows, and an Apple silicon and an Intel Mac (383 each).
- The programs of cyrius's 966 test files are byte-identical with 2.7.2's bundle and this one on x86_64 and aarch64
  Linux, Windows, both Macs and AGNOS. For riscv64, 615 of them compile (538 before); the others wait for parts of the
  compiler.

## [2.7.2] - 2026-12-22

A patch release on cyrius 6.8.0. No public name is added, removed or changed, and every line, record and event is
byte-identical to 2.7.1's.

### Fixed

- **A text line reads only the bytes it can show.** Since 2.7.0, `_sk_buf_write_text` looked for control bytes in the
  whole message, though a line on stderr or the file target holds at most 256 bytes (and one from
  `sakshi_ring_decode_event`, what the caller's buffer holds). So one line's cost grew with the message, and every page
  of it was read. The scan now stops at the room the line has left: every input byte takes at least one byte of output,
  so nothing past it can appear.
  - **Cost of one 256-byte line** (x86_64, cyrius 6.8.0, best of 5, on a shared machine):

    | message | 2.7.1 | 2.7.2 |
    |---|---|---|
    | 256 B | 120 ns | 120 ns |
    | 4 KiB | 952 ns | 110 ns |
    | 64 KiB | 14,056 ns | 120 ns |
    | 16 MiB | 3,618,388 ns | 119 ns |

  - **Same output.** 200,000 random lines (four kinds of message, lengths -2 to 509, caps 0 to 299, all three line shapes)
    from the old and the new writer compare equal.
  - Test: `tests/tcyr/text_line_bounded.tcyr` (13 rows on Linux, 5 elsewhere). On 2.7.1 it dies with SIGSEGV on a message
    whose next page is unreadable. It assumes no page size (arm64 kernels have 4, 16 or 64 KiB pages).
- **`tests/tcyr/sakshi.tcyr` passes on a Raspberry Pi and on real Windows.** Two rows held aarch64's timer to an x86
  counter's rate (over 500 MHz; the board's `CNTFRQ_EL0` is 54 MHz), and one opened `/dev/null`, which Windows calls
  `NUL`. qemu and wine passed all three. Test defects only; the row counts are unchanged.

### Changed

- **The cyrius pin is 6.8.0** (was 6.7.18). `cyrius.lock` has 22 rows: `alloc_scope.cyr` and `fatal.cyr` are new (both
  come with `alloc`), and 19 of the other 20 changed. `dist/sakshi.deps` is still `fnptr` and `atomic`, and the bundle's
  minimum toolchain is still 6.7.3. The unmodified 2.7.1 sources passed every gate and lane on 6.8.0 first.
- **The chrome trace's writer is published as `&_sk_chrome_write` again.** 2.6.1 made it a closure, because cyrius's DCE
  kept every fn whose address was taken, even inside a dead fn. cyrius 6.7.21 fixed that, so a program that opens no trace
  still drops the JSON writer. `scripts/check.sh smoke` now checks that it does.
  - On a toolchain older than 6.7.21, a `CYRIUS_DCE=1` build that opens no trace carries the writer again, about 4 KB.
    Nothing else differs there.
- **Size**, against a program that does not include sakshi (x86_64, `CYRIUS_DCE=1`, cyrius 6.8.0 for both columns):

  | | 2.7.1 | 2.7.2 |
  |---|---|---|
  | code, logging one line | 11,168 B | 11,240 B |
  | code, logging one line with a chrome trace open | 16,368 B | 16,256 B |
  | code, included but never called | 704 B | 704 B |
  | static data, logging one line | 8,753 B | 8,753 B |

  2.7.0's figures (15,227 B of code, 1,812 B when never called) were measured on cyrius 6.7.18; the drop from them is the
  compiler's.

- **CI:** the two emulator smoke steps no longer need variables only GitHub or the package-install step sets. The wine
  prefix is `build/wineprefix`, the one `scripts/check.sh win` uses, and the qemu step looks on `PATH` when `QEMU_AARCH64`
  is unset, as `check.sh` does.

### Documentation

- **`SAKSHI_LEVEL` can be set from the command line or the manifest:** `-D 'SAKSHI_LEVEL 3'`, or
  `[build] defines = ["SAKSHI_LEVEL 3"]`, with a space before the value. `src/trace.cyr` said that `-D` carries no value.
  `scripts/test.sh` now builds that spelling and checks which levels it leaves. A bare `-D SAKSHI_LEVEL` still leaves only
  FATAL, silently. `-D SAKSHI_LEVEL=3` still leaves every level in, and cyrius warns of it since 6.7.22.
- The README and `src/lib.cyr` say when the runtime reopens a closed fd 0-2: in a set-id start on Linux (cyrius 6.7.22),
  not in an ordinary one.
- `src/output.cyr` no longer says macOS UDP waits for a run on real Macs: 2.7.2 made that run (below).
- **Roadmap:** seven of the eight cyrius filings 2.6.1 made have shipped and are struck. Folding a constant `if` is the
  one left.

### Verified on hardware

- **Every test file passes** on a Raspberry Pi 4 (`sakshi.tcyr` 453 rows), Windows, and an Apple silicon and an Intel Mac
  (383 each).
- **Windows:** two sessions appending to one log leave both lines. Their timestamps are 1.04 s apart, for a run of about
  1 s, on a clock calibrated against QueryPerformanceCounter. wine was the only check of 2.5.3's append fix and 2.5.4's
  clock until now.
- **macOS:** a datagram sent through the stdlib's `sendto` arrives, on both Macs. sakshi still refuses UDP output there;
  the roadmap's 2.10.0 lifts that.

## [2.7.1] - 2026-12-12

### Fixed

- **The invariant-TSC probe trusts CPUID leaf 0x80000007 only where the CPU answers it.**
  `_sk_cpuid_invariant_tsc` read EDX bit 8 of leaf 0x80000007 without asking leaf 0x80000000 for the highest
  extended leaf. On a CPU, or a VM with an `xlevel` cap, that answers no leaf 0x80000007, the read returns another
  leaf's data, so the answer was a foreign bit: under `qemu-x86_64 -cpu max,vendor=GenuineIntel,level=1,
  xlevel=0x80000001` it answered 1, and the clock trusted a TSC that may not be invariant. `_sk_cpuid_max_ext`
  reads the highest extended leaf first, and the decision is the pure `_sk_invariant_tsc_rule(max_ext, edx)`: below
  0x80000007 the answer is 0, and the clock takes its non-invariant path. Found by cyrius 6.7.19's simd lane
  (cyrius `docs/development/issues/2026-12-11-sakshi-invariant-tsc-no-max-extended-leaf-check.md`).
  Test: `tests/tcyr/invariant_tsc_max_leaf.tcyr` (8 rows: the rule over raw CPUID words — a capped highest leaf,
  exactly 0x80000007, bit 8 clear, no extended leaves — and the live probe answering 0 or 1); the max-leaf check
  removed turns it red. `tests/tcyr/clock_init.tcyr` unchanged (14 / 14).

### Changed

- Nothing else. The public API, the Requires block and the pin (cyrius 6.7.18) are unchanged.

## [2.7.0] - 2026-12-07

### Security

See [`docs/audit/2026-12-07-2.7.0-audit.md`](docs/audit/2026-12-07-2.7.0-audit.md).

- **Fixed, MEDIUM: SK-2026-12-03, control bytes on the text targets (CWE-117, CWE-150).** stderr, the file target and
  `sakshi_ring_decode_event` copied a message's bytes, and a span name's, as they were. A logged string holding
  `\n[0] [FATAL] forged` wrote a second line. Under journald a NUL or LF ended the record, and a following `<N>` set
  the next record's priority (`<0>` is wall-broadcast). Every C0 byte (0x00-0x1F) and DEL is now written as `\n`,
  `\r`, `\t`, or `\xHH` (lowercase hex), so one event is one line.
  - **Unchanged:** every other byte, a backslash and UTF-8 included. So the escape is not reversible for a message
    that holds a backslash; its job is one record per line and no terminal control. The ring, atomic ring and UDP
    targets and the hook still get the bytes as they are, and the chrome trace has always escaped them as JSON.
  - **The cut.** An escape is written whole or not at all, and a cut line never ends in half of one (`\x1` or a
    lone `\`): the escape the cut would split is dotted out, as 2.6.1 dots out a split UTF-8 sequence. The line is
    still exactly its cap, ending in `...\n`.
  - **Tests.** Every byte value at every position of 7-, 8-, 13- and 16-byte messages, over 8 fillers. Every C0 byte
    and DEL through `_sk_fmt_line`, and the forged line. Messages mixing escapes and text, at every cap from 0 to
    259, through a message line, ENTER and EXIT. The ring keeping the raw bytes while its decoder escapes them. The
    file target read back. Each rule was shown to fail on a mutant: escaping off, and the half-escape fix off. The
    ring-decode fuzz harness gained a control-heavy message kind and the rule that no raw control byte comes before
    the final newline.
  - tracing-subscriber made the same change for ANSI escapes (CVE-2025-58160).
- **Fixed, LOW:**
  - SK-2026-12-19, out-of-range error fields (below);
  - the rest of SK-2026-08, the wrapped ring (below).
- **Documented, LOW:**
  - SK-2026-12-24: C1 controls and Unicode bidi / format characters still pass on the text targets. None can end a
    line or a record. Escaping them changes valid UTF-8 output, so it is on the roadmap.
  - SK-2026-12-25: the escape is not reversible, because a backslash is written as it is.

### Added

- **`sakshi_spans_dropped_count()` and `sakshi_aring_dropped_count()`.** The cumulative counts of spans refused by a
  full stack and of atomic-ring events dropped because a producer was lapped. They were the private
  `_sk_spans_dropped_count` / `_sk_aring_dropped_count`, kept private until a minor. No consumer outside sakshi
  called those, so they are renamed, not aliased. The tests read the public names.

### Changed — API

- **`sakshi_is_err` / `sakshi_is_ok` return `: bool`** (were `: i64` answering 1 / 0). A cyrius `bool` reads as the
  integer 0 or 1 everywhere, so an integer caller sees the same words, and `var b: bool = sakshi_is_ok(e)` now
  type-checks.
  - **The minimum toolchain becomes cyrius 6.7.3**, which introduced `bool`. It was 6.7.2 (`const`). The pin is
    6.7.18.

### Changed — what a correct program sees

- **Closing a target that is not the active one leaves the active target alone.** `sakshi_output_file_close`,
  `sakshi_output_udp_close` and `sakshi_clear_emit_hook` each selected stderr, whatever was active. A program that
  closed its log file while the ring or the atomic ring was active sent every later event to stderr. Each now reverts
  to stderr only when the target it closes is the active one. The fd or hook is still released either way.
- **An out-of-range error code or category saturates at 0xFFFF** (SK-2026-12-19, LOW, documented in 2.6.1).
  `sakshi_err_new` and `sakshi_err_with_ctx` kept each field's low 16 bits, so 0x10005 read back as `ERR_TIMEOUT`,
  and `sakshi_err_new(0x10000, ERR_CAT_NONE)` packed to 0, which `sakshi_is_ok` calls success. A code or category
  outside 0..0xFFFF, negative included, is now stored as 0xFFFF. Values in range pack exactly as before, and the
  context is still a masked 32-bit field.
  - **Migration:** a caller that packed a negative errno got its low 16 bits back (-2 as 0xFFFE) and now gets
    0xFFFF. Map it into 0..0xFFFE first, as the README advised. Of the 15 calls in the ecosystem, the one that packs
    a negated code (svara's `svara_log_err`) negates a negative code first, so it stays in range.
- **Control bytes in a message or span name are escaped on the text targets.** See Security.
- **A wrapped ring reads from its oldest whole event** (the rest of SK-2026-08, 2026-09-07 audit).
  - **Before:** once the 4 KiB ring had wrapped, `sakshi_ring_read_raw` returned its last 4096 bytes, which started
    inside an event. `sakshi_ring_decode_event` refused that window from offset 0, so a wrapped ring could not be
    decoded through the public API at all. A window that started in a run of NUL bytes of a logged message decoded
    as fabricated records first.
  - **Now:** the writer keeps a tail, the oldest whole event still held, and advances it past every event the next
    one overwrites, reading their headers while they are still intact. `sakshi_ring_read_raw` starts on that event and
    ends at the newest. A `max_len` smaller than the events held leaves the oldest out, and one below the newest
    event's size reads nothing; before, it returned the last `max_len` bytes, part of an event.
  - `sakshi_ring_len()` is the bytes of whole events held, which is what a full read returns. It answered 4096 once
    wrapped. `sakshi_ring_event_count()` still counts the events written since the last clear.
  - **Tests.** 500 events of 13 to 109 bytes, NUL runs included, wrapping many times. After every write, the read
    decodes whole from offset 0, ends at the newest event, and holds exactly the newest events that fit. Also: an
    evicted length that straddles the ring's end, and `max_len` below, at and above event sizes. Without the tail
    the suite fails 7 rows; with either byte of the straddling length read wrong, 3.
  - **The atomic ring keeps the old window.** A producer reserves its range before it writes the header, so a
    lock-free tail could read a header not yet written. Generation-stamped slots, the roadmap's atomic ring
    layout v2, are what close it, so its readers and the decoder document the limit instead.

### Changed — size

A program that logs one line, against one that does not include sakshi, on x86_64 with `CYRIUS_DCE=1` and cyrius
6.7.18:

| | 2.6.2 | 2.7.0 |
|---|---|---|
| sakshi's code, logging one line | 12,011 B | 15,227 B |
| sakshi's code, included but never called | 1,812 B | 1,812 B |
| static data | 9,288 B | 9,304 B |

The 3.2 KB is the escaping writer with its cut fix-up, and the ring's eviction. The dispatcher selects a target at
run time, so DCE keeps every target's writer in a program that logs, the ring's included. The 16 B of static data
came with `_sk_ring_tail`, the one new global (an i64). The DCE smoke is 42,216 B on x86_64
(38,104 in 2.6.2) and 38,544 B on AGNOS (34,432).

### Changed — CI

- **The run lanes' row floors rise to 2.7.0's counts:** `sakshi.tcyr` must run at least 453 rows on aarch64, 436 on
  qemu64, 383 on PE and 368 on cx (2.6.2 held them to 2.6.1's 371, 354, 309 and 294).

### Changed — performance

The escape costs a scan of every message and span name on the text path. On x86_64 with cyrius 6.7.18, the same
toolchain for both columns.

Bench, the median of 5 interleaved runs of each tree's `tests/bcyr/sakshi.bcyr`, at load 6-7. The rows not shown
are within 1 ns:

| | 2.6.2 | 2.7.0 |
|---|---|---|
| `trace_info` (stderr text line) | 621 ns | 623 ns |
| `fmt_line` (the line alone, a 9-byte message) | 113 ns | 137 ns |
| `span_cycle` | 1.254 us | 1.276 us |
| `span_at_cycle` | 1.268 us | 1.300 us |
| `ring_write` | 44 ns | 51 ns |
| `log_kv_ring` | 110 ns | 116 ns |
| `log_kv_ring_wide` | 137 ns | 141 ns |
| `span_cycle_ring` | 136 ns | 143 ns |
| `err_new` / `err_with_ctx` | 8 / 9 ns | 8 / 9 ns |

A logged line's cost is the `write` syscall, which hides the scan: `trace_info` moved by 2 ns. User-space
instructions and cycles per operation show it, from a `perf_event_open` harness (the median of 3 runs pinned to one
core, measured earlier the same day at load 31-37, which a counter does not notice):

| | 2.6.2 instr. | 2.7.0 instr. | 2.6.2 cycles | 2.7.0 cycles |
|---|---|---|---|---|
| `_sk_fmt_line`, 9-byte message | 1,750 | 2,086 | 727 | 890 |
| `_sk_fmt_line`, 64-byte message | 1,987 | 2,660 | 810 | 1,092 |
| `_sk_fmt_line`, 200-byte message | 2,599 | 4,275 | 1,035 | 1,694 |
| `_sk_fmt_line`, 64 bytes holding 3 control bytes | 1,987 | 5,072 | 703 | 2,153 |
| `trace_info` to /dev/null, 9-byte message | 2,211 | 2,548 | 1,251 | 1,450 |
| `trace_info` to /dev/null, 64-byte message | 2,448 | 3,122 | 1,318 | 1,680 |
| span enter + exit to /dev/null | 5,200 | 6,246 | 2,833 | 3,208 |
| `sakshi_err_new` | 39 | 59 | 17 | 21 |
| `sakshi_err_with_ctx` | 56 | 76 | 20 | 29 |
| ring write, 9-byte message, full ring | 529 | 627 | 250 | 300 |
| ring write, 200-byte message, full ring | 1,383 | 1,478 | 585 | 632 |
| `sakshi_ring_read_raw`, 4096 bytes | 18,734 | 18,462 | 6,829 | 7,124 |

- **The scan** tests 8 bytes at a time, with one formula that is exact per byte, so a clean word never drops to a byte
  loop. It costs about 59 instructions per word, measured as the difference between the 64- and 200-byte rows
  (17 words). cyrius compiles each operator to a push / pop sequence and does not inline, so the roadmap's "a few
  instructions per 8 bytes" was not reachable.
  - **How it got there.** A first version called a `hasless(w, 0x20) | haszero(w ^ 0x7F..7F)` function per word,
    about 92 instructions per word. Writing it out in the loop, with its constants in locals, made it about 71. The
    formula in place needs one operation fewer, about 59. On a 200-byte message: 5,109 → 4,572 → 4,275
    instructions.
- **A message with no control byte** is still one bulk copy, as in 2.6.2. The fix-up for a cut through an escape
  runs only when the line was cut and held an escape.
- **`sakshi_err_new` / `sakshi_err_with_ctx`** pay about 20 instructions for the two range checks.
- **Considered and not taken:** one word test shared by the loop and the tail word, which clamps its last load to
  the overlapping word. It saves 184 B of code, but its extra compare per word cost about 800 more instructions on
  a 200-byte message.
- **A ring write on a full ring** pays about 100 instructions to evict the event it overwrites. That is one
  `load16` of its length, or two `load8`s when the length straddles the ring's end. A first version copied the 2
  bytes out through `_sk_ring_get`, which cost 300.

### Verified

All on cyrius 6.7.18.

- **Gates.** `sh scripts/check.sh` passes all 13 default gates. The four run lanes pass:
  - `sakshi.tcyr`: 453 rows on x86_64 and aarch64 (qemu), 436 on x86_64 without an invariant TSC (qemu64), 383 on PE
    (wine), 368 on cx (cxvm);
  - every other unit on every lane;
  - AGNOS and both Mach-O targets compile every unit.
- **Mutation-checked.** Each new rule failed on a mutant built in a scratch copy:
  - escaping off;
  - the half-escape fix off;
  - the ring tail never advanced;
  - either byte of a straddling event length read wrong.
- **Clean build.** From a fresh copy of the tree, `cyrius deps` vendors `lib/` to the committed lock (20 verified) and
  `cyrius build` passes, with the lock unchanged. The smoke prints its three lines.
- **Downstream.** Eight repos ran their whole tcyr suites twice, at their committed HEAD in scratch copies: on cyrius
  6.7.18 as installed (sakshi 2.5.10), and on a copy of 6.7.18 whose `lib/sakshi.cyr` is this bundle (`CYRIUS_HOME`
  and `cyrius deps --relock` in the copy). A deliberately broken bundle failed to compile, which shows the copy is
  used.
  - The results match file for file: mabda 33 files, patra 3, sandhi 10, vani 4, yantra 17, yukti 2, ushma 17 (whose
    tests read the ring), jantu 55 (whose tests clear the hook).
  - Three files differed in one run (patra's main suite, sandhi's rpc and server). On reruns they varied the same way
    under 2.5.10. sandhi's `S2-12` backlog test is timing-sensitive.
  - **`lib/log.cyr`:** a probe of all its entry points prints the same lines and levels with either sakshi, except
    the escaped control byte.
  - No caller outside sakshi used the two renamed private counters. agnosai and jantu only ever select the hook, so
    `sakshi_clear_emit_hook` still returns them to stderr.
  - The private names on the roadmap's list are unchanged.
- **Version.** `VERSION` is 2.7.0, `cyrius.cyml` reads it (`${file:VERSION}`), `dist/sakshi.cyr` says v2.7.0, and
  this heading is dated. release.yml's checks pass against the tree: VERSION matches the tag, the heading is dated,
  and the notes are non-empty.
- **Bench baseline:** `build/bench.csv` (21 rows), and CI's bench artifact.

## [2.6.2] - 2026-12-07

### Changed — CI

- **The actions moved to their Node 24 majors:** `actions/checkout` v4 → v7, `actions/upload-artifact` v4 → v7,
  and in release.yml `actions/download-artifact` v4 → v8 and `softprops/action-gh-release` v2 → v3. The v4 / v2
  lines target Node 20, which GitHub's runners deprecate; every job of 2.6.1's CI and release runs carried that
  warning. No input the workflows pass changed meaning across these majors. download-artifact v8 now fails on a
  digest mismatch instead of warning.
- **Each third-party action is pinned to a full commit SHA**, with its release in a comment beside it: checkout
  v7.0.1, upload-artifact v7.0.2, download-artifact v8.0.2, action-gh-release v3.0.5. A tag can be moved after the
  fact and a SHA cannot. The cyrius installer was already fetched from the pinned cyrius tag (SK-2026-12-22). Each SHA
  was resolved from its release tag through the GitHub API, and is the same commit the floating major points to.
- **One composite action installs the toolchain** (`.github/actions/install-cyrius/action.yml`). The same step had
  been pasted into five jobs, four in ci.yml and one in release.yml, so a change to it had to be made five times. It
  runs the same commands.
- **Row floors on every run lane.** A test file fenced off a target prints `0 passed, 0 failed` and passes, and only
  cx held `sakshi.tcyr` to a minimum, at 2.6.0's 226 rows. So a fence that swallowed the suite on aarch64, PE or
  qemu64 would have passed there. `scripts/check.sh` now holds it to 2.6.1's counts on each lane: 371 (aarch64), 354
  (qemu64), 309 (PE), 294 (cx). The four lanes pass at exactly those counts, and a floor one above the count fails.
- A stale comment on the fuzz step said no harness had landed; `fuzz/` has held two since 2.6.1.

Not run on GitHub yet. The workflow files parse, every `uses:` is a full SHA or a local action that exists, and each
job checks out before it uses the local action. release.yml's changes run only on the next tag.

### Fixed — CHANGELOG history

Each git tag now has a section, checked tag by tag against `git tag`:
- Removed an empty `## [Unreleased]` heading that sat after 0.5.0, at the end of the file.
- 2.4.10 said "2.4.9 was committed but never tagged". 2.4.9 was tagged and released on 2026-08-09. Its notes stay
  folded into 2.4.10, which re-measured its benchmarks, and a 2.4.9 section points there.
- 2.2.10 was tagged with an undated heading, which the next bump stripped. A 2.2.10 section points to 2.2.11, which
  holds its notes.
- 0.8.1's notes had lost their heading and sat under 0.8.2. The heading is back.
- 2.3.2 and 0.8.2 were never tagged; their sections now say which release first shipped them (2.4.0, 0.9.0).
- 0.8.0, 0.7.0 and 0.5.0 are dated from their tags.

### Documentation

- **Roadmap:** reorganised after 2.6.1. 2.6.2 batches the patch-sized items (CI pinning and dedup, row floors on
  every run lane, two documented limits, the Windows and Mac hardware runs, and the cyrius / vani / yukti
  coordination). The old 2.7.0 is split in two: 2.7.0 is the output-changing hardening the 2.6.1 audit deferred,
  and `sakshi_log_err` / `sakshi_log_fields` move to 2.8.0. Per-module levels move to 2.9.0, and the chrome trace's
  off-Linux pid/tid, fork handling and macOS UDP to 2.10.0. The cyrius blockers now say which are filed upstream.
- **CONTRIBUTING:** the list of what `sh scripts/check.sh` runs was missing six of its thirteen gates, and the
  cross-target lanes.
- **README and `src/lib.cyr` constraints: two limits the 2.6.1 audit left unfixed** (its check 8), documented
  nowhere a consumer reads until now:
  - **fork with an open chrome trace.** The child's records carry the parent's pid, which is read once at open, and a
    close in the child writes `]` mid-file. Fixing it changes the trace's output, so it is on the roadmap for 2.10.0.
  - **A process started with fd 2 closed** hands fd 2 to its first open file, and the default target then logs into
    that file. libc reopens fds 0-2 for set-id programs; the cyrius runtime does not.
- **Filed upstream** (issue files only; no code in another repo changed). Each was reproduced on cyrius 6.7.18 and
  checked against the target repo's open and archived issues, roadmaps and CHANGELOG for an existing filing:
  - cyrius: DCE roots an `&fn` taken in a dead fn; DCE keeps a global only dead fns use; zero-initialised globals
    are written into the file; frame-trim keeps dead callee-saved saves; `-D NAME=VALUE` and a bare `-D NAME` are
    silent; no acquire load; the runtime does not reopen closed fds 0-2.
  - vani: replace its two sakshi privates with `sakshi_clock_init()`.
  - yukti: drop the clock guard that writes `_sk_clock_init_done`.

  The roadmap's "Blocked on cyrius" list names each issue file.
- **`scripts/check.sh`'s static-data budget** reads what binutils' `size` calls bss. The comment now says cyrius
  writes those bytes into the file, so the budget bounds file size too.

## [2.6.1] - 2026-12-07

Patch release: a P(-1) pass over all of sakshi, covering audit, hardening, optimisation and repairs. Nine reviewers
each took one lens. They filed 121 findings, and an adversarial verifier confirmed 85 of them. This release fixes the
patch-scope ones. The rest (new API, or a change to output a correct program sees) are on the roadmap, sorted by
release. No public function is added, removed or changes its signature. The output a correct single-threaded program
sees is byte-identical to 2.6.0's, with two exceptions:
- a line cut at the buffer's end no longer ends inside a UTF-8 sequence;
- a chrome trace now opens with a `process_name` metadata record, which is what makes it safe under threads.

### Security

See [`docs/audit/2026-12-07-2.6.1-audit.md`](docs/audit/2026-12-07-2.6.1-audit.md).

- **Fixed, MEDIUM:**
  - SK-2026-12-06: closing a chrome trace while other threads log could call address 0, or write records into a
    reused fd.
  - SK-2026-12-07: concurrent log events could leave the trace invalid JSON.
  - SK-2026-12-08: the log file, the trace and the UDP socket were inherited across `exec` (CWE-403).
  - SK-2026-12-09: on AGNOS the file target overwrote the previous run's log.
  - SK-2026-12-10: a hook that logs recursed until the stack overflowed.
  - SK-2026-12-11: threads' coinciding first events could leave the clock seconds ahead.
  - SK-2026-12-12: a signal during calibration installed a frequency off by up to 20%.
- **Fixed, LOW:** SK-2026-12-13 to -17 and -20 to -23. The last two are CI and the release workflow: the installer
  came from cyrius's `main` with a write token in reach, and no release since 2.0.0 had its checksums attached.
- **Documented:**
  - SK-2026-12-03 is re-rated MEDIUM. Under journald, a NUL or newline in a logged message, followed by `<N>`, forges a
    separate record at a chosen priority. Escaping control bytes changes the output, so it leads 2.7.0.
  - SK-2026-12-18: span names are borrowed until the exit.
  - SK-2026-12-19: error fields are masked, not clamped.

### Fixed — the chrome trace with threads

- **No record has to come first.** 2.6.0 wrote its first record without a `,` and numbered the records in the order
  their writers reached an atomic counter. But records reach the file in the order of their `write`s, so when a later
  one got there first, the file began `[\n,` and later held `}{`. That broke 3 to 7 of 200 traces opened under 4
  logging threads.
  - A trace now opens with a `process_name` metadata record (`"ph":"M"`, `"args":{"name":"sakshi"}`), written with the
    `[`. Every event record then starts with `,`.
  - The counter and any wait on another record are gone. A first version of this fix had event records wait, with a
    bound, for record 0. Under a SCHED_FIFO logger that wait inverted priority: up to 61 ms per log call. A signal
    handler that logs while its own thread held record 0 could livelock the program.
  - This is the release's one change to the trace's output. Viewers show the record as the process's label.
- **Close while threads log.**
  - Every emit site reads the writer pointer, and the hook pointer, once. 2.6.0 read it twice, so a close in between
    made the logging thread call address 0.
  - Writers count themselves in `_sk_chrome_busy`, and close waits for them, with a bound, before it writes `]` and
    closes the file.
  - **Parking.** If a writer is still in flight at the bound, the trace is left open and without its `]`, so the late
    record lands in its own file, never in whatever the kernel would hand the next open. The next close or open
    finishes it. Until then `sakshi_output_chrome_trace` returns -16 (EBUSY).
    - Before parking, the bound's expiry wrote `]` and closed the fd anyway. A higher-priority closer on the writer's
      CPU, or a writer stalled on a page fault, then sent records, message text included, into the next file opened.
  - 300,000 open/close cycles under 3 logging threads: no crash, nothing after `]`, nothing in a file opened right
    after a close, on x86_64 and aarch64.
- **A short write ends the trace.** Full disk or `RLIMIT_FSIZE`: the trace takes nothing more, and close adds no `]`
  after a cut record, so the file stays a prefix Perfetto opens. [2.6.0] said records "never tear". That holds
  between threads, not for a short write.
- **A byte that is not UTF-8 no longer breaks the file.** Names, args keys and values are checked against RFC 3629.
  Any other byte >= 0x80 is written as `�`, and a cut never falls inside a sequence. 300,000 random valid strings
  give byte-identical output to 2.6.0, and 30,000 random byte strings all parse as strict JSON.

### Fixed — other

- **A subscriber hook that logs no longer recurses**, in a single-threaded program. An event a hook raises itself,
  from a log call or a span in the subscriber, is written to stderr instead of being handed back to the hook. Before,
  the first event overflowed the stack.
  - The guard is one flag for the process, so it applies only until the program starts a thread (the stdlib's
    `_threads_active`).
  - After that, every thread's event goes to the hook as in 2.6.0, and a hook that logs must guard itself. A
    process-wide flag would otherwise turn another thread's event, raised while one thread is inside the hook, into a
    stderr line. agnosai calls the hook that way from worker threads.
- **The clock with threads.**
  - The lazy setup is claimed with `atomic_cas`, so it runs once even when several threads' first events coincide.
  - The calibration is published offset first, then the scale. Before, a reader between the two stores could get
    counter time since the counter's origin, which here was 11-14 s ahead, and a second setup racing the first kept
    that lead for good.
  - In 300 trials, no process ended up more than 1 s off the reference.
- **A calibration window cut short is measured again.** `nanosleep` returns `EINTR` when a handled signal arrives, and
  is never restarted after a handler. So one SIGALRM or SIGCHLD during the first event's 10 ms window calibrated the
  counter over microseconds. A window shorter than 5 ms is now measured again. With the signal landing inside the
  window, drift over 1 s is 13 ppm.
- **Close-on-exec.** The file target and the chrome trace open with `O_CLOEXEC`, and the UDP socket with
  `SOCK_CLOEXEC`. The per-target flags (`_SK_O_LOG`, `_SK_O_TRACE`) now live in `syscalls.cyr`. An exec'd child no
  longer holds a write fd on the log. `dup2` onto a chosen fd still works.
- **AGNOS appends.** No AGNOS backend honours `AO_APPEND`, so each restart overwrote the last run's log from byte 0.
  `_sk_open` now seeks to the end after an append-open, as `lib/io.cyr`'s `file_append_locked` does.
- **AGNOS `sakshi_clock_recalibrate` returns 0**, as on cx. It used to return a "1 Hz" sentinel, contradicting its
  doc and `sakshi_clock_init`'s `SK_CLOCK_REFERENCE`.
- **`sakshi_log_kv` clamps its level to `SK_FATAL..SK_TRACE`.**
  - A negative level passed every runtime filter. The binary targets keep one byte of it, so -1 was stored as
    sakshi's META record and 10 / 11 as span records.
  - Which events pass is unchanged.
  - Its loss count no longer goes down for a negative length.
- **`_sk_log` clamps the same way.** sakshi's own level fns no longer call it, but downstream code does: about 30
  files across the ecosystem.
- **`sakshi_ring_read_raw` / `sakshi_aring_read_raw` with a negative `max_len` return 0.** They read nothing, as
  before, but they returned the negative `max_len` itself as the byte count.
- **`sakshi_set_emit_hook(0)` returns -3** (no hook installed, events discarded), the code `sakshi_set_output` gives for
  the same state. The switch is still made.
- **The span stack reads its depth once per call.** The guards checked one read and indexed with another, so the
  concurrent misuse they exist for could still index outside the stack.
- **A cut text line no longer ends in half a UTF-8 sequence.** The `...` marker could leave a lead byte with no
  continuation, and strict decoders reject such a line: 196 of 351 cut lines of 2-, 3- and 4-byte scripts did. The
  partial sequence is now dotted out, and the line is still exactly the buffer's size. This is the one change to the
  text targets' output in this release.

### Fixed — releases since 2.0.0 shipped without their source archive and checksums

- **The bug.** release.yml uploaded the source tarball, `SHA256SUMS` and `/tmp/release-body.md` as one artifact.
  upload-artifact roots an artifact of several paths at their common ancestor, so the absolute `/tmp` path rooted it
  at `/`. The release job then found neither file at the workspace root, and action-gh-release, which does not fail on
  unmatched files by default, published without them.
- **The scope.** The GitHub releases API lists no assets on any of the 43 releases from 2.0.0 to 2.6.0. 0.8.1 to
  1.0.0 have theirs.
- **The fix.**
  - The notes file is no longer in the artifact; the release job extracts its own copy.
  - `fail_on_unmatched_files: true` makes a missing asset fail the release.
  - The CHANGELOG section is required: a tag whose heading is undated, or whose section is empty, is refused.
    Before, the release fell back to "No changelog entry for this release.", and the next `version-bump.sh` would
    strip an undated heading, as it did to 2.4.8's notes.

### Changed — performance

On x86_64, cyrius 6.7.18, the same toolchain for both columns.

Bench, the median of 5 interleaved runs of each tree's `tests/bcyr/sakshi.bcyr`:

| | 2.6.0 | 2.6.1 |
|---|---|---|
| `trace_info` (stderr text line) | 671 ns | 578 ns |
| `trace_filtered` | 8 ns | 6 ns |
| `span_cycle` | 1.308 us | 1.183 us |
| `span_at_cycle` | 1.307 us | 1.191 us |
| `ring_write` | 75 ns | 41 ns |
| `aring_write` | 78 ns | 48 ns |
| `log_kv_ring_wide` | 320 ns | 129 ns |
| `span_cycle_ring` | 133 ns | 126 ns |
| `log_kv_ring` | 94 ns | 106 ns |
| `log_kv_hook` | 28 ns | 31 ns |
| `hook_emit` | 30 ns | 31 ns |

`err_*`, `timestamp`, `clock_now_ticks` and `span_at_filtered` are within 1 ns. New rows: `span_cycle_chrome`
2.120 us, `fmt_line` 105 ns, and `timestamp_reference` 1.422 us (the reference clock read on every event, as on a host
with no invariant TSC).

Instructions per operation, counted with a perf_event harness, which a busy machine does not disturb:

| | 2.6.0 | 2.6.1 |
|---|---|---|
| `trace_filtered` | 59 | 32 |
| `trace_info` (stderr text line) | 3,914 | 2,210 |
| `span_cycle` (text) | 7,780 | 5,132 |
| `ring_write` | 1,297 | 557 |
| `aring_write` | 1,302 | 621 |
| `info_ring` | 1,302 | 740 |
| `log_kv_ring_wide` | 5,830 | 1,808 |
| `span_cycle_ring` | 1,933 | 1,547 |
| `decode_event` | 4,153 | 2,023 |
| `ring_read_raw` / `aring_read_raw` (4 KiB) | 163,910 | 18,730 |
| chrome span cycle | 30,277 | 14,414 |
| chrome log event | 22,767 | 8,283 |
| `span_at_filtered` | 200 | 179 |
| `hook_emit` | 284 | 291 |

- **The text path copies in bulk.**
  - `_sk_buf_write_string` makes one `_sk_memcpy` call instead of a byte loop.
  - `_sk_memcpy` finishes with one 4-, 2- and 1-byte step, not a byte loop.
  - Numbers are written right to left once and copied once. `_sk_fmt_int`, which shifted them to offset 0 and
    NUL-terminated them, is gone.
- **The ring and atomic-ring writers and readers** copy in at most two bulk copies across the wrap
  (`_sk_ring_put` / `_sk_ring_get`). Before, they copied one masked byte at a time and stored the global cursor after
  each one.
- **The six level fns test the level inline**, so a filtered call costs no extra frame. `_sk_log` stays, unchanged,
  for the downstream code that calls it.
- **The level-off mask test** is compiled only when a `SAKSHI_DISABLE_<LEVEL>` flag is set (`_SK_ANY_OFF`), because
  cyrius does not fold an `if` on a const.
- **The chrome writer copies a plain ASCII name whole.**
- The fixes cost a little where the copies gained nothing:
  - `hook_emit` 284 → 291 and `log_kv_hook` 264 → 309, from the re-entrancy guard (and, for log_kv, the level
    clamp): about 1-3 ns.
  - `log_kv_ring` 1,458 → 1,381 instructions but 94 → 106 ns. It logs a 2-byte message with a 1-byte key and value,
    where three bulk copies, with their calls, cost more than byte loops did.
  - Routing spans through the one dispatcher (Refactors below) costs about 130 instructions per span event, within
    the totals above.
- Considered and not taken: formatting digits with a multiply and shift in 8-digit groups instead of one `idiv` per
  digit. It is 2% fewer instructions but measured 10% slower on this host (a Zen 3, whose divider is fast): 255 against
  231 user cycles per 14-digit number, steady over 5 runs.

### Changed — size: the chrome trace's JSON writer drops out of programs that never open a trace

- **The cause.** cyrius 6.7.18's DCE roots every `&fn`, even one inside a dead fn, so `&_sk_chrome_write` kept the
  4 KiB writer in every binary.
- **The fix.** The writer is now published as a closure, which has no range of its own, so its call is followed only
  from a live `sakshi_output_chrome_trace`.
- Including sakshi without calling it now costs 1.8 KB of code, down from 7.6 KB.

Smoke, `CYRIUS_DCE=1`:

| Target | 2.6.0 | 2.6.1 |
|---|---|---|
| x86_64 | 42,112 B | 38,104 B |
| AGNOS | 42,520 B | 34,432 B |
| aarch64 | 144,400 B | 144,496 B |
| PE | 143,360 B | 145,408 B |
| cx | 62,211 B | 64,866 B |
| Mach-O x86_64 | 114,688 B | 118,784 B |
| Mach-O arm64 | 164,348 B | 164,348 B |

aarch64 and PE do not compact (DCE fills dead code with NOPs), so they show the new code without the saving.

### Changed — refactors (no output change)

- **One target dispatcher for logs and spans.** `_sk_emit_ts(ts, level, category, msg, msg_len, sixth)` replaces two
  copies of the target dispatch. `_sk_emit_span` is now a thin wrapper that writes the chrome record first, and the
  hook guard and the pointer reads exist once.
- **The ring decoder formats through `_sk_fmt_line`** instead of a third copy of it. `_sk_level_str` returns 1 for a
  level sakshi writes and 0 otherwise, so the decoder's level check and the formatter can no longer drift apart.
- **UDP** is compiled for `CYRIUS_TARGET_LINUX` only, replacing four nested `#ifndef`s. A new target gets the refusal,
  not Linux's numbers.
- **Removed** the unused `_SK_RING_MASK` and `_SK_ARING_MASK`, and the last reference to the exit syscall 2.6.0
  removed.

### Documentation

- **README:**
  - Every consumer includes `lib/sakshi.cyr`. The sibling-checkout `sakshi/src/lib.cyr` form never compiled outside
    this repo.
  - A "Compile-time levels" section, including the silent traps: an enum name, or a bare `-D SAKSHI_LEVEL`, reads
    as 0, and `-D SAKSHI_LEVEL=3` is ignored.
  - The measured size, replacing "2-3 KB".
  - New constraints: control bytes (CWE-117), borrowed span names, and hook events.
  - The masking of out-of-range error fields, and `ERR_CAT_NONE` in the categories table.
- **`src/lib.cyr`:** its Provides block lists all 51 public fns (the five 2.6.0 additions were missing). Its
  constraints now name the chrome trace's threads, the 256-byte line cut and zero heap.
- **Source comments:**
  - The hook's `category` is 0 on every event.
  - `sakshi_log_kv`'s return counts only the 256-byte scratch, and log_kv ignores the compile-time level knobs.
  - A negative runtime level drops `sakshi_fatal` too.
  - The cx contract since cyrius 6.7.14 (-38, not raw pass-through).
  - Darwin's clock route, and why non-Linux traces write pid/tid 1.
  - A wrapped ring's window starts mid-event.
  - Stale "step N" and "roadmap #N" tags removed.
- **CLAUDE.md:**
  - The buffer rule that produced the 2.5.10 defect is corrected. A local `var buf[N]` is N bytes; a bare top-level
    `var x[N]` is N slots.
  - The compiler name, the manifest name, the module map, the consumer include, the size target, and the version
    sources are also brought up to date.
- **CONTRIBUTING.md:** the pinned toolchain, `cyrius deps`, `scripts/test.sh`, `scripts/check.sh` and `distlib`. The
  stale `memory/` notes from before 2.0 are removed; they describe a `lib/` symlink and `sakshi_full.cyr` that no
  longer exist.
- **Roadmap** reorganised for 2.6.x → 2.7.0 → 2.8.0 → later 2.x → 3.0:
  - Completed items struck.
  - The audit's deferred findings placed by release.
  - The private names consumers call recorded as a constraint.
  - The upstream asks listed: two DCE limits, constant-if folding, `-D NAME=VALUE`, and an acquire load.
- **Correction to [2.6.0]:** it said `inferno` opens the chrome trace. inferno reads folded stacks; the trace opens in
  chrome://tracing and Perfetto.

### Tests and CI

- **`scripts/check.sh` (new):** CI's gates as one POSIX sh script. CI calls each gate by name, so a local
  `sh scripts/check.sh` runs the same commands.
  - Default run: deps, lint, fmt, doc, api, distlib, smoke, test, trace, fuzz, xcompile, security, provides.
  - Opt-in lanes: bench, aarch64, qemu64, win, cx.
- **Every lane now runs the whole test suite:**
  - `build-aarch64` runs every `tests/tcyr` file under qemu-aarch64, and every file again under
    `qemu-x86_64 -cpu qemu64`.
  - `build-windows` runs every file under wine. Until now both ran only the smoke, so a wrong aarch64 `gettid` or
    swapped PE QPC/QPF numbers passed every lane.
  - `build-cx` loops over the files by glob. It was a hardcoded list, which skipped a new file.
  - A unit fails on a non-zero exit, on a last line that is not `N passed, 0 failed`, or on a build that warns on
    sakshi's own sources.
- **Compile-only builds for AGNOS, Mach-O x86_64 and Mach-O arm64:** `syscall_consts.tcyr`'s `#assert` rows are built
  for each.
  - It gains `getpid` / `gettid` per Linux arch and AGNOS `lseek`.
  - A probe proves `--agnos` really selects the AGNOS block.
- **The security job can fail.**
  - Every `syscall()` must name an allowlisted `_SK_SYS_*` const, and every declared `_SK_SYS_*` must be on that list.
  - Process creation, `/etc/` paths and a syscall instruction in inline asm are refused.
  - `src/` may include only its modules plus `lib/atomic.cyr` and `lib/fnptr.cyr`.
  - Each rule was shown to fail on a mutant first.
- **New gates:**
  - **Static data:** the smoke's bss must stay within 16,384 B (11,744 B today), and `src/` may declare no bare
    top-level `var name[N]`. That shape is the 2.5.10 defect, which no gate noticed.
  - **API surface:** `docs/api.snapshot` records the 51 public fns with their arities. A removed, re-aritied or
    unrecorded fn fails.
  - **Provides:** `src/lib.cyr`'s Provides block must list exactly the `fn sakshi_*` definitions.
  - **Required files:** CLAUDE.md, CODE_OF_CONDUCT.md and the roadmap join the docs job's list.
  - **Fuzz:** runs `cyrius fuzz` plain and with `--poison` over every `*.fcyr`.
  - **Bench:** the output goes to a CSV artifact (`scripts/bench-csv.awk`), as a trend, never a gate.
- **Install and permissions:**
  - The cyrius installer is fetched from the pinned tag (`refs/tags/<pin>`), not `main`, and downloaded whole before
    it runs. An empty pin fails.
  - `build-cx`'s source-build fallback for `cycc_cx` is gone: the published 6.7.18 x86_64-linux tarball ships
    `cycc_cx` and `cxvm`, checked by listing it. These were the roadmap's two patch follow-ups.
  - Least privilege: every workflow reads by default, only the job that creates a release can write, and no checkout
    leaves its token in `.git/config`.

- **Tests.** `sakshi.tcyr` goes from 238 to 371 rows.
  - The cut line is valid UTF-8.
  - The hook re-entrancy guard is checked with the stderr lines read back.
  - The `sakshi_log_kv` and `_sk_log` level clamp, and `log_kv`'s loss count with negative lengths.
  - O_CLOEXEC on the file, the trace and the socket, read from `/proc/self/fdinfo`.
  - `set_emit_hook(0)`, `_sk_level_str`, the 5 ms window floor, and negative `max_len` reads.
  - A nothing-past-the-cap canary group: `_sk_fmt_line` / `_sk_fmt_span` at every cap 0-259, decode at every
    `dst_cap` 0-39, and the raw reads.
  - A UDP loopback group (Linux): a real receiver checks packet sizes, levels and the 256-byte clamp.
  - File-target and `set_output_fd` read-back on per-process paths.
  - Error masking pinned.
  - On an x86 host with no invariant TSC, the counter-clock rows give way to reference-clock rows: 10 rows used to
    fail under qemu64.
  - The clock-against-reference rows now bracket their windows, so a loaded host no longer fails them.
- **`chrome_trace.tcyr`** goes from 36 to 58 rows:
  - Invalid UTF-8 in names, B/E records and args.
  - `log_kv` levels in the trace, and the `ts` format.
  - Short writes forced with `RLIMIT_FSIZE`: both the cut case and the nothing-written case (x86_64).
  - It writes a per-process path. Only its last block keeps the fixed name CI's `json.load` reads.
- **New `consts.tcyr`:** an `#assert` for each of the 34 public constants and `_SK_BIN_HDR_SIZE`, so any change to an
  ABI value fails the build.
- **New `threads.tcyr`** (Linux; 16 rows), the first test with threads:
  - Four producers into the atomic ring, every event counted.
  - 200 traces with four threads logging from the moment they open.
  - Traces closed and reopened while threads log.
  - Threads whose first clock reads coincide.
  - On the 2.6.0 sources it crashes (SIGSEGV) in 5 of 5 runs. It passes pinned to 2 CPUs and to 1.
- **Fuzz harnesses (new `fuzz/`):**
  - `ring_decode.fcyr`: random headers, messages and caps through the ring and the decoder, with canaries.
  - `json_string.fcyr`: random bytes and budgets through `_sk_json_string`, checked for strict UTF-8 JSON and the
    budget.
  - Both pass plain, `--poison` and `--poison=ab`, with clock-independent output. On the 2.6.0 sources they fail at
    iterations 8 and 1.
- **Bench:** gains `timestamp_reference`, `fmt_line` and `span_cycle_chrome`. The existing row names are unchanged.
- **Proven to fail.** 36 rows of `sakshi.tcyr` and 16 of `chrome_trace.tcyr` fail on the 2.6.0 sources, so each one
  pins a fix. Each fuzz harness also catches its own set of injected faults:
  - `ring_decode` catches a newline at `buf + cap`, a write at `buf - 1`, a missing UTF-8 walk-back and a decode
    without its length guard.
  - `json_string` catches an output one byte past the budget, surrogates let through, a raw `"` and a missing
    end-of-input check.

### Verified

All on cyrius 6.7.18.

- **Gates.** `sh scripts/check.sh` passes all 13 default gates: deps, lint, fmt, doc, api, distlib, smoke, test, trace,
  fuzz, xcompile, security, provides.
- **Tests, rows per target:**

  | File | x86_64 | aarch64 (qemu) | PE (wine) | cx (cxvm) | x86_64 qemu64 |
  |---|---|---|---|---|---|
  | `sakshi.tcyr` | 371 | 371 | 309 | 294 | 354 |
  | `chrome_trace.tcyr` | 74 | 67 | 67 | 55 | 74 |
  | `threads.tcyr` | 18 | 18 | fenced | fenced | 18 |
  | `clock_init.tcyr` | 14 | 14 | 14 | 13 | 13 |
  | `level_gate`, `level_disable`, `consts`, `syscall_consts` | 10, 8, 3, 1 | same | same | same | same |

  `raw_include.tcyr` passes `--no-deps` on every lane, and AGNOS and both Mach-O targets compile every unit. The
  smoke prints its lines on x86_64, aarch64, PE and cx.
- **Byte-identical output.** A differential probe matches 2.6.0 byte for byte on x86_64, aarch64, PE and cx. It covers
  numbers, strings, ring and atomic-ring bytes across wraps, decode at every cap, text lines and `sakshi_log_kv`.
- **Race probes.** The audit's probes (first record, close against a reused fd, the null call, the clock's first
  events, the span stack under two threads) are clean on x86_64 and on aarch64 under qemu.
- **Clean build.** From a fresh copy of the tree, `cyrius deps` vendors `lib/` to the committed lock (20 verified) and
  `cyrius build` passes, with the lock unchanged.
- **Downstream.** The seven stdlib modules that include sakshi (`log`, `mabda`, `patra`, `sandhi`, `vani`, `yantra`,
  `yukti`) build and run against this `dist/sakshi.cyr` in place of 6.7.18's `lib/sakshi.cyr`.
  - The private names consumers call are unchanged: vani's `_sk_cpuid_invariant_tsc` / `_sk_clock_init`, yukti's
    `_sk_clock_init_done`, vidya's `_sk_now_ns`, `_sk_log`, `_sk_open`, `_sk_file_fd` and `_sk_emit_hook`.
- **Pre-release review.** A second adversarial review of this release's diff ran with three lenses (concurrency,
  bounds and equivalence, cross-target), each followed by a refuting verifier. It found the close-park, record-0 and
  hook-scope issues fixed above, and nothing else.
- **Version.** `VERSION` is 2.6.1, `cyrius.cyml` reads it (`${file:VERSION}`), and `dist/sakshi.cyr` says v2.6.1.

### Deferred

To 2.7.0, which adds public API or changes output:
- escaping control bytes on the text targets (CWE-117, MEDIUM);
- `sakshi_log_err` and `sakshi_log_fields`;
- saturating out-of-range error fields;
- leaving the active target alone when another one is closed;
- decoding a wrapped ring;
- a per-thread hook guard.

Later, or upstream: see [`docs/development/roadmap.md`](docs/development/roadmap.md).

## [2.6.0] - 2026-12-07

Minor release: the cyrius 6.7.18 pin, and the four issues sakshi 2.5.10's consumers filed. Two of them are fixes: a
log call could end the program, and a long line ran into the next record. Two are additions: level-gated spans and a
chrome://tracing export. Five public functions and two public constants are added, and none is removed or changes its
signature. One output changes: a text line longer than its buffer now ends in `...` and a newline.

### Security

See [`docs/audit/2026-12-07-audit.md`](docs/audit/2026-12-07-audit.md), the pre-release pass over everything 2.6.0
changes.

- **SK-2026-12-01 (MEDIUM), fixed:** a log call could end the program. See the first Fixed entry.
- **SK-2026-12-02 (LOW), fixed:** a line that filled its buffer merged with the next record. See the second Fixed entry.
- Documented, not changed: the text targets write newlines inside a message raw, so a message can forge a line
  (CWE-117; pre-existing, now on the roadmap); the trace path is opened with `O_TRUNC` (trusted, as the file target's
  is); a failed trace write drops its record unreported (as the file target does).

### Fixed — the first event on an x86 host without an invariant TSC exited the program (issue 2026-12-06-first-event-exits-without-invariant-tsc)

- **The bug.** sakshi sets its clock up lazily, inside the first event a program logs. On x86 that setup read CPUID
  0x80000007 EDX bit 8, and when the bit was clear it wrote `sakshi: clock_init: invariant TSC absent` to fd 2 and
  called `exit(1)`. So on QEMU TCG CPU models and KVM guests without `+invtsc`, the first `sakshi_error`, `_info` or
  span ended the caller. With threads, since it was `exit` and not `exit_group`, only the logging thread ended.
  Reported by vani 1.3.1, which called sakshi privates (`_sk_cpuid_invariant_tsc`, `_sk_clock_init`) to avoid it.
- **The fix.** Such a host installs no counter calibration and reads the reference clock on every event, the fallback
  a failed calibration has used since 2.5.0. Timestamps there are coarser and cost a syscall, and the call returns.
  `sakshi_clock_recalibrate` returns 0 there and changes nothing. `_sk_clock_panic` and `_SK_SYS_EXIT` are removed (both
  private): sakshi now issues no exit syscall anywhere.
- **Verified** under `qemu-x86_64 -cpu qemu64`: the issue's repro printed the panic line and exited 1 on 2.5.10; it now
  prints `after` and exits 0.

### Fixed — a line that filled its buffer lost its newline (issue 2026-11-09-log-line-loses-newline-at-256-bytes)

- **The bug.** The text formatters wrote the newline under the same `pos < cap` guard as the content. A message that
  filled the 256-byte buffer took the newline's byte, so the line was written without one and the next record ran onto
  it: two records became one line for `grep`, journald and every log shipper. With `[timestamp] [INFO] ` at about 26
  bytes, any message over about 230 bytes did it. Reported by hoosh 2.11.1, whose model-load line (an operator-chosen
  path) swallowed the reload confirmation after it.
- **The fix.** `_sk_fmt_end` (`src/format.cyr`) ends every text line. Content that leaves room gets its newline as
  before, so a line that fits is byte-identical to 2.5.10's. Content that reaches the end of the buffer is cut to
  exactly `cap` bytes ending in `...\n`, so the cut is marked and the next record starts its own line. All three sites
  use it: `_sk_fmt_line`, `_sk_fmt_span` (with and without the elapsed suffix) and `sakshi_ring_decode_event` (whose
  `dst_cap` is the caller's). The buffer stays 256 bytes.
- The issue's repro printed its four records as two lines; it now prints four.

### Added — level-gated spans: `sakshi_span_enter_at(level, name, name_len)`, `sakshi_span_exit_at(level)` (issue 2026-11-11-span-enter-has-no-level-check)

- The shape of Rust's `#[tracing::instrument(level = "debug")]`. A span whose level passes `sakshi_set_level` is
  pushed and emitted exactly as by `sakshi_span_enter`. One whose level is filtered out returns before the clock is
  read, at the cost of a compare and a counter. A level compiled out by `#define SAKSHI_LEVEL` or `-D
  SAKSHI_DISABLE_<LEVEL>` returns at once. `sakshi_span_enter` / `_exit` keep their meaning: always on.
- **The stack stays balanced if the level changes while a span is open.** Each skipped enter is counted against the
  current stack depth (`_sk_span_skipped`, 17 x 8 bytes), and `sakshi_span_exit_at` consumes that count before it pops
  anything, rather than testing the level again. Re-testing would pop the parent of a span skipped at INFO and exited
  at DEBUG, and would leak the slot of one pushed at DEBUG and exited at INFO. Popping a span clears the counts above
  it, so a skip left open by misuse cannot outlive its parent.
- **A full stack is recorded too.** A refused `sakshi_span_enter` leaves its exit to pop the span below it. A refused
  `_at` span is counted like a filtered one, so its exit pops nothing. It returns the same drop count.
- `trace.cyr` gains two private consts for this, `_SK_LEVEL_CEIL` (`SAKSHI_LEVEL` folded to a const; a `#define`'s
  value reaches `#if` but not an expression) and `_SK_LEVEL_OFF` (the `SAKSHI_DISABLE_<LEVEL>` flags as a bit mask).
- **Measured** (x86_64, cyrius 6.7.18, median of 5 interleaved runs): a filtered-out `_at` pair costs **13 ns**. A
  level-less pair into the ring buffer, what the ushma and rasayan ports measured at 192-204 ns on their hosts, costs
  122 ns on this one. A filtered-out `sakshi_debug` is 7 ns.

### Added — `sakshi_clock_init()`, `SK_CLOCK_COUNTER`, `SK_CLOCK_REFERENCE`

- Runs the clock setup now, once, rather than inside the first event, and answers which clock is in force:
  `SK_CLOCK_COUNTER` (0, the calibrated cycle counter) or `SK_CLOCK_REFERENCE` (1, the platform's monotonic clock read
  on every event). On x86 the setup is a 10 ms calibration window, retried up to 8 times (10-80 ms), which otherwise
  lands wherever the first event does. Later calls only answer, so it is also the query for "is this host degraded".
  It never recalibrates. AGNOS and cx answer `SK_CLOCK_REFERENCE`, by design. From the same issue: vani can drop its
  private calls for it.

### Added — chrome://tracing export: `sakshi_output_chrome_trace(path)`, `sakshi_output_chrome_trace_close()` (issue 2026-11-11-no-chrome-trace-export)

- Writes Trace Event JSON that chrome://tracing, Perfetto and `inferno` open. Asked for by pravash's port of Rust's
  `init_profiling` (tracing-chrome).
- **A sink beside the output target, not a target.** While a trace is open, every span is also written to it, and
  every log event that passes the level; the selected target keeps receiving everything it did. So a program can keep
  its log on stderr and profile into a file, as a tracing-chrome layer sits beside a fmt layer.
- Spans are `B` / `E` records, so a trace cut short still shows the open spans. Log events are instants
  (`"ph":"i","s":"t"`) with their level as `"cat"`, and `sakshi_log_kv`'s pair is the instant's `"args"`.
- `"ts"` is microseconds to the nanosecond, on sakshi's clock: the reference clock's timeline, so two processes'
  traces line up. `"pid"` / `"tid"` are getpid / gettid on Linux (x86_64 39 / 186, aarch64 172 / 178), and 1 / 1 on
  every other target.
- Names are JSON-escaped. A name over 400 bytes (an args key over 64, a value over 200) is cut and ends in `...`, and
  never inside a UTF-8 sequence. Each record is one `write` to a file opened `O_WRONLY | O_CREAT | O_TRUNC | O_APPEND`,
  so records never tear. Reopening closes the open trace first, with its `]`. A trace that is never closed still loads:
  the format lets the `]` be missing.
- Not carried: span fields and a span's target, which pravash's stand-in also wanted. sakshi's spans have neither; it
  is now a roadmap arc gated on a consumer.

### Changed — cyrius pin 6.7.9 → 6.7.18; `lib/` re-resolved

- `[package].cyrius` is `6.7.18`. `cyrius.lock` is regenerated from a fresh `rm -rf lib && cyrius deps`: still 20 rows,
  13 of them changed (`alloc`, `alloc_cx`, `alloc_windows`, `fmt`, `fnptr`, `vec`, `syscalls` and its six per-target
  files). A second fresh resolve writes the same lock, `cyrius deps --verify` passes, and every `lib/` file is
  byte-identical to the 6.7.18 install's. `cyrius distlib` writes the same two leaves (`fnptr`, `atomic`).
- cyrius 6.7.18 vendors 2.5.10's `dist/sakshi.cyr` byte for byte as `lib/sakshi.cyr`.
- **The pin alone** (2.5.10's sources built by both toolchains, `CYRIUS_DCE=1` smoke): x86_64 37,760 → 37,776 B,
  aarch64 144,072 → 144,096 B, PE 131,584 → 135,680 B, AGNOS 33,888 → 34,016 B. Bench, same source, one 6.7.9 run
  against the median of five on 6.7.18 (not interleaved, so approximate): `timestamp` 22 → 23 ns, `trace_info` 618 →
  645 ns, `span_cycle` 1.199 → 1.235 us, `ring_write` 69 → 71 ns, `aring_write` 73 → 75 ns, `log_kv_ring_wide` 284 →
  289 ns; the rest within 1 ns.

### Size and speed of the 2.6.0 code

On cyrius 6.7.18 throughout, so this is the code's effect alone. Smoke, `CYRIUS_DCE=1`:

| Target | 2.5.10 | 2.6.0 |
|---|---|---|
| x86_64 | 37,776 B | 42,112 B |
| aarch64 | 144,096 B | 144,400 B |
| PE | 135,680 B | 143,360 B |
| AGNOS | 34,016 B | 42,520 B |

⚠ Most of the x86_64 growth is the chrome trace's JSON writer (4,096 B), which a program that never opens a trace
still carries. The emit paths call it only through a pointer that `sakshi_output_chrome_trace` sets, but cyrius
6.7.18's DCE counts every address-taken fn as reachable, even one whose `&` sits in a dead fn. With that `&` removed
the smoke is 38,016 B. When DCE roots only the `&`s in live fns, the writer drops out with no change here. Static
data grows by 168 B (`_sk_span_skipped` and the trace's four words).

Bench (x86_64, median of 5 interleaved runs, 2.5.10 → 2.6.0): `span_at_filtered` 13 ns (new), `span_at_cycle` 1.262
us (new; `span_cycle` 1.235 → 1.251 us), `span_cycle_ring` 122 ns (new), `hook_emit` 26 → 28 ns and `log_kv_hook` 26 →
27 ns (the trace check, and `_sk_emit` now dispatching through `_sk_emit_ts`), `log_kv_ring` 82 → 87 ns,
`log_kv_ring_wide` 289 → 293 ns, `trace_info` 645 → 646 ns. `err_*`, `timestamp`, `trace_filtered`, `ring_write`
and `aring_write` unchanged.

### Tests and CI

- New: `tests/tcyr/clock_init.tcyr` (the counter branch natively, 14 rows; the reference-clock branch under
  `-cpu qemu64` and on cx, 13), `tests/tcyr/level_disable.tcyr` (8 rows; the first test built with a
  `SAKSHI_DISABLE_<LEVEL>` flag, covering `sakshi_debug` as well as spans) and `tests/tcyr/chrome_trace.tcyr` (36
  rows; writes a trace, reads it back, checks its records).
- `sakshi.tcyr` 161 → 238 rows (226 on cx): the cut-line newline, five level-gated span groups, and
  `sakshi_clock_init` in the clock groups. `level_gate.tcyr` 3 → 10: spans honour `SAKSHI_LEVEL=3`.
- The bench gains `span_at_filtered`, `span_at_cycle` and `span_cycle_ring`.
- CI: the build job loads the trace `chrome_trace.tcyr` leaves with Python's `json` and checks its names and args;
  `build-aarch64` runs `clock_init.tcyr` under qemu-x86_64 with `-cpu qemu64`; `build-cx` runs every test file on
  cxvm, with the `sakshi.tcyr` floor raised from 149 to 226 rows.
- CI: `build-aarch64` installs qemu on Ubuntu 26.04 again. `ubuntu-latest` moved to 26.04, where `qemu-user-static`
  is a virtual package apt will not pick a provider for ("has no installation candidate"), so the lane failed at its
  install step. It now tries `qemu-user-static`, falls back to `qemu-user-binfmt`, and runs each binary under whichever
  name the install laid out (`qemu-aarch64-static` or `qemu-aarch64`, likewise for x86_64).
- Mutation-checked in a scratch copy, one at a time. Reverting the newline guard fails 34 rows. Restoring the exit
  fails `clock_init.tcyr` under qemu64. Re-testing the level in `_exit_at` fails 6 rows, keeping stale skip counts 1,
  not recording a full-stack refusal 2. Ignoring the disable mask fails 3 rows of `level_disable.tcyr`. Dropping JSON
  escaping, the UTF-8 cut or the args fails 1, 2 and 2 rows of `chrome_trace.tcyr`.

### Verified

All on cyrius 6.7.18.

- **Gates.** `cyrius lint` reports no warnings on any file, `cyrius fmt --check` finds every file canonical,
  `cyrius doc --check` passes (the five new public functions are documented), and `cyrius distlib --check` passes.
- **Tests.** All seven test files pass on x86_64, under qemu-aarch64 and under wine (PE), and on cxvm (`raw_include`
  natively, as in CI). AGNOS and both Mach-O targets compile every unit and the smoke. The smoke prints its three lines
  on x86_64, aarch64 (qemu), PE (wine) and cx. A clean `rm -rf build && cyrius deps && cyrius build` passes and leaves
  the lock unchanged.
- **Downstream.** The seven stdlib modules that include sakshi (`log`, `mabda`, `patra`, `sandhi`, `vani`, `yantra`,
  `yukti`) build and run against this `dist/sakshi.cyr` in place of 6.7.18's `lib/sakshi.cyr`, and none crosses the
  large-static-data advisory. vani's private calls (`_sk_cpuid_invariant_tsc`, `_sk_clock_init`) still exist.
- **Version.** `VERSION` 2.6.0, `cyrius.cyml` reads it (`${file:VERSION}`), and `dist/sakshi.cyr` says v2.6.0.

### Moved

- The roadmap had planned `sakshi_log_err`, `sakshi_log_fields` and `: bool` predicates for 2.6.0. They move to 2.7.0,
  with `_sk_spans_dropped_count`'s promotion to public API.

## [2.5.10] - 2026-10-13

Fix release: sakshi's static data drops from 69,232 B to 9,088 B. No API or behaviour change.

### Fixed — four private buffers declared as slots, not bytes (cyrius issue 2026-10-12-sandhi-include-prints-large-static-advisory)

- **The bug.** A bare top-level `var x[N]` in cyrius is N 8-byte SLOTS, not N bytes. sakshi declared its two
  4 KiB event rings, the UDP `sockaddr_in` and the span stack that way. Every index masks with `& 0xFFF`, and
  every comment says "4KB", so each ring reserved 32,768 B to use 4,096. The span stack reserved 3,072 B for
  16 × 24 = 384, and the address reserved 128 B for 16. Every program that included sakshi carried 60,144 B
  it never touched. That was enough to put every `lib/sandhi.cyr` build (and so every `lib/yantra.cyr` build)
  over cyrius's 131,072 B large-static-data advisory.
- **The fix.** `_sk_ring_buf: u8[4096]`, `_sk_aring_buf: u8[4096]`, `_sk_udp_addr: u8[16]` and
  `_sk_span_stack: u8[384]` (`src/output.cyr`, `src/span.cyr`). Every access already stays inside the byte
  sizes, so nothing reads or writes differently.
- Measured with cyrius 6.7.11's `build/cycc`, `include "dist/sakshi.cyr"` plus a 131,072 B pad: 200,304 B →
  140,160 B of static data. The program logs the same line.

## [2.5.9] - 2026-10-11

Fix release: sakshi compiles and runs on cyrius's cx target (cyrius-x bytecode,
run by cxvm). Until now no program that included sakshi compiled for cx. No
public API change. Nothing changes on the native targets: their binaries are
byte-identical to 2.5.8's.

### Fixed — sakshi had no cx arm (cyrius issue 2026-10-11-sakshi-fold-has-no-cx-arm)

- **The bug.** The cx driver predefines `CYRIUS_TARGET_CX` and no
  `CYRIUS_ARCH_*`. sakshi's syscall numbers sat under `CYRIUS_TARGET_AGNOS`,
  `CYRIUS_ARCH_X86` and `CYRIUS_ARCH_AARCH64`, so on cx only
  `_SK_SYS_CLOCK_GETTIME` was defined. A two-line program that included
  `lib/sakshi.cyr` stopped with 10 "undefined variable" errors
  (`_SK_SYS_WRITE` x3, `_SK_SYS_CLOSE` x4, `_SK_SYS_EXIT`, `_SK_SYS_SOCKET`,
  `_SK_SYS_SENDTO`). That holds for the sakshi vendored in every cyrius from
  6.6.0 to 6.7.9, and for every fold that requires sakshi.
- **`src/syscalls.cyr` gains a `CYRIUS_TARGET_CX` arm** with the numbers the
  cxvm guest contract serves, x86_64-Linux numbered: `write` 1, `open` 2,
  `close` 3, `exit` 60. `clock_gettime` (228) was already defined on every
  target but AGNOS; cxvm serves it from the host's clock. `socket`, `sendto`
  and `nanosleep` are not defined for cx: cxvm passes those to the host raw,
  without translating their pointers.
- **`_sk_open` had no body on cx.** Its arms were AGNOS, x86 and aarch64, so on
  cx it returned no defined value, and `sakshi_output_file` would have taken
  that as its fd. It now calls `open`, which cxvm translates. Verified on
  cxvm: a file target receives the log line and the span's two lines.
- **`sakshi_output_udp` refuses on cx**, as on Windows, AGNOS and macOS. It
  returns -1 and the current target is kept. `sendto` would hand the host a
  guest offset for both the packet and the sockaddr. Neither `socket` nor
  `sendto` is compiled for cx.
- **The clock on cx.** The guest has no cycle counter and no nanosleep it can
  issue, so calibration installs nothing, and every timestamp reads the
  reference clock: `clock_gettime`, served by cxvm from the host's monotonic
  clock. This is the existing calibration-failure fallback, and
  `sakshi_clock_recalibrate` returns 0 on cx. The `cpuid` / `rdtsc` asm was
  already under `CYRIUS_ARCH_X86`. `src/clock.cyr` changes in comments only.
- Every other target guard in `src/` was checked. The only `CYRIUS_ARCH_*`
  code left is the counter asm in `src/clock.cyr`, which cx reaches only as
  the zero-counter path above.
- **Verified on cxvm** with cyrius 6.7.9's `cycc_cx` and `cxvm`: the issue's
  repro compiles and exits 0. The smoke prints its `[INFO]`, `[ENTER]` and
  `[EXIT]` lines to stderr and exits 0. `sakshi.tcyr` passes 149 of 149 there,
  and `syscall_consts.tcyr` 1 of 1.

### Unchanged on every native target

- Built with cyrius 6.7.9, the smoke, `syscall_consts.tcyr`, `level_gate.tcyr`
  and `raw_include.tcyr` are byte-identical to 2.5.8's on x86_64, aarch64,
  Windows PE, AGNOS, x86_64 Mach-O and arm64 Mach-O, with `CYRIUS_DCE` on and
  off: 48 binaries. 2.5.8's `sakshi.tcyr` built over the 2.5.9 sources is
  byte-identical on all six targets too (DCE on). The 2.5.9 `sakshi.tcyr` differs only
  because `anc_tol` moved (below).
- The full suite passes 161 of 161 on x86_64, under qemu-aarch64 and under
  wine. Smoke sizes on 6.7.9 (DCE): x86_64 97,904 B, aarch64 204,216 B,
  PE 191,488 B, agnos 94,032 B.
- Bench (x86_64, 6.7.9): `timestamp` 22 ns, `trace_info` 638 ns,
  `span_cycle` 1.23 us. The native code is unchanged, so these move only with
  the compiler.

### Changed — cyrius pin 6.7.5 → 6.7.9

- `[package].cyrius` is now `6.7.9`. `cyrius.lock` is regenerated: 20 rows,
  the same on two fresh `rm -rf lib && cyrius deps` runs, and
  `cyrius deps --verify` passes. `cyrius distlib` writes the same two sidecar
  leaves (`fnptr`, `atomic`).

### Tests and CI

- `tests/tcyr/syscall_consts.tcyr` gains a cx block: an `#assert` for each of
  the four cx numbers.
- `tests/tcyr/sakshi.tcyr` fences its three cycle-counter groups off cx
  (`#ifndef CYRIUS_TARGET_CX`) and adds two cx-only groups: the clock reads
  the reference clock (8 rows) and UDP refuses (3 rows). `anc_tol` moved above
  the fence, because the calibration-failure group uses it on every target.
  Natively it still runs 161 rows.
- **New CI lane, `build-cx`.** It builds with `cycc_cx` and runs on `cxvm`:
  the smoke (asserting its three stderr lines), the issue's repro over
  `dist/sakshi.cyr`, `syscall_consts.tcyr`, and `sakshi.tcyr` with a 149-row
  floor. cyrius 6.7.9's x86_64-linux release tarball ships `cxvm` but not
  `cycc_cx`. When the install has none, the lane builds it from the pinned
  tag's source with the installed `cycc`; for 6.7.9 that is byte-identical to
  the `cycc_cx` a source install lays out.
- Mutation-checked in a scratch copy. Dropping the cx UDP refusal fails the
  cx build by name (`_SK_SYS_SOCKET`). A wrong cx `open` number fails the
  `#assert` in `syscall_consts.tcyr`. Dropping `_sk_open`'s cx arm fails the
  `open /dev/null` row of `sakshi.tcyr` on cxvm.

## [2.5.8] - 2026-10-08

Toolchain release for the cyrius 6.7.5 fold wave (W2). sakshi's syscall numbers
become `const`, which the new pin allows. No public API changes. On Windows,
`sakshi_output_udp` now returns -1 instead of -38. It still refuses, as before.

### Changed — cyrius pin 6.6.18 → 6.7.5; `cyrius.lock` committed

- `[package].cyrius` is now `6.7.5`. The full suite, the DCE smoke on x86_64,
  aarch64 (qemu) and PE (wine), lint, fmt, doc coverage and the bench all pass
  on it. Since `const` needs cyrius 6.7.2, the bundle now needs 6.7.2 or later.
- **`cyrius.lock` is committed**, as in the other folds. It was untracked
  before. A fresh `rm -rf lib && cyrius deps` writes the same 20 rows on every
  run. CI's build job runs `cyrius deps --verify` and fails on an uncommitted or
  rewritten lock. `cyrius deps` itself already exits 1 on a hash mismatch.

### Changed — the syscall numbers are `const`

- **The 16 `_SK_SYS_*` and `_SK_AT_FDCWD` in `src/syscalls.cyr` are `const`.**
  Before, they were `var` slots. A const has no storage: each use folds to its
  value, exactly as a literal does. Two cyrius reroutes match the syscall
  number at compile time: the Windows IAT reroutes and the macOS `__got`
  reroutes. Until now they never saw sakshi's var numbers. A var number reached
  Windows only through cyrius's run-time PE dispatch, and reached aarch64 and
  macOS through the run-time ESYSXLAT renumbering. Smoke sizes:

  | Target | 2.5.7 | 2.5.8 |
  |---|---|---|
  | PE | 199,680 B | 192,000 B |
  | x86_64 | 167,568 B | 167,520 B |
  | aarch64 | 204,272 B | 204,216 B |
  | agnos | 180,064 B | 180,032 B |
  | Mach-O | unchanged (padded) | unchanged (padded) |

  The PE figure also includes the UDP change below.
- **`clock.cyr`'s bare syscall literals are named** in `src/syscalls.cyr`, each
  under its target's guard:

  | Name | Number | Target |
  |---|---|---|
  | `_SK_SYS_CLOCK_GETTIME` | 228 | every target but agnos |
  | `_SK_SYS_NANOSLEEP` | 35 | x86 |
  | `_SK_SYS_UPTIME_US` | 95 | agnos |
  | `_SK_SYS_UPTIME_MS` | 40 | agnos |
  | `_SK_SYS_QPC` | `0xF038` | Windows |
  | `_SK_SYS_QPF` | `0xF039` | Windows |

  They had to be literals while a named number meant a `var`. The comments that
  said "MUST be a literal" now say the number must fold: a literal or a const.
- **New test: `tests/tcyr/syscall_consts.tcyr`.** It `#assert`s every number,
  per target. `#assert` takes only a const expression, so turning any of these
  back into a `var` stops the test compiling. Against the 2.5.7 sources it
  fails with *"'_SK_SYS_WRITE' is a variable - a const context takes only
  constants"*. It builds and runs for x86_64, aarch64 (qemu) and PE (wine), and
  builds for agnos. The 2.5.8 smoke also runs on real arm64 macOS and Intel
  macOS.

### Changed — `sakshi_output_udp` refuses on Windows at compile time

- PE has no reroute for `socket` (41) or `sendto` (44). That is unchanged.
- With const numbers the compiler sees two unrouted literals, and it warned at
  both call sites. So the PE build now refuses up front, as AGNOS and macOS do:
  it returns -1, and neither call is compiled for PE.
- The 2.5.7 PE build refused at run time instead. Under wine it returned -38
  (-ENOSYS) from cyrius's dispatch, where 2.5.8 returns -1. Both are negative,
  and in both cases the output target stays where it was.

### Changed — CI

- **`build-windows` builds with `CYRIUS_DCE=1` again**, the same configuration
  as the other two lanes. 2.4.13 dropped it because DCE-on PEs faulted before
  `main`, which cyrius 6.6.1 fixed. On 6.7.5 the DCE-on smoke runs clean under
  wine.
- The Windows lane also fails on any `warning:src/` in the PE build. This was
  checked: with the 2.5.7 `output.cyr` over const numbers it fires, at
  `output.cyr:478` and `:530`.
- **`-D SAKSHI_SMOKE` is gone** from all three lanes and from `release.yml`.
  `cyrius.cyml`'s `[build] defines` supplies it (read since cyrius 6.6.17). An
  explicit `-D` replaces that list.
- Without the define, the smoke never calls `main()` and exits 0 having printed
  nothing. So the x86_64 smoke step and `release.yml` now assert the
  "sakshi smoke ok" line, as the aarch64 and PE steps already did.

## [2.5.7] - 2026-10-06

Toolchain and packaging release for the cyrius 6.6.18 fold wave. No code or
behaviour changes. The one `src/` edit is a comment in `src/output.cyr`.

### Changed — cyrius pin 6.6.6 → 6.6.18

- `[package].cyrius` is now `6.6.18`. The full suite, the DCE smoke, lint, fmt,
  doc coverage and the bench all pass on it.

### Changed — `dist/` is generated by `cyrius distlib`; `scripts/bundle.sh` is gone

- **`cyrius.cyml` gains `[lib] modules`**: the seven `src/` modules in
  `src/lib.cyr`'s include order (syscalls, clock, format, output, error, trace,
  span). `cyrius distlib` builds `dist/sakshi.cyr` from them.
- **`scripts/bundle.sh` is deleted.** It concatenated the same seven files but
  stripped every `include` line, including `src/output.cyr`'s own
  `lib/fnptr.cyr` and `lib/atomic.cyr`. Its bundle carried a comment telling
  consumers to include those two first. Its usage and constraints notes moved to
  README § *The dist bundle*.
- **First-ever sidecar, `dist/sakshi.deps`: (none) → `fnptr atomic`.** sakshi
  never shipped one, so no leaves were dropped. Those are exactly the two leaves
  the 6.6.18 compile-verify proves the bundle needs on every target (0 derived
  beyond the seed). The 9-leaf `[deps] stdlib` declaration (syscalls, string,
  fmt, assert, alloc, atomic, fnptr, bench, vec) feeds sakshi's own builds and
  tests only. Since 6.6.18 it does not reach the sidecar.
- **The bundle now opens with a compile-verified requires block**
  (`include "lib/fnptr.cyr"`, `include "lib/atomic.cyr"`), so
  `include "dist/sakshi.cyr"` compiles with nothing included before it. The old
  "External consumers MUST include these before this file" header is gone. The
  same note in `src/output.cyr` (above `_sk_emit_hook`) is rewritten to match.
- **CI** checks the bundle with `cyrius distlib --check`. It also regenerates
  `dist/` and requires a clean tree, replacing the `bundle.sh` + `git diff` step.
  `--check` was confirmed to exit 1 on a stale bundle before it was relied on.

### Added — `tests/tcyr/raw_include.tcyr`

- Includes ONLY `dist/sakshi.cyr`, routes output to the ring, calls
  `sakshi_info` and checks that it returns 0 and that one event reached the ring.
  It exits with its failure count. It does not use `lib/assert.cyr`, because
  assert includes `lib/alloc.cyr`, which includes both `lib/fnptr.cyr` and
  `lib/atomic.cyr`. With assert in the unit, the 2.5.6 bundle compiled and ran
  green, so the test could not fail.
- `cyrius test` runs it, but it auto-prepends the `[deps]` stdlib, which hides
  the same two leaves. The gate that can fail is the new CI step (also in
  `scripts/test.sh`): `cyrius build --no-deps tests/tcyr/raw_include.tcyr` and
  run it. Against the 2.5.6 bundle (`git show 2.5.6:dist/sakshi.cyr`) the build
  refuses with *3 reachable undefined function(s)* (`atomic_fetch_add`,
  `atomic_load`, `fncall6`; `atomic_store` is undefined but unreachable). Against
  2.5.7 it builds and exits 0. The no-prepend build also succeeds for
  `--aarch64` and `--win`.

## [2.5.6] - 2026-09-30

Comment-only release: three agnos clock comments in `src/clock.cyr` described the clock sakshi
used before 2.5.1 and the calibration agnos did before 1.57.6. No code, test or behaviour
changes; `dist/sakshi.cyr` differs from 2.5.5 only in those comments and the version stamp.

### Fixed — stale agnos clock comments

- **The `_sk_clock_now_ns_raw` agnos arm** said `#95` (`uptime_us`) is "calibrated at boot
  against the live tick". Since agnos 1.57.6 the kernel calibrates it against the ACPI PM timer
  when the FADT advertises one, falling back to live LAPIC ticks whose 100 Hz reload is itself
  measured against the PM timer or the PIT (agnos `docs/development/agnos-userland-abi.md`,
  row 95). The comment now says so, and that `-1` is permanent for the boot once refused.
- **`_sk_clock_init` and `_sk_now_ns`** said agnos "uses uptime_ms directly" / "Read uptime_ms
  directly". Since 2.5.1 agnos reads `#95` (µs) first and falls back to `#40` (`uptime_ms`)
  only when `#95` answers -1, which is what the code does. Both comments now describe that, and
  why sakshi does no TSC calibration of its own there (the kernel already calibrated the TSC
  behind `#95`).

cyrius re-folds `lib/sakshi.cyr` from this release's `dist/sakshi.cyr` (a comment-only diff).
Toolchain pin unchanged (`6.6.6`).

## [2.5.5] - 2026-09-23

A calibration window the process spent stopped no longer installs a wrong clock
rate. The fix is in sakshi's source, so consumers get it by re-vendoring
`lib/sakshi.cyr`.

### Fixed — a stalled calibration window could install a garbage scale

`_sk_clock_init` computed the TSC frequency as `dt * 1000000000 / dn`, where `dt`
is counter ticks and `dn` is reference-clock ns across a nominal 10 ms nanosleep
window. The product wraps i64 once `dt` passes ~9.22e9 ticks, which is 2.89 s at
this host's 3194 MHz. A window only gets that long when the process is stopped or
descheduled inside it. The likeliest caller is `sakshi_clock_recalibrate`, whose
doc recommends running it hourly from a low-priority context. The bug dates from
2.2.0 and affects every x86_64 target (Linux, Windows, macOS). aarch64 reads
`CNTFRQ_EL0` and AGNOS does not calibrate, so neither was affected.

At 3194 MHz the wrap alternates every 5.78 s of stall:

- **2.89–5.78 s: negative.** Nothing was installed. First init fell back to the
  reference clock. A recalibration kept its old scale, but returned the negative
  number as the new frequency.
- **5.78–8.66 s: positive.** A garbage scale was installed, and the clock ran at
  the wrong rate until the next recalibration. A 6.26 s window (2e10 ticks) read
  248 MHz, which runs the clock 12.9× fast.

A probe called `sakshi_clock_recalibrate` back to back and was stopped from
outside with SIGSTOP, then continued. The rate is the clock's error against the
reference over 100 ms, measured right after the stalled call:

| Stop | 2.5.4 | 2.5.5 |
|---|---|---|
| 7 s | returned **559,709,896 Hz**; the clock then ran **+4,706,500 ppm** (5.7× fast) | returned 3,193,993,866 Hz; +1 ppm |
| 4 s | returned **−1,407,601,954 Hz**; old scale kept | returned 3,193,953,542 Hz; +12 ppm |

The frequency now comes from `_sk_clock_freq_hz(dt, dn)`, which changes two things:

- **A window over 1 s is measured again, not used.** The helper returns 0 for it,
  and the loop takes another window, as it already did when the reference clock
  failed to advance. The bound is `_SK_WINDOW_MAX_NS`, 100× the nominal window.
  The stalled call above took one window longer than in 2.5.4 (+12 to +18 ms).
- **The division is split**, as the QPC conversion in `_sk_clock_now_ns_raw` is:
  `(dt / dn) * 1e9 + ((dt % dn) * 1e9) / dn`. Wherever the old product did not
  wrap, this gives exactly its answer, so normal windows calibrate to the same Hz
  as before. With `dn` at most 1 s the remainder product stays under 1e18, so the
  result is exact whenever it fits an i64.

Either half fixes the realistic case alone, but neither closes the whole range.
The split alone can overflow again once a stop passes ~9.2 s. The bound alone
keeps the old product safe only for counters under 9.2 GHz. Together, every window
the helper accepts is exact.

The loop's `dn > 0 && dt > 0` guard moved into the helper; `n0 > 0` stays in the
loop. `sakshi_clock_recalibrate` can no longer return a negative number. Its doc
now says it returns 0 when no window gave a frequency, and that the previous
calibration then stays in force.

### Added — 9 test assertions (152 → 161)

A new group in `tests/tcyr/sakshi.tcyr`, "clock: a stalled calibration window is
measured again", calls `_sk_clock_freq_hz` directly:

- The 6.26 s and 3.5 s windows above are refused.
- The bound is exactly 1 s, inclusive.
- A 1 s window of a 10 GHz counter is exact.
- 28 normal windows, 10–640 ms at 1.3–4.3 GHz, give exactly the old
  `dt * 1e9 / dn`.
- A window the reference clock did not advance across, or the counter ran
  backwards across, is refused.

With 2.5.4's arithmetic factored into the helper unchanged, 4 of the 9 fail
(157/161). Each failure prints the value 2.5.4 computed: 248,054,971 and
−2,076,498,306 for the stalled windows, 3,194,000,000 for the window 1 ns over the
bound, and −8,446,744,074 for the 10 GHz counter. The other 5 pin behavior that
must not change. Five mutants of the fix were each caught:

| Mutant | Caught by |
|---|---|
| No 1 s bound | 3 assertions |
| No split | 1 |
| Bound exclusive (`<` for `<=`) | 2 |
| No `dn > 0` guard | SIGFPE: the group divides by zero |
| No `dt > 0` guard | 1 |

### Performance

No hot-path code changed; calibration runs only at init and on recalibrate.
2.5.4 and 2.5.5 were interleaved over 6 rounds each. Every benchmark is within
±2.4%, moving both ways. `timestamp` went 21.95 → 22.32 ns, with overlapping
ranges (21.68–22.26 and 22.04–22.66). Its `_sk_ticks_to_ns` is byte-identical in
the two bench binaries, but sits 240 B later, behind the new helper.
`clock_now_ticks` is byte-identical at the *same* address and still moved +1.1%.
`trace_info` (−1.9%) and `hook_emit` (−2.4%) read the same clock and got faster.
That is layout and run-to-run noise, not this change.

### Verified

All runs used cyrius 6.6.6.

- **Gates.** `cyrius lint` reports 0 warnings on all 13 files, `cyrius fmt --check`
  finds all 13 canonical, and `cyrius doc --check` passes. `dist/sakshi.cyr` is
  regenerated and in sync with `src/`.
- **Tests.** 161/161 pass on x86_64 Linux, and both test files pass. The suite
  also passes 161/161 under qemu-aarch64 (3 of 3 runs) and under wine (5 of 5).
- **Targets.** Every smoke prints `sakshi smoke ok`: x86_64 (`CYRIUS_DCE=1`,
  97,520 B, +16), aarch64 under qemu (334,912 B, +8), and PE under wine, built both
  DCE-on and DCE-off (166,400 B, +512, one 512 B file-alignment step). AGNOS
  compiles clean at 93,120 B (+16, `CYRIUS_DCE=1`). Its `uptime_us` #95 still folds
  to a literal `mov eax,95` at 2 sites.
- **Security check.** No new syscall, buffer or external input. Every division in
  the helper is by `dn`, which it checks is positive first. Without that check,
  the new test group dies of SIGFPE.

## [2.5.4] - 2026-09-23

Timestamps from different processes on one host are comparable again. The fix is
in sakshi's source, so consumers get it by re-vendoring `lib/sakshi.cyr`. Their
cyrius pin does not matter, unlike 2.5.3's append fix.

### Fixed — two processes on one host disagreed about the time by seconds

`_sk_now_ns` computed `(tsc * scale) >> 32`. That is counter time since the
counter's own origin, which is roughly the host's uptime. Every process calibrates
its own `scale` over one 10 ms window, so each process's calibration error was
multiplied by the whole uptime. Within a process, ordering and span durations were
fine, because both ends share one scale. Between processes they were not. The
cyrius 6.6.6 append fix made this visible on Windows, because PE log files now
hold several sessions side by side.

A probe appends one `sakshi_info` line to a file and exits. It was run back to
back, and the table shows the gap between consecutive timestamps. Both versions
were measured in the same session on one host (x86_64 Linux, ~35 h uptime, wine
11.17, qemu-user):

| Target | 2.5.3 | 2.5.4 | Real gap |
|---|---|---|---|
| x86_64 Linux | +0.77, +3.05, **−0.01**, +3.40, **−16.67**, +12.42, +3.92 s | +10.88 … +11.03 ms | ~11 ms |
| Windows PE (wine) | **−528**, +908, +104, **−885**, +352 s | +36.5 … +37.8 ms | ~37 ms |
| aarch64 (qemu) | +9.2 … +9.9 ms | +9.6 … +10.4 ms | ~10 ms |

aarch64 was never affected: `CNTFRQ_EL0` is architectural, so every process
derives the same scale.

**The conversion is now anchored at calibration.** The closing sample of the
calibration window is a reference-clock reading `ns0` (`_sk_clock_now_ns_raw`)
taken at counter value `tsc0`. From it,
`ns(t) = ns0 + ((t - tsc0) * scale >> 32)`. Error now grows only with the time
since *this* process calibrated, not with uptime. The anchor is stored pre-folded
as `_sk_tsc_offset = ns0 - (tsc0 * scale >> 32)`, so the hot path is 2.5.3's
multiply plus one add. Right after calibration, the offset of `_sk_now_ns` from
the reference clock over cold starts:

| | 2.5.3 | 2.5.4 |
|---|---|---|
| x86_64 Linux (40 starts) | 44.4 s mean, 57.5 s max | **1.06 µs** mean, 1.48 µs max |
| Windows PE, wine (15 starts) | 76,400 s mean | **1.09 µs** mean, 1.67 µs max |

The calibration-failure fallback added in 2.5.0 returns the reference clock
directly, so it is now on the same timeline as the calibrated path. Before this,
switching between the two paths jumped by the counter-origin offset, tens of
seconds on the measuring host.

### Fixed — `sakshi_clock_recalibrate` could step the clock backwards by seconds

With the unanchored conversion, a new scale re-multiplied the whole uptime: a
50 ppm change moved every timestamp by ~6 s at 35 h uptime. One call to 2.5.3's
`sakshi_clock_recalibrate` moved the clock by **−17.0 s to +4.4 s, and backwards
in 8 of 10 runs**.

It now re-anchors, dropping the offset the old scale accumulated, and it never
steps the clock back. At the new anchor tick, `_sk_clock_install` starts the new
conversion from whichever is later: the reference reading, or the old
conversion's value at that tick. A clock that ran slow steps forward onto the
reference. A clock that ran fast holds its lead instead of repeating time, and the
new scale stops the lead from growing. In 2.5.4 the clock advances across a
recalibration by exactly the call's own duration: +10.08 … +10.12 ms over 10 runs.

### Fixed — x86_64 calibrated the TSC 246 ppm low

The window read reference-then-counter at its start and counter-then-reference at
its end. The part of the reference syscall that fell outside the counter reads
therefore landed on the same side at both ends, and did not cancel. `dn` came out
about one syscall (~2.5 µs, cold after the sleep) longer than `dt`. Both ends now
use `_sk_clock_sample`: one reference read bracketed by two counter reads and
credited to their midpoint, the tightest of 5 such brackets. Over 40 cold starts
each, against a 1 s reference window (3194.000 MHz):

| | mean | sd | range |
|---|---|---|---|
| 2.5.3 | −246.0 ppm | 30.5 | −348.9 … −184.8 |
| 2.5.4 | **+2.7 ppm** | 17.6 | −25.6 … +47.8 |

This matters more now: with the anchor in place, the scale error is the rate at
which a process's timestamps drift off the reference. 246 ppm is 0.9 s per hour.
The choice of 5 was measured too (40 cold starts per setting). **One bracket is
worse than none**, at +124.5 ppm mean and 111.0 ppm sd, because the first read
after the sleep is slow and lopsided. 3, 5 and 9 brackets were all unbiased
(+0.8, +4.4, +0.2 ppm mean) at ~24 ppm sd. 5 leaves room for two preempted reads.

### Fixed — on Windows, every timestamp and span ran ~1.6× fast

PE calibrated against `GetTickCount64`. Measured under wine, it steps by +16 or
+17 ms every 16.1–16.5 ms, which is longer than the 10 ms window. The first window
that saw `dn > 0` therefore saw one whole step against ~10 ms of TSC. Every PE
process calibrated this host's 3194 MHz TSC at **1894–2017 MHz, 37.5% low**. That
inflated every PE span 1.6× and every PE timestamp with it. The test suite has
never run on PE in CI. Under wine its `ns_delta < 12 ms` assertion fails on 7 of
7 runs of 2.5.3, and `recalibrate within 1%` fails on 1 of 7.

The reference clock is now QueryPerformanceCounter. cyrius 6.6.5 routes it as
`syscall(0xF038)`, with QueryPerformanceFrequency as `0xF039`; the roadmap had
asked for this. `GetTickCount64` remains the fallback if the frequency query ever
fails. The syscalls are spelled raw, as `lib/chrono.cyr` does, so `dist/sakshi.cyr`
keeps building for PE in consumers that do not list the stdlib `syscalls` module.
Over 15 cold starts under wine, PE now calibrates at 3193.65–3193.87 MHz, +2.0 ppm
(sd 19.0) against the TSC's rate on wine's QPC. The full suite passes 152/152
under wine on 5 of 5 runs.

### Changed — timestamps count from the reference clock's origin (visible, not breaking)

This is 2.2.0's "tick origin shift" in reverse. Values are now on the reference
clock's timeline:

- **Linux:** `CLOCK_MONOTONIC_RAW`, as in 2.1.x.
- **Windows:** QPC.
- **macOS:** `clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)`.
- **AGNOS:** unchanged. It always read `uptime_us` directly.

Anyone comparing *absolute* timestamps across the 2.5.3 → 2.5.4 boundary sees a
one-time jump, backwards on the measuring host. It is tens of seconds on x86_64
Linux, and far more on PE, whose old clock ran 1.6× fast from boot. Span elapsed and in-process ordering are
unaffected. Downstream uses were checked. vidya takes only `_sk_now_ns()`
deltas. agnostic's and agnosai's hooks ignore `ts`. None of the new internal
names collide with any symbol in the ecosystem.

### Changed — aarch64 init now makes one reference-clock read

aarch64 used to issue no syscalls at init. It now takes one 5-read sample to
anchor (`clock_gettime`, which cyrius translates from x86 228 to aarch64 113).
kybernet's base seccomp policy allows `clock_gettime` on both arches. Its comment
at `kybernet/src/lib/seccomp.cyr:479` says the aarch64 arm "issues nothing", which
is now stale. If the read fails, aarch64 falls back to 2.5.3's counter-origin
conversion. That conversion is still consistent across processes.

### Added — 13 test assertions (139 → 152), each shown to fail without its fix

Three groups in `tests/tcyr/sakshi.tcyr` cover the new behavior:

- **Anchored to the reference clock.** A reference reading lands between two
  timestamps taken around it, within 1 ms. A counter reading taken on the file's
  first line, before calibration, converts to the reference time it was taken at.
- **Recalibrate re-anchors, never back.** A clock pushed 1 s behind steps forward
  onto the reference. One pushed 1 s ahead is never stepped back.
- **Fallback shares the timeline.** The calibration-failure fallback and the
  calibrated path agree to within 1 ms.

Four mutants of `src/clock.cyr` were each caught:

| Mutant | Assertions failed |
|---|---|
| No anchor (2.5.3's conversion) | 5 |
| Unfolded `ns0 + (t - tsc0) * scale` with the unsigned multiply | 1 (the pre-calibration reading wraps) |
| No hold-the-lead clamp | 4 |
| Never re-anchors | 5 |

### Performance

2.5.3 and 2.5.4 were interleaved over 15 rounds in one session. The table shows
the mean of each.

| Benchmark | 2.5.3 | 2.5.4 | delta |
|---|---|---|---|
| `timestamp` | 21.87 ns | 22.19 ns | +0.3 ns; the run ranges overlap (21.56–22.22 vs 21.47–22.53) |
| `clock_now_ticks` | 9.03 ns | 9.10 ns | flat, unchanged code |
| `hook_emit` | 24.68 ns | 25.11 ns | +1.7% |
| `span_cycle` | 1.151 µs | 1.171 µs | +1.7% |
| `trace_info` | 594.5 ns | 607.1 ns | +2.1% |
| `aring_write` | 69.4 ns | 70.9 ns | +2.1%, **never reads the clock** |
| `log_kv_ring` | 79.1 ns | 77.7 ns | −1.8% |

Every other benchmark is within ±2%. The ±2% moves go both ways, and they appear
on benchmarks that never read the clock: `aring_write` above, and `trace_filtered`
(−1.9%), which returns before reading it. That is code layout shifting, not this
change. The anchor was first written unfolded, as
`ns0 + ((t - tsc0) * scale >> 32)`, which needs a signed multiply. Interleaved
over 5 rounds, it cost **+0.70 ns** on `timestamp` (21.94 → 22.64 ns). Folded
into one offset, it measured 21.92 ns, and the multiply keeps 2.5.3's exact
bytes.

### Known

- **The remaining error is per-process drift.** Scale error is ~18 ppm (1 sd,
  x86_64 Linux), about 0.07 s per hour since the last calibration.
  `sakshi_clock_recalibrate`, whose doc now says it re-anchors, bounds it.
- **Under wine, QPC is the host's `CLOCK_MONOTONIC`**, not `MONOTONIC_RAW`. On the
  measuring host the two were 10.2 s apart and diverging at 80 ppm. PE processes
  agree with each other, and native Linux processes agree with each other, but the
  two groups are on different timelines. On real Windows, QPC is Windows' own
  monotonic clock. The roadmap's real-hardware check now covers this.
- **macOS was not built.** The 6.6.6 install ships no Mach-O backend, and CI has no
  macOS lane. The macOS branch of `_sk_clock_now_ns_raw` is unchanged, but the
  anchor now reads it too.
- **Calibration can overflow on a stalled window.** This review found a
  pre-existing (2.2.0) `i64` overflow when the window stretches past ~2.9 s. It is
  filed in the roadmap rather than bundled here.

### Verified

All runs used cyrius 6.6.6.

- **Gates.** `cyrius lint` reports 0 warnings on all 13 files, `cyrius fmt --check`
  finds all 13 canonical, and `cyrius doc --check` passes. `dist/sakshi.cyr` is in
  sync with `src/`.
- **Tests.** 152/152 pass on x86_64 Linux, both test files pass, and the suite
  also passes 152/152 under qemu-aarch64 (3 of 3 runs) and under wine (5 of 5).
- **Targets.** The x86_64 (`CYRIUS_DCE=1`, 97,504 B, +16) and aarch64 (334,904 B,
  +24, run under qemu) smokes print `sakshi smoke ok`. So does the PE smoke
  (165,888 B, +1,024), built both DCE-on and DCE-off. AGNOS compiles clean at
  93,104 B (+16). Its `uptime_us` #95 still folds to a literal `mov eax,95`
  (2 sites, as in 2.5.3), with none in the Linux build.
- **Security check.** On PE, QPC and QPF each write 8 bytes into the existing
  16-byte `ts` buffer. A failed QPC leaves the pre-zeroed 0, which every caller
  treats as "no reading", and a failed QPF falls back to `GetTickCount64`. aarch64's
  new init read is the existing Linux `clock_gettime` path: a 16-byte timespec into
  the same buffer, with its return checked as before. There is no new buffer and no
  external input.

## [2.5.3] - 2026-09-23

### Changed

- **Toolchain `6.6.2` → `6.6.6`.** No sakshi source change. `lib/` is re-vendored
  to the 6.6.6 stdlib snapshot. `cyrius deps` refreshed the declared modules and
  their platform files. `cyrius lib sync --full` then refreshed the 26 undeclared
  leftovers of the 6.6.2 snapshot that `deps` leaves in place (`io.cyr`, the bundled
  sibling libs, …). The result is byte-identical to `~/.cyrius/versions/6.6.6/lib`
  (111 files). `dist/sakshi.cyr` is regenerated, and only its version line changes.

### Fixed — on Windows, `sakshi_output_file` overwrote the log instead of appending

The fix is in the compiler, so it arrives with the pin and sakshi's source does
not change. `sakshi_output_file` opens its target `O_WRONLY | O_CREAT | O_APPEND`.
Before 6.6.6 the PE backend decoded only `O_CREAT` and `O_EXCL`; the access mode,
`O_TRUNC` and `O_APPEND` were dropped. **On Windows every session therefore
started writing at offset 0 and overwrote the previous session's log in place.**
When an earlier session had written more bytes, its tail was left behind. 6.6.6's
`_pe_open_flags` decodes the access mode, `O_CREAT`, `O_EXCL`, `O_TRUNC` and
`O_APPEND` (cyrius CHANGELOG `[6.6.6]`). sakshi passes no `O_TRUNC`, so the
`O_TRUNC|O_APPEND` divergence 6.6.6 still documents does not apply here.

Measured A/B under wine. A probe calls `sakshi_output_file("append_probe.log")`,
emits one `sakshi_info` line and closes, and is run twice:

| PE build | log after two runs |
|---|---|
| cyrius 6.6.2 | **1 line** (38 B): run 2 overwrote run 1 |
| cyrius 6.6.6 | **2 lines** (76 B): appended |

Consumers get this fix from **their own** cyrius pin, not from this release.

### Added — the README declares sakshi's ownership of the bare `ERR_*` set

`## Error Format` now lists the canonical `ErrCode` values and states the rule:
sakshi owns the unprefixed `ERR_*` names, and every other AGNOS Cyrius library
prefixes its error-enum members (`<LIB>_ERR_*`). That README note was the last
sakshi-side deliverable of Option B, so
`issues/archive/2026-06-23-err-timeout-enum-collision-namespace.md` is resolved and
archived. The leaf-lib member renames and the vidya note belong to those repos.

### Known — `cyrius lint src/error.cyr` prints 17 notes about sakshi's own `ERR_*`

These notes are informational: 0 warnings, exit 0, and the CI gate is unaffected.
cyrlint's error-enum namespace rule identifies the owner by a substring match on the
path as typed. `src/error.cyr` contains no "sakshi", so the base logger's own
canonical set draws "reserved for the sakshi base logger" notes, while the identical
enums in `dist/sakshi.cyr` draw none. The same check exempts a *colliding* leaf lib
whose path merely contains "sakshi". This is a cyrius defect, filed upstream as
`cyrius/docs/development/issues/2026-09-23-sakshi-err-enum-lint-owner-matched-by-path-spelling.md`.
**It must land before that rule flips from note to warn**, or this repo's lint gate
fails on its own enums.

### Verified

All on 6.6.6, across every lane CI runs:

- **Gates.** `cyrius lint` shows 0 warnings on all 13 files. `cyrius fmt --check`
  finds all 13 canonical, and `cyrius doc --check` finds every public `sakshi_*`
  documented. `dist/sakshi.cyr` is in sync with `src/`.
- **Tests.** 139/139 assertions pass, and both test files pass.
- **Targets.** The x86_64, aarch64 (run under qemu) and PE (164,864 B, run under
  wine) smokes each print `sakshi smoke ok`. AGNOS compiles clean (93,088 B), and
  its `uptime_us` #95 still folds to a literal `mov eax,95`.
- **The aarch64 smoke grew 268,744 → 334,880 B (+66,136, `CYRIUS_DCE=1`).** Most
  of that comes from cyrius 6.6.5, which grew the aarch64 syscall-translation table
  (`ESYSXLAT`) from 44 to 58 rows. The table is emitted inline at every syscall
  site (+224 B per site), so this is compiler-side and sakshi cannot shrink it.
  Routing is intact: the smoke still prints under qemu.
- **Size.** sakshi's source did not change, so this is the toolchain delta alone;
  DCE removes all of it except 648 B:

  | x86_64 smoke | 6.6.2 | 6.6.6 |
  |---|---|---|
  | `CYRIUS_DCE=1` (CI) | 96,840 B | 97,488 B (+648) |
  | no DCE | 145,992 B | 154,832 B (+8,840) |
  | unreachable fns | 271 | 304 |

- **Bench.** Both toolchains were benchmarked in one session: three runs on 6.6.2
  and two on 6.6.6, with the last four alternating between them. The table shows
  each toolchain's minimum. The emit-hook path
  got faster. The three `+1 ns` rows are **not a regression**. In 6.6.5 the bench
  report switched from truncating to whole nanoseconds to rounding half up, so a row
  can move by up to 1 ns with no change in speed. At picosecond resolution, 6.6.6
  measures `err_with_ctx` at 7,739 ps and `clock_now_ticks` at 8,878 ps; 6.6.2's
  truncation printed those as 7 and 8. `err_unpack` is 16,005 ps, which prints 16
  either way, so its 15 → 16 is run-to-run noise. Everything else is within ±3%.

  | Benchmark | 6.6.2 | 6.6.6 | delta |
  |---|---|---|---|
  | `hook_emit` | 26 ns | 24 ns | −8% |
  | `log_kv_hook` | 27 ns | 24 ns | −11% |
  | `log_kv_hook_wide` | 29 ns | 24 ns | −17% |
  | `err_with_ctx` | 7 ns | 8 ns | +1 ns |
  | `clock_now_ticks` | 8 ns | 9 ns | +1 ns |
  | `err_unpack` | 15 ns | 16 ns | +1 ns |
  | `trace_info` | 588 ns | 591 ns | +1% |
  | `span_cycle` | 1.141 µs | 1.130 µs | −1% |
  | `ring_write` | 67 ns | 65 ns | −3% |
  | `aring_write` | 69 ns | 68 ns | −1% |

- **A DCE-on PE runs.** The PE lane builds without `CYRIUS_DCE=1` because DCE-on
  PEs faulted at address 0 before `main` (2.4.13). cyrius fixed that in **6.6.1**:
  DCE on PE no longer compacts. The workaround has therefore been unnecessary since
  this repo's 6.6.2 pin (2.5.2). On 6.6.6 a DCE-on PE NOPs 242
  unreachable fns (67,206 B; the image stays 164,864 B) and runs clean under wine.
  **The CI lane is not changed in this patch**; restoring the flag is tracked in
  the roadmap.

## [2.5.2] - 2026-09-12

### Changed

- **Toolchain `6.6.0` → `6.6.2`.** No source change: this repo was already on the
  value form, so the flip cost it nothing. Re-verified on every surface it ships —
  build, tests, and any bench/fuzz/distlib target, including every
  `[lib.<profile>]` bundle.

## [2.5.1] - 2026-09-07

The two findings the 2.5.0 audit deliberately filed rather than fixed, now
resolved. Both turned out to be sakshi's, but one of them has an upstream twin
that has been filed against cyrius.

### Fixed — AGNOS timestamps were frozen for the whole run of a foreground program

`_sk_clock_now_ns_raw` read `uptime_ms` (#40) on AGNOS. That is the one monotonic
source that does not work for the programs most likely to be using it.

AGNOS's userland ABI is explicit
(`agnos/docs/development/agnos-userland-abi.md`, row 95): a foreground `run`
program starts with **IF cleared** — only `/bin/agnsh` gets `IF=1` — so the
100 Hz timer ISR never fires, `timer_ticks` never advances, and **#40 is frozen
for that program's entire duration**. sakshi is linked into exactly such
programs, so every event carried an identical timestamp and every
`sakshi_span_exit` computed `elapsed = 0`. The ring and atomic-ring flight
recorders became unorderable, and span timing — the reason `span.cyr` exists —
reported nothing at all, with no error surfaced. AGNOS's note records that this
behaviour cost **two iron burns** on the 3D arc's rung-10 gate before it was
understood.

Now reads `uptime_us` (#95) first, falling back to #40:

```cyrius
var us = syscall(95);
if (us >= 0) { return us * 1000; }
var ms = syscall(40);
if (ms < 0) { return 0; }
return ms * 1000000;
```

`#95` is rdtsc-backed and calibrated at boot against the live tick, so it needs
no interrupts, and it returns **-1** — never a plausible-looking 0 — when
calibration was refused, which is what makes the fallback safe to distinguish.
It is also microsecond rather than 10 ms granular, so this improves resolution
**10,000×** on the path where #40 already worked.

⚠ `#95` collides with Linux `umask(mask)`, and the wrapper is nullary, so
off-AGNOS the call would read garbage as a mask and *succeed*, returning the old
umask as a plausible timestamp. The `#ifdef CYRIUS_TARGET_AGNOS` gate is the only
barrier. Verified by disassembly: `mov eax,95` appears **3 times** in the
`--agnos` build (so the literal const-folds as required — a `var` would not) and
**0 times** in the x86_64 Linux build.

### Fixed — atomic-ring producers could write through a live event

The `SK_OUT_ATOMIC_RING` writer reserves a byte range with
`atomic_fetch_add` and then fills it. Reservations are disjoint in **cursor**
space but **alias in buffer** space: cursor `c` and cursor `c + 4096` mask to the
same bytes. A producer preempted between its `fetch_add` and its byte loops wakes
to find its range already re-issued to a newer producer and writes straight
through that live event — the reader then decodes a header whose timestamp came
from one producer and whose length came from another. At the benchmarked
66 ns/event, one unlucky preemption is enough for a second producer to lap it.

The in-source comment asserted the opposite — "a handful of in-flight
reservations stay far inside the 4096 B window and cannot alias each other" —
which is true only for a handful. Corrected.

The writer now re-reads the cursor immediately after reserving. Our bytes are
`[start, start + event_size)`, so the first reservation that aliases them begins
at `start + _SK_ARING_CAP`; the cursor having passed that point means those bytes
belong to a newer event, and ours is dropped rather than written through
theirs — overwrite-oldest is the ring's policy and we are the oldest. Drops are
counted in `_sk_aring_dropped`, readable via `_sk_aring_dropped_count()`,
cumulative and never reset, exactly as `_sk_spans_dropped` is in `span.cyr`.
Internal (underscore) on purpose: a documented accessor is new public surface and
therefore a minor, not this patch.

**Residual window, stated plainly**: this closes being *already* lapped on
wake — the case a preemption produces. It does not close being lapped *during*
the byte loops. Closing that needs per-slot generation stamps or a CAS commit
protocol, both of which change the event layout or the cursor semantics, and
neither is patch-release work. Carried forward as a minor-release item.

Cost, measured A/B in one session with the untouched `ring_write` as a control:

| Benchmark | without guard | with guard | delta |
|---|---|---|---|
| `aring_write` | 67.3 ns | 69.7 ns | **+2.4 ns (+3.5%)** |
| `ring_write` (control) | 67.3 ns | 66.0 ns | flat |

A single producer can never trip the guard — after its own `fetch_add` the cursor
is `start + event_size` and `event_size` is at most 268 — and the new test proves
it: 60 events lapping the ring three times over, zero drops. That assertion is
the one that catches a wrong boundary, which would otherwise silently discard
events on the single-producer path every existing consumer uses.

### Added — `cyrius fmt` and `cyrius doc` are now CI gates

CI ran `cyrius lint`, tests and benchmarks, but never `fmt` or `doc` — so
formatting drift and an undocumented public function could both land unnoticed.
Both are now gates in the `build` job, and the release workflow inherits them
through its `uses: ./.github/workflows/ci.yml` gate.

**Format.** `cyrius fmt <file> --check` over the same auto-discovered set the
lint gate already covers (`src/`, `programs/`, `tests/tcyr/`, `tests/bcyr/`,
`fuzz/`, `dist/sakshi.cyr`). Unlike `cyrius lint` — which exits 0 even when it
prints warnings, and so needs the grep the lint step carries — `cyrfmt` exits 1
and names the first differing line, so the exit code *is* the gate.

The tree was not canonically formatted when the gate was written: two files
differed, in continuation indent on wrapped call arguments.

| File | Lines |
|---|---|
| `tests/tcyr/sakshi.tcyr` | 218, 547, 549, 551 |
| `tests/bcyr/sakshi.bcyr` | 100, 106 |

One of those (218) was introduced by this release's own test work; the rest
predate it. All reformatted; `src/`, `programs/` and `dist/` were already clean,
so no library code changed and `dist/sakshi.cyr` is byte-identical.

**Documentation coverage.** `cyrius doc --check` over `src/*.cyr`, which fails
and names any function lacking a preceding doc comment. It counts the **public**
surface only — `sakshi_*`, not the `_sk_*` internals — verified by correlation
across the tree (format.cyr 0 public → 0 counted, error.cyr 8 → 8, output.cyr 20
of 30 total → 20, span.cyr 8 of 9 → 8). So the gate is precisely "every public
`sakshi_*` function carries a doc comment", covering all **46** of them, without
demanding prose on private helpers. Scoped to `src/` because `dist/sakshi.cyr` is
generated from it and would only re-report the same functions.

**Both gates were proven able to fail before being trusted to pass.** A file with
bad continuation indent exits 1 from `fmt --check`; a function with no comment
exits 1 from `doc --check` and is listed by name. Worth stating explicitly: an
ecosystem sibling's audit is titled *vacuous-gates-sweep*, and a gate that cannot
fail is worse than no gate, because it reads as coverage.

The `Format` step reuses the lint step's `[ -e "$f" ] || continue` guard, which
is what makes the empty `fuzz/` directory safe: under bash an unmatched glob
expands to the literal pattern, and the guard skips it. Confirmed by running the
step verbatim under bash.

### Filed upstream — cyrius `lib/chrono.cyr` has the same defect

sakshi's old comment said it "mirrors chrono.cyr's agnos clock", and it does:
`clock_now_ns()` in cyrius's stdlib binds the AGNOS monotonic clock to the same
frozen `sys_uptime_ms()`#40. Cyrius documents the trap itself, two files away, in
`lib/syscalls_x86_64_agnos.cyr:1202` — "*#95 is the only correct clock there*" —
and the general-purpose clock walks into it anyway.

That one is not sakshi's to fix. Filed as
`cyrius/docs/development/issues/sakshi-agnos-chrono-uptime-ms-frozen-2026-09-07.md`
with the repro, the root cause, and the fix above as the proposed patch. Nothing
was filed against AGNOS: the kernel provides the correct syscall and documents
#40's limitation clearly, so there is no defect on that side.

## [2.5.0] - 2026-09-07

P(-1) scaffold-hardening release. No new features: six review dimensions swept
across `src/`, **50 findings raised and 14 refuted** by an adversarial verify
pass, twelve repaired. Full report in
[`docs/audit/2026-09-07-audit.md`](docs/audit/2026-09-07-audit.md), including two
findings deliberately filed rather than fixed.

Test suite 107 → **136 assertions**, all passing. Every repair has a regression
test that was verified to **fail** before its fix. Benchmarks flat within noise;
all four targets (x86_64 / aarch64 / Windows PE / AGNOS) build and run.

### Fixed — Windows PE emitted timestamp 0 on every first event, and could stall 10 ms per log call

`_sk_clock_init` calibrated the TSC across a single 10 ms `nanosleep` window and
only stored a frequency `if (dn > 0)`. On Windows PE the reference clock is
`GetTickCount64`, whose tick is **~15.6 ms**, so both ends of that window land
inside one tick, `dn == 0`, and no scale is ever computed. `_sk_ticks_to_ns`
then multiplies the cycle counter by a **zero** scale.

Deterministic, not flaky — the PE smoke printed `[0] [INFO] sakshi smoke ok` on
**5 of 5** cold runs under wine, and a real monotonic timestamp on 5 of 5 after
the fix.

The worse half was the retry behaviour. Two guards disagreed about what
"initialized" meant: `_sk_now_ns` re-entered init whenever `_sk_tsc_scale == 0`,
while `_sk_clock_init` early-returned whenever `_sk_tsc_freq_hz > 0`. When
calibration fails **both** stay 0, so the early return never fired and every
single `_sk_now_ns` ran the whole calibration path — including its 10 ms sleep.
A host with a stuck reference clock would stall the caller 10 ms per event,
capping a logging library at 100 events/second.

Four changes: the calibration window retries up to 8 times requiring
`dn > 0 && dt > 0`; a new `_sk_clock_init_done` flag gives "already tried" a
single meaning and is set on every exit path; `_sk_now_ns` falls back to the raw
reference clock when the scale is still 0 (coarse, but monotonic and non-zero);
and `sakshi_clock_recalibrate` clears the flag so it does not become a no-op.

This also closes the open half of the 2026-04-15 audit's SA-010.

### Fixed — an oversized ring event overwrote its own header and desynced the ring

`_sk_write_ring_event` was the only one of the three binary writers that wrote
the caller's `msg_len` into the 12-byte header unclamped and then copied that
many bytes. `_sk_write_aring_event` and `_sk_write_udp_event` both cap first,
and the 2026-04-15 audit's SA-001 fixed this exact shape in the UDP header — the
ring path never got the same treatment.

| `msg_len` | What happened |
|---|---|
| ≥ 65536 | `store16` kept the low 16 bits; header advertised `msg_len & 0xFFFF` while the full `msg_len` bytes were written. Every later decode resumed mid-event. |
| 4085–65535 | Header accurate but named an event larger than the 4096-byte ring, so `sakshi_ring_decode_event` rejected it and the ring was undecodable from there. |

The new test shows it concretely: a 5000-byte message is a 5012-byte event in a
4096-byte ring, so it wraps and **overwrites its own header**. Reading the length
back gives `16705` — `0x4141`, two bytes of the message payload.

Masked indexing means this never wrote outside `_sk_ring_buf`: data-integrity
loss, not memory corruption. Now clamped to **4084** (4096 ring − 12 header) —
exactly what the decoder accepts, so every message that decodes correctly today
still does. Same class as
[CVE-2026-31694](https://nvd.nist.gov/vuln/detail/CVE-2026-31694).

### Fixed — selecting an unconfigured output target silently discarded every event

`sakshi_set_output(SK_OUT_FILE)` without a preceding `sakshi_output_file()`
leaves `_sk_file_fd` at -1, and `_sk_write_file` then returns without writing.
Same for `SK_OUT_UDP` with no socket and `SK_OUT_HOOK` with no hook. Logging
looked configured and produced nothing, with no diagnostic anywhere.

The same defect class the 2.4.x line already fixed twice — the full span stack
and the truncating `sakshi_log_kv` scratch — on the same principle: a tracing
library that stops tracing has to say so.

`sakshi_set_output` now returns a diagnostic while still honouring the switch:

| Return | Meaning |
|---|---|
| `0` | target can receive events |
| `-1` | `SK_OUT_FILE` selected, no file open |
| `-2` | `SK_OUT_UDP` selected, no socket open |
| `-3` | `SK_OUT_HOOK` selected, no hook installed |
| `-4` | not a known `SK_OUT_*` value |

Additive — every existing caller ignores the return, and behaviour is unchanged.

### Fixed — macOS read the monotonic clock from the wrong place

`_sk_clock_now_ns_raw` had a Windows branch and a Linux branch and nothing else,
so macOS fell through to the **Linux** path and decoded
`load64(&ts) * 1e9 + load64(&ts + 8)` out of the timespec buffer.

Wrong place on Darwin. `syscall(228, 4, _)` **is** rerouted on both Mach-O
backends — `EMACHO_CLOCK_ARM` to libSystem `_clock_gettime_nsec_np` via
`__got[6]`, `EMACHO_CLOCK_X86` on Intel — and both return nanoseconds **in the
return register**. Confirmed against cyrius's own consumer, `_prof_clock_ns` in
`src/backend/common/runtime.cyr`, which does `return syscall(228, 4, &ts);` for
macOS and keeps the timespec decode for Linux. The in-tree comment claiming
"x86-macOS is HELD — 228 is unrouted on x86-macho" was stale and is what
justified the omission.

Every macOS calibration anchor was therefore read from a buffer the reroute
never filled, making the TSC frequency and every span duration wrong by an
arbitrary factor — with numbers plausible enough not to look broken. Fixed with
a `CYRIUS_TARGET_MACOS` branch. The buffer is still passed as a real address:
`EMACHO_CLOCK_X86` dereferences the third argument, and cyrius v6.5.43 SIGSEGV'd
on Intel Mac for passing `0`.

### Fixed — macOS UDP reported success and then sent nothing

The Mach-O `ESYSXLAT` table translates `socket` (`41 → 97`) but has **no entry
for `sendto`** — neither the x86 `44` nor the aarch64 `206`. Verified by
enumerating every entry in the table.

The asymmetry is worse than a missing pair: `socket` succeeds and returns a real
fd, so `sakshi_output_udp` set the fd, flipped the target and **returned
success**, after which every event issued an untranslated syscall number —
silently emitting nothing on arm64, and running an unrelated BSD call or taking
SIGSYS on x86. Now refused up front with `-1`, exactly as AGNOS already is, so
the caller keeps a working stderr/file target.

There is no macOS CI lane; both macOS fixes are verified against the toolchain's
translation tables rather than by execution.

### Fixed — a wrapped ring decoded caller payload as an event header

`sakshi_ring_read_raw` computes `start = _sk_ring_write - avail`, which once the
ring has wrapped lands **mid-event** — so the first 12 bytes handed to the
decoder are message payload, not a header, and it parsed them as one.

No attacker needed: any long-running consumer wraps the 4096-byte ring, and from
then on the flight recorder is unreadable exactly when it is wanted. **No test
covered a wrapped ring** — the existing ones write ~60 bytes.

It also admitted log forgery. A consumer logging attacker-influenced bytes
(`sakshi_warn(user_agent, n)`) lets an attacker embed a well-formed 12-byte
header in their own message; once the ring wraps onto it, the decoder emits
attacker-chosen text as a `FATAL` line with an attacker-chosen timestamp.

`sakshi_ring_decode_event` now validates `level` against the exact set
`_sk_level_str` knows (0–5, 10, 11, 255). The existing `msg_len > 4084` ceiling
was not enough on its own — a forged header with `msg_len = 4` sails through it.

### Changed — `_sk_fmt_int` does one division per digit instead of two

The digit loop was `d = n % 10; ... n = n / 10;` — two 64-bit `idiv` per digit,
on the text hot path, for a 14+ digit nanosecond timestamp, twice per span EXIT
line. Now `q = n / 10; d = n - q * 10; n = q`. Both operators truncate toward
zero, so this is exactly `n % 10` for every i64 including negatives, and the
2.4.8 i64::MIN negate-the-digit fix is preserved.

Measured end-to-end, 4 runs each at 1e6 iterations:

| Benchmark | before | after | delta |
|---|---|---|---|
| `trace_info` | 598 ns | 580 ns | **−3.0%** |
| `span_cycle` | 1.168 µs | 1.127 µs | **−3.5%** |

Binary targets are unchanged — they format no integers.

### Fixed — re-opening a file or UDP target leaked the previous descriptor

`sakshi_output_file` and `sakshi_output_udp` overwrote the stored fd without
closing it. A log-rotating consumer leaks one descriptor per rotation until it
hits `RLIMIT_NOFILE`, at which point opening fails and logging stops. Both now
close the previous fd first.

### Fixed — two binary writers clamped only the upper bound

`_sk_write_aring_event` and `_sk_write_udp_event` capped `msg_len` from above but
not below. In the atomic ring that is the one that matters: `event_size = 12 +
m_len` feeds `atomic_fetch_add` on the **shared reservation cursor**, so a
negative length moves it backwards and breaks the disjointness the whole
multi-producer design rests on. Both now clamp at 0.

### Fixed — `sakshi_span_exit` guarded only one end of the span stack

`sakshi_span_enter` clamps a negative depth and rejects `>= 16`; exit checked
only `<= 0`, then indexed at `(depth-1)*24` unbounded. Depth 17 gives offset 384
— one entry past the 384-byte stack — and the loads would take a name pointer
and length from the neighbouring globals and hand them to the formatter to
dereference.

The verify pass correctly established this is **not reachable**: depth is written
in exactly two guarded places. Fixed anyway as the mirror of the lower-bound
guard added in 2.4.12, on that release's own reasoning — memory corruption
elsewhere, or a contract violation the library cannot enforce.

### Removed — four dead functions

`_sk_memset`, `_sk_bin_write_hdr`, `_sk_bin_read_hdr` (`format.cyr`) and
`_sk_ring_put` (`output.cyr`) were defined and never called — not by sakshi, and
not by any of the **66 ecosystem repos that declare a sakshi dependency**,
verified by grep across all of them excluding vendored copies of sakshi's own
bundle. All three binary writers build the header inline, so the shared header
helpers had no callers. The binary-layout documentation they accompanied is kept.

`CYRIUS_DCE=1` already pruned these from every shipped binary, so this is source
clarity rather than a size win.

### Fixed — documentation drift

- `lib.cyr`'s `Provides:` block listed 43 of 46 public functions; the 128-bit
  trace-id trio (`sakshi_trace_set_128`, `sakshi_trace_id_hi`,
  `sakshi_trace_id_lo`) was missing. Now 46/46, checked by set comparison in both
  directions.
- `README.md` still described `sakshi_err_at_span` as "full profile only". The
  slim/full split was retired at 2.0.0.
- `output.cyr`'s header comment claimed a dependency on `_sk_bin_write_hdr`,
  which it never called.
- `README.md` listed five log levels (no `fatal`) and four output targets; there
  are six of each. Its architecture block omitted `syscalls.cyr` and `clock.cyr`
  and described a "module" formatter that does not exist.
- `docs/architecture/overview.md` had the same omissions, and its data-flow
  diagram named `_sk_write()` as the target dispatcher and routed the binary
  targets through the text formatter. Neither is true: `_sk_emit` dispatches, and
  ring / atomic-ring / UDP / hook never touch the formatter. Redrawn.
- `clock.cyr` described `_sk_clock_now_ns_raw` as "used only at calibration
  time" — it is the entire clock on AGNOS, and as of this release the fallback on
  every target — and documented `sakshi_clock_recalibrate` as a flat ~10 ms pause,
  which is now a 10–80 ms range and x86_64-only.

### Verified, not changed

Every `var buf[N]` in `src/` was enumerated and its maximum reachable access
offset proven `< N` on both ends. No memory-corruption defect was found.

The 2026-04-15 audit's remaining deferrals were re-checked: SA-004 (ring decode
`msg_len` guard), SA-007 (`sakshi_set_output_fd` validation) and SA-009 (dead
`_sk_strlen`) are all already fixed in tree; SA-005 is documented; SA-011 needs
no action.

`sakshi_ring_read_raw` / `sakshi_aring_read_raw` keep the C convention that the
caller owns `dst`'s size, and `sakshi_output_file` keeps `fopen`'s trust
boundary on `path`. Both documented rather than changed.

## [2.4.13] - 2026-09-07

### Changed — toolchain pinned to cyrius 6.6.0

`[package].cyrius` was **6.5.36**; the shipping toolchain is now **6.6.0**, the
first 6.6 minor. Re-pinned, and `cyrius lib sync` re-vendored `lib/` from the
6.6.0 snapshot. Same drift the last three releases each corrected one cycle
late — the roadmap's own rule is to bump the pin *as part of* a change here,
never as a follow-up.

Verified across every lane the CI runs, all on 6.6.0:

| Target | Result |
|--------|--------|
| Linux x86_64 | OK (145984 bytes) |
| Linux aarch64 | OK (268720 bytes) |
| Windows PE | OK (155648 bytes) |
| AGNOS | OK (149904 bytes) |

107 assertions pass (unchanged), `cyrlint` reports 0 warnings across all eight
`src/` files, and the benchmarks are flat within measurement noise — no path
moved more than the run-to-run spread:

| Benchmark | 6.5.36 | 6.6.0 |
|-----------|--------|-------|
| `err_new` | 6ns | 6ns |
| `err_unpack` | 16ns | 16ns |
| `clock_now_ticks` | 9ns | 8ns |
| `trace_info` | 587ns | 607ns |
| `trace_filtered` | 7ns | 8ns |
| `span_cycle` | 1.166us | 1.172us |
| `hook_emit` | 27ns | 27ns |
| `ring_write` | 66ns | 67ns |
| `aring_write` | 66ns | 68ns |
| `log_kv_ring_wide` | 269ns | 274ns |

### Changed — `atomic` is now a declared stdlib dependency

`[deps].stdlib` listed eight modules but not `atomic`, which sakshi has needed
since v2.3.0: `sakshi_output_atomic_ring` is built on `fetch_add`,
`tests/tcyr/sakshi.tcyr` opens with `include "lib/atomic.cyr"`, and the
`dist/sakshi.cyr` header tells external consumers they must include it.

Nothing was broken — a missing `lib/*.cyr` include is auto-resolved from the
toolchain snapshot at build time, which is exactly why this went unnoticed. But
being undeclared kept `lib/atomic.cyr` outside `cyrius lib sync`, so it was the
one vendored file the pin did not govern: `lib sync` refreshed 17 files and
skipped it. It happened to be byte-identical across 6.5.36 and 6.6.0, so the
gap cost nothing this cycle; the next release that changes `atomic.cyr` is the
one where a stale copy would have been silently kept while everything around it
moved forward.

Declared, `lib sync` now covers 18 files and the vendored tree matches the
pinned snapshot exactly — verified file-by-file against
`~/.cyrius/versions/6.6.0/lib`.

### Fixed — the Windows PE lane cross-built a binary that faults before `main`

The `build-windows` job passed `CYRIUS_DCE=1` to the `cycc_win` backend, where
dead-code elimination is **not** a size optimisation and is not safe:

| | bytes | vs DCE=0 |
|---|---|---|
| `--win`, DCE=0 | 155,648 | — |
| `--win`, DCE=1 | 155,648 | **74,386 bytes rewritten** |

Same size, a third of the image different, and the result dies on
`page fault on execute access to 0x0000000000000000` — a call through a null
thunk, before the first log line. DCE nulls a function on the PE path that is
still reachable rather than dropping it and relinking. Built without the flag
the identical source produces a PE that runs clean and prints `sakshi smoke ok`.

Not a 6.6.0 regression: the DCE-on PEs from 6.5.36 and 6.6.0 are
**byte-identical**, and both fault. This is the already-reported cyrius
cross-target DCE gap, one step worse than "no size win" — on `--win` it
corrupts the artifact. The flag is removed from that lane with a comment to
restore it once upstream lands the fix.

`x86_64` is unaffected and keeps the flag: DCE there really does shrink the
image (145,992 → 96,840, −34%) and the binary runs. `--aarch64` also shows the
no-shrink-but-151,295-bytes-rewritten signature, but its lane executes the
result under qemu and is passing, so it is left alone — flagged, not changed,
since it could not be run locally to confirm either way.

### Changed — Windows CI lane no longer installs a 32-bit stack or an X server

Three pieces of setup that lane never needed, and one of them was actively
harmful:

- **`dpkg --add-architecture i386`** — removed. The artifact under test is
  PE32+. On noble `wine` is a 50 kB `arch:all` metapackage depending on
  `wine64 | wine32`, and `wine64` is amd64-native, so it satisfies the
  dependency alone. Adding i386 made the following `apt-get update` pull a
  second complete set of package indices for every configured repo and dragged
  in the 32-bit wine stack.
- **`xvfb` / `xvfb-run`** — removed. The smoke is a console program that writes
  to stderr and creates no window; verified running with `DISPLAY` *and*
  `WAYLAND_DISPLAY` unset. Supplying a display was not merely redundant: it is
  what allows wine's first-run Mono/Gecko installer dialog to appear, and wine
  is installed `--no-install-recommends`, so `wine-mono`/`wine-gecko` are absent
  and wine would try to fetch them from winehq.org. With a broken binary in
  front of it, a display also lets `winedbg` sit on a crash dialog instead of
  failing — a hang rather than a red X.
- **`WINEDLLOVERRIDES="mscoree,mshtml="` and `WINEDBG_NOCRASHDLG=1`** — added,
  so that stays true regardless of what a future runner image ships.

The gate itself is unchanged and still earns its keep: a real PE32+, really
executed, asserting the known line reaches stderr. End-to-end on a cold prefix
with no display, the whole run step is **9.1 s** (34 ms of that is the
cross-compile — the Windows compile is the fastest of the four targets).

## [2.4.12] - 2026-08-30

### Fixed — `sakshi_span_enter` validated only one end of its buffer

`sakshi_span_enter` computes `offset = _sk_span_depth * 24` and writes three
`store64`s there. It checked `_sk_span_depth >= _SK_MAX_SPANS` — the upper
bound — but never the lower one. A **negative** depth therefore made `offset`
negative, and the pushes landed **before** `_sk_span_stack`, corrupting
whatever global precedes it.

Demonstrated on 6.5.36: with the depth forced to `-1`, one
`sakshi_span_enter("boom", 4)` changed the 8 bytes at
`&_sk_span_stack - 24` from `11` to a name pointer. With the guard, the same
probe leaves it untouched and the push recovers into slot 0.

Balanced single-threaded use cannot produce a negative depth — `sakshi_span_exit`
refuses to decrement below 0 — so this is defense-in-depth against the two ways
it can happen anyway:

- **Memory corruption from elsewhere in the process.** sakshi is the foundation
  every AGNOS Cyrius project includes, so it is often the first thing running
  when something else has already gone wrong. Scribbling further is the wrong
  response to a corrupt global.
- **A contract violation the library cannot enforce.** sakshi is single-threaded
  by contract (`src/lib.cyr`), but `sakshi_span_exit` is an unguarded
  read-modify-write: two threads passing the `<= 0` check together both
  decrement, leaving the depth at `-1`. The contract still stands — this just
  means breaking it costs you misattributed spans rather than a corrupted
  neighbouring global.

This is the buffer rule CLAUDE.md already mandates ("every `var buf[N]` and
`alloc(N)` verified: N is in BYTES, max access offset < N") applied to the end
that was missed. Surfaced by a samay v1.0.4 concurrency audit that was reading
sakshi's global state as a dependency.

Six regression assertions added, pinning both a `-1` and a deeply negative
depth (107 assertions total, was 101).

### Changed — toolchain pinned to cyrius 6.5.36

`[package].cyrius` was **6.5.29** against a 6.5.36 toolchain, which the compiler
warns about on every build. Re-pinned. `cyrius lib sync` reported no file
changes — the vendored snapshot was already current — so this is the pin string
only, with no vendored-code churn.

## [2.4.11] - 2026-08-19

### Changed — toolchain pinned to cyrius 6.5.29

`[package].cyrius` was **6.5.15** while the shipping toolchain is 6.5.29, the
same drift 2.4.10 fixed one cycle earlier. Re-pinned; `lib/` re-resolved.

### Fixed — a full span stack stopped all tracing without saying anything

`sakshi_span_enter` pushes onto a fixed 16-entry stack behind
`_sk_span_depth`, which is a module global and is **never reset**. On overflow
it returned `0` — the same value it returns on success — and emitted nothing.

That made the failure mode invisible in the worst way. A caller with an
unbalanced `sakshi_span_enter` / `sakshi_span_exit` pair does not lose one
span; it burns one of the 16 slots **permanently, for the life of the
process**. After 16 such calls `sakshi_span_enter` is a no-op forever and
**all span tracing silently stops**. Before that point, each leaked slot makes
the next `sakshi_span_exit` pop a frame it does not own, so span names and
elapsed times are misattributed. Nothing anywhere reports any of this.

Reported by **yukti 2.3.4**, whose P(-1) sweep found 18 unbalanced returns
across 7 functions. Measured there by reading `sakshi_span_depth()` between
calls: four error paths took the depth 0 → 4 and it never came back. Their
`udev_monitor_run` — a daemon main loop — was `enter=1, exit=0`, leaking on
its *success* path. Sixteen failed device ejects and that process has no
tracing left.

Now:

- `sakshi_span_enter` returns **0 when the span was pushed** and a **non-zero
  cumulative drop count when it was refused**, so a caller can detect it. This
  is the same convention 2.4.10 gave `sakshi_log_kv` (0 = fully emitted,
  non-zero = what did not fit). Every existing caller ignores the return, so
  it is additive information, not a break.
- The **first** drop emits a `sakshi_warn`. One-shot deliberately: a saturated
  stack means the next call saturates too, and a warning per call is its own
  log storm.

⚠ **Enter/exit pairing semantics are deliberately UNCHANGED.** A refused enter
is still refused, and `sakshi_span_depth()` behaves exactly as before — the
existing 16-deep overflow test passes untouched. There is a stronger fix in
which a refused enter is remembered and the *matching* exit is also skipped,
which would keep names and elapsed times correctly attributed for a balanced
caller that simply recurses past 16. That changes observable pairing behaviour
for unbalanced callers, and this is a foundation library included by every
AGNOS Cyrius project, so it is a **minor**, not a patch. Tracked for 2.5.0.

`_sk_spans_dropped_count()` is intentionally left unprefixed and undocumented
as public API — it exists for the test suite and for debugging lost traces.
Promoting it to a documented accessor adds public surface and is likewise
2.5.0 work.

Tests: 101 (was 96, +5). Verified to fail when it should — reverting the drop
accounting produces 3 failures.

## [2.4.10] - 2026-08-09

> This section also holds 2.4.9's notes (the two `sakshi_log_kv` fixes below),
> re-measured: 2.4.9's benchmark numbers were taken against a stale toolchain —
> see *Performance*.

### Changed — toolchain pinned to cyrius 6.5.15, and `vec` declared

The `[package].cyrius` pin was **6.5.0** while the installed compiler was
6.5.15, and the developer `lib/` was a symlink into the **6.4.49** install. So
this repo was being built and measured against a language two minors behind the
one it is folded into — which for a stdlib repo makes the test and benchmark
results describe a compiler that is not the one the artifact lands on. Pin
bumped to 6.5.15; `lib/` is now a real directory populated by `cyrius deps`,
matching what CI already produces.

`[deps].stdlib` gains **`vec`**. `lib/fmt.cyr` and `lib/bench.cyr` — both
already declared — call `vec_len` / `vec_get`, and the build emitted two
`undefined function` warnings. The stale symlink had been **masking** the gap by
exposing all 106 stdlib files instead of the 18 this project declares; a correct
lean `lib/` surfaced it immediately.

### Fixed — `sakshi_log_kv` flattened its fields before the emit hook could see them

`sakshi_set_emit_hook` is documented as the way for "downstream consumers (OTel,
custom aggregators, in-memory sinks) to receive structured events without sakshi
knowing their format". `sakshi_log_kv` defeated that: it composed
`msg + ' ' + key + '=' + value` into a 256-byte scratch **before** calling
`_sk_emit`, so a subscriber received one flat string with no way back to the
pieces. `"deploy failed reason=oom"` was indistinguishable from a message that
merely happens to contain `reason=oom`.

Reported by agnosai, whose JSON log formatter needs `reason` as its own member
and could only emit
`"message":"LLM client configured (lazy — init on first use) hoosh_url=http://…"`
where its Rust parity oracle emits a separate `hoosh_url` field.

For `SK_OUT_HOOK` the message is now passed **unflattened**, with a fields block
in the hook's sixth argument:

```
offset 0                count            (i64, >= 1)
offset 8 + i*32 + 0     key pointer
offset 8 + i*32 + 8     key byte length
offset 8 + i*32 + 16    value pointer
offset 8 + i*32 + 24    value byte length
```

`level` is the discriminator and is never ambiguous — 0-5 are log events (sixth
= 0 or a fields pointer), 10-11 are spans (sixth = the exit duration, as
before). No accessor functions are exported: adding public symbols would make
this a minor release, and the layout is four `load64`s.

⚠ **The block lives on the caller's stack and dies when the hook returns.** A
subscriber that wants to keep a field must copy the bytes, not the pointer —
the same contract `msg` has always had.

⚠ **Behaviour change for existing hook subscribers**, scoped to
`sakshi_log_kv` and to `SK_OUT_HOOK`. Every other target — stderr, file, ring,
atomic ring, UDP — still receives the composed text byte for byte, which
`tests/tcyr/sakshi.tcyr` now asserts through the ring decoder. A subscriber
that ignores the sixth argument sees `msg` without the ` key=value` tail; to
keep the old rendering, append message, space, key, `=`, value.

### Fixed — `sakshi_log_kv` truncated at 256 bytes in silence

A message plus its pair longer than the scratch was cut with no marker and no
way for the caller to know. The buffer stays fixed (this is the
zero-allocation hot path), but the loss is now reported: the return is 0 when
everything was emitted, otherwise the number of bytes that did not fit. Every
existing caller ignores the return, and 0 still means success.

### Performance

Measured on this box, **cyrius 6.5.15**, 1,000,000 iterations,
`tests/bcyr/sakshi.bcyr`. All four benchmarks are new here; the 2.4.8 column
comes from checking out `src/trace.cyr` at `55278da` and re-running the same
file, three runs each way.

| benchmark | 2.4.8 | 2.4.10 | |
|---|---|---|---|
| `log_kv_hook` | 37 ns | **25 ns** | **−34%** |
| `log_kv_hook_wide` | 132 ns | **25 ns** | **−81%** |
| `log_kv_ring` | 78 ns | 76 ns | noise — the composing path is unchanged |
| `log_kv_ring_wide` | 272 ns | 268 ns | noise |

The `_wide` pair uses agnosai's real startup line — a 21-byte message, a 9-byte
key, a 21-byte URL value — and is where the win actually lives: composition is
O(msg + key + value), so skipping it is worth more the more there is to skip.
The hook path is flat at 25 ns either way because it does one `fncall6` and
nothing else, which is exactly `hook_emit`'s cost.

⚠ An earlier draft of this table claimed **36 → 25 ns (−31%)** from a 2-byte
payload measured on the old 6.5.0 pin. Both halves were wrong: the payload was
too small to exercise the composing loop, and the toolchain was not the one this
ships against. Re-measured after the pin bump.

## [2.4.9] - 2026-08-09

Tagged and released the same day as 2.4.10. Its notes, with corrected benchmark numbers, are under [2.4.10].

## [2.4.8] - 2026-08-05

### Fixed — `_sk_fmt_int` emitted a bare `-` for `i64::MIN`

`n = 0 - n` is a no-op at `i64::MIN`: two's-complement negation of the most negative
value overflows back to itself. So `n` stayed negative, both the `n == 0` guard and the
`while (n > 0)` digit loop were skipped, and the function returned length 1 having
written only the sign byte. A valid i64 in, an unparseable token out, with no error
raised at any layer.

The sign is now a flag only — `n` is never negated. Digits are extracted from the
negative value and each digit negated (`d = n % 10; if (d < 0) { d = 0 - d; }`), with
the loop condition `!= 0` rather than `> 0`. The condition is the load-bearing half.
Truncation toward zero for negative `/` and `%` was verified on x86_64, aarch64 and the
cx bytecode backend before relying on it.

Reported against cyrius, which carries the identical defect in six of its own decimal
formatters; this is the upstream half of that sweep (cyrius 6.5.8).

## [2.4.7] - 2026-07-29

### Fixed — two internal helpers occupied cyrius overload-dispatch slots they had no relation to

`_sk_write_int` and `_sk_write_str` are buffer-append primitives ("write an
integer / a string into `buf` at `pos`, respecting `cap`, return the new `pos`").
Neither has anything to do with `_sk_write(buf, len)`, the unrelated
flush-to-output function in `output.cyr`.

But in cyrius, **`_str` / `_int` / `_cstr` are reserved overload-dispatch
suffixes**: the compiler rewrites a call `X(a, ...)` into `X_str` / `X_int` when
arg 1 is of that type and the sibling exists, and it does **not** check that the
sibling's arity matches the arguments supplied. So `_sk_write_int` and
`_sk_write_str` had claimed the dispatch slots of `_sk_write` — a 2-parameter
function — while taking 4 and 5 parameters respectively. Any
`_sk_write(someStr, ...)` or `_sk_write(someInt, ...)` whose result was assigned
would have been silently redirected into one of these, with the missing
arguments bound to garbage. The compiler emits only a warning and still produces
a binary.

Renamed to `_sk_buf_write_number` and `_sk_buf_write_string`, which carry no
reserved suffix. Both are `_`-prefixed internals and neither is `public`, so
**there is no API change** — nothing outside sakshi could name them. 12
occurrences across `src/format.cyr` and `src/output.cyr`. Both definitions now
carry a note explaining why they may not be renamed back.

**This was latent, not live**: every existing `_sk_write` call site passes a
buffer address as arg 1, so the redirect never fired. It was a landmine that
armed the moment any call site passed a `Str`- or int-typed first argument. The
same defect was *live* in bayan and forced a breaking public rename there
(bayan CHANGELOG [1.3.0]); the arity-blind dispatch itself is a cyrius bug,
filed and being fixed compiler-side.

Verified: 78 + 2 assertions pass, 0 failed. The renamed helpers format every log
line, so the suite exercises both on every emitted record.

### Changed

- Toolchain pin **6.4.49 → 6.5.0** (the released head; clears the drift warning).

## [2.4.6] - 2026-07-11

**Toolchain pin → 6.4.49** (catch-up bump). The active `cycc` had already drifted
to 6.4.49 while the manifest still pinned 6.4.26 — every build printed a
`toolchain drift` warning, now cleared. No behavior change: the only `src/` edit
is a purged dead-link comment; the distribution (`dist/sakshi.cyr`, built from
`src/lib.cyr`) links only `lib/fnptr.cyr` + `lib/atomic.cyr` from the stdlib —
both self-contained and byte-identical 6.4.26 → 6.4.49 — so the shipped code is
unchanged. (The wider test/bench graph transitively touches more stdlib, e.g.
`lib/assert.cyr` → `lib/syscalls.cyr`; all 78 + 2 cases pass green at 6.4.49.)

### Changed

- **Toolchain pin `6.4.26` → `6.4.49`.** No behavior change; `dist/sakshi.cyr`
  regenerated for the version stamp (and one purged comment). Local `./lib`
  repointed from a stale real-directory snapshot back to a symlink onto the
  6.4.49 stdlib (the gitignored convention).
- **Retired `docs/development/issues/2026-04-30-cyrius-lang-blockers.md`** and the
  roadmap's "Upstream-blocked" section. The doc had rotted into 5.x/6.1.x
  "cleared" history plus speculative rows that were never filed as issues, needed
  cyrius features that may never ship, or — like per-module log levels — were
  logger features sakshi can build itself. None were real blockers, and a stale
  doc like that just costs a future cycle re-litigating bad info. Dead references
  to it purged from `src/output.cyr` and CI comments as well.
- **Roadmap reconciled** — refreshed the status header (`v2.4.0` / pin `6.2.1` →
  `v2.4.6` / pin `6.4.49`); dropped the shipped `[P1] _sk_open O_RDWR` cleanup
  item (fixed in 2.4.5).
- Archived the resolved trace-id 128-bit W3C issue (shipped in 2.4.4) to
  `docs/development/issues/archive/`.

### Verified

- `cyrius build` (DCE) + smoke, `cyrius test` (78 + 2 pass, 0 fail), `cyrius bench`
  (all metrics within noise of the 6.4.26 baseline), `cyrius lint` (clean), and
  `dist/sakshi.cyr` in sync — all green at pin 6.4.49.

## [2.4.5] - 2026-07-08

### Fixed

- **agnos `_sk_open` folded `O_RDWR` → `AO_WRONLY`, so reads on an RDWR fd failed.**
  `src/syscalls.cyr` mapped `if ((flags & 3) != 0) { ao = ao | 0x1; }`, folding both
  `O_WRONLY` (1) and `O_RDWR` (2) to write-only and never emitting `AO_RDWR` (0x2). The
  access-mode bits are 1:1 Linux↔agnos, so they now pass through: `ao = ao | (flags & 3);`.
  Mirrors the cyrius v6.4.27 `lib/io.cyr` fix (mirshi-verified there: fixed→42, buggy→4);
  the sakshi copy is the same code path.

## [2.4.4] - 2026-07-03

### Added

- **128-bit trace-id support** (`span.cyr`). `sakshi_trace_set_128(hi, lo)` +
  `sakshi_trace_id_hi()` / `sakshi_trace_id_lo()` let a consumer preserve a full
  W3C `traceparent` 128-bit trace-id instead of folding it to 64 bits. The
  existing `sakshi_trace_set(id)` / `sakshi_trace_id()` are unchanged — a 64-bit
  id is the trace-id's low half (a 64-bit `sakshi_trace_set` now also clears the
  high half). Purely additive; no behavior change for existing callers. New
  `trace ID 128-bit` test group (+5 assertions; 78 total). Filed by daimon
  (consumer, 1.3.3 distributed tracing) — closes
  `docs/development/issues/2026-07-03-trace-id-128-bit-w3c-round-trip.md`.

## [2.4.3] - 2026-06-30

**Toolchain pin → 6.3.15** (base-stack agnos-readiness migration, tier 0 leaf). No
code change — sakshi was already agnos-portable as of 2.4.2 (the `clock.cyr`
agnos branch) and its UDP-log socket path is correctly `#ifdef
CYRIUS_TARGET_AGNOS`-guarded (returns -1 on agnos, keeps stderr). Bumped the pin
so the base security stack (sigil/libro/bote/phylax/…) can migrate onto a single
current toolchain. Verified: `src/lib.cyr` compiles clean on both host and
`--agnos` at 6.3.15 (byte-identical surface; the `vec_get`/`vec_len` warnings are
pre-existing DCE-pruned unreachables).

### Changed
- Toolchain pin `6.2.1` → `6.3.15`. No source change; dist regenerated for the
  version stamp only.

## [2.4.2] - 2026-06-25

**AGNOS clock: use `uptime_ms` directly instead of the rdtsc-TSC fast-path.**
`src/clock.cyr`'s `_sk_clock_now_ns_raw`/`_sk_clock_init` sat under `#ifdef
CYRIUS_ARCH_X86` with no agnos exclusion — and `CYRIUS_ARCH_X86` is predefined
on agnos — so on agnos the clock ran `syscall(228)` (clock_gettime, out of
agnos's frozen syscall range → garbage) and `syscall(35)` (= agnos `sysinfo`,
not nanosleep), calibrating the TSC against garbage → bogus ns scaling for
every span/trace. Fixed with an agnos branch (mirrors `chrono.cyr`):
`_sk_clock_now_ns_raw` and `_sk_now_ns` read `uptime_ms` (#40) directly
(`syscall(40) * 1e6`), and `_sk_clock_init` is a no-op sentinel on agnos. The
TSC fast-path is skipped on agnos deliberately — `uptime_ms` is ~10 ms-granular
at the 100 Hz tick, far too coarse to calibrate a GHz TSC over a short window,
so a direct (coarse but correct) read beats a garbage-calibrated TSC. x86 /
aarch64 / Windows / macOS paths are byte-identical (the change is purely
additive `#ifdef CYRIUS_TARGET_AGNOS` branches). Fixes cyrius issue
`2026-06-23-agnos-portability-sweep-residuals` (part 1). All non-agnos targets
verified byte-identical; sakshi.tcyr 73/73; agnos compiles clean.

### Fixed
- `clock.cyr`: agnos no longer calibrates the TSC against undefined syscalls
  (#228/#35) — reads `uptime_ms` (#40) directly on agnos (coarse but correct).

## [2.4.1] - 2026-06-20

**AGNOS syscall-ABI correctness — file/socket numbers + `open` ABI.** `cyrius`
predefines `CYRIUS_ARCH_X86` on *every* x86 build, AGNOS included, so the
agnos ring-3 target silently fell into sakshi's Linux x86_64 branch and called
`open` #2 / `close` #3 / `exit` #60 — on agnos those are `getpid` / `spawn` /
undefined, corrupting every file log. Source-only; Linux/macos/aarch64
behavior byte-identical.

### Fixed

- **`src/syscalls.cyr` — precedence agnos branch.** Added an
  `#ifdef CYRIUS_TARGET_AGNOS` block (`write` #1, `open` #7, `close` #6,
  `exit` #0) ahead of the Linux/aarch64 branches, which are now wrapped in
  `#ifndef CYRIUS_TARGET_AGNOS` (the always-on `CYRIUS_ARCH_X86` no longer wins
  on agnos). `_sk_open` gained an agnos path that computes the byte length and
  remaps `O_*` → `AO_*` for agnos `open(name, namelen, flags)` (mirrors
  `lib/io.cyr` `file_open`).
- **`src/output.cyr` — guarded BSD `socket`/`sendto`.** agnos has no BSD socket
  syscalls; `sakshi_output_udp` returns -1 on agnos (UDP log transport
  unavailable → caller keeps the stderr/file target) and the `sendto` site is
  excluded from the agnos build.

### Changed

- **VERSION `2.4.0` → `2.4.1`.**

## [2.4.0] - 2026-06-19

### Added

- **`sakshi_log_kv(level, msg, msg_len, key, key_len, val, val_len)` — one
  key=value context pair at a runtime-chosen level.** Composes `msg key=value`
  into a 256-byte scratch and emits **one** event through `_sk_emit`, so the
  pair reaches *every* output target (stderr / file / ring / atomic-ring / UDP /
  hook) and binary events stay intact. All lengths are explicit byte counts
  (sakshi convention — no `strlen`, no NUL requirement); truncates at 256 bytes.
  Runtime level filtering applies; the level is a runtime arg, so there's no
  compile-time per-level elision (gate at the call site with the per-level fns
  if a zero-cost path is needed). New test group `kv logging` verifies the
  composed bytes (`hi k=v`) and the runtime level gate — suite now 73/0.

  Folded from agnosys `logging.cyr` (`log_msg_kv`) in the agnosys → agnodrm
  decomposition, which makes sakshi the ecosystem logging home. The companion
  capability `log_init_from_env` was **not** ported verbatim — its
  `/proc/self/environ` parse is Linux-eccentric and has no consumer; a portable
  `getenv`-based `sakshi_init_from_env` is tracked on the roadmap (Next minor).

## [2.3.2] - 2026-06-17

Never tagged: this fix first shipped in 2.4.0.

### Fixed

- **File-output log open now uses the correct `open` flags on macOS.**
  `sakshi_output_file` (`src/output.cyr`) hard-coded the Linux flag literal
  `O_WRONLY | O_CREAT | O_APPEND = 1089`. On Darwin those bits differ (`O_CREAT`
  is `0x200` not `64`, `O_APPEND` is `0x8` not `1024`), so `1089` is the wrong
  flag set — the log file was never created and every file-output sink silently
  no-op'd on arm64-macOS. Now per-target: **`521` (0x209) on macOS, `1089`
  elsewhere**. (sakshi can't pull the stdlib's per-target `O_*` — the
  foundation-layer no-external-deps rule — so the literal branches in place.)
  Surfaced by cyrius issue `2026-06-17-io-cyr-o-flags-not-darwin-translated`;
  `tests/tcyr/sakshi_full.tcyr`'s file-output assertion now passes on arm64-macOS.

## [2.3.1] - 2026-06-17

### Fixed

- **TSC-calibration syscalls now route on macOS/Windows.** `_sk_clock_now_ns_raw`
  and the calibration `nanosleep` (both reached only on the x86 calibration path)
  used **`var`** syscall numbers (`_SK_SYS_CLOCK_GETTIME` / `_SK_SYS_NANOSLEEP`). A
  `var` does not const-fold, so the toolchain's `syscall(228)`/`syscall(35)`
  reroutes on macOS/Windows never fired — silently defeating exactly the PE
  nanosleep routing the calibration comment relied on. Both are now **literals**;
  `_sk_clock_now_ns_raw` additionally takes the GetTickCount64 return value on
  Windows (the reroute returns ms in the register, not the timespec). Linux was
  unaffected. Surfaced by cyrius issue
  `2026-06-16-var-syscall-number-defeats-macho-pe-reroute`.
- Removed the now-dead `_SK_SYS_CLOCK_GETTIME` / `_SK_SYS_NANOSLEEP` from
  `src/syscalls.cyr` (both arches); fixed the `tests/tcyr/sakshi.tcyr` nanosleep
  probe to a literal `35` and its `nap` buffer to `[16]` (was `[2]` — the
  byte-sized-array OOB the production path had already fixed).

## [2.3.0] - 2026-06-12

### Added

- **Atomic ring buffer output target (`SK_OUT_ATOMIC_RING = 5`) — interim
  unblock of the per-CPU ring (roadmap item #4).** A multi-producer,
  single-consumer (MPSC) flight-recorder ring that reuses the existing 12-byte
  binary event format and overwrite-oldest policy, but advances its write
  cursor with a single lock-free `atomic_fetch_add(event_size)` reservation
  instead of the plain ring's per-byte read-modify-write. Each producer
  reserves a disjoint byte range and fills it independently, so several threads
  may emit concurrently with no torn cursor and no lost events — built on the
  acquire-release `atomic_fetch_add` / `atomic_load` / `atomic_store`
  primitives in `lib/atomic.cyr` (x86_64 `lock xadd`, aarch64 `ldaxr`/`stlxr`).
  New public API:
  - `sakshi_output_atomic_ring()` — select the target (emits a metadata event).
  - `sakshi_aring_read_raw(dst, max_len)`, `sakshi_aring_len()`,
    `sakshi_aring_event_count()`, `sakshi_aring_clear()` — thread-safe
    (single-reader) accessors that load the cursors atomically.

  The binary layout is identical to `SK_OUT_BUFFER`, so the existing
  `sakshi_ring_decode_event` decodes either ring unchanged. **Performance:**
  the atomic writer is **~67 ns/event vs ~67 ns for the plain `SK_OUT_BUFFER`
  writer (1.0×, no contention)** — the single `fetch_add` reservation offsets
  the ~26 per-byte cursor increments it replaces, landing well inside the
  roadmap's ≤2× target. Bench: `aring_write` / `ring_write` in
  `tests/bcyr/sakshi.bcyr`, 1,000,000 iters each.

  **Limitation (documented in-source):** a bulk read taken while producers are
  mid-write may observe a partially written newest event — the reader does not
  wait for in-flight writers to drain. The flight-recorder contract is that the
  single reader runs when producers are quiesced (crash dump / debug pause).
  Full per-CPU partitioning with a commit watermark remains upstream-blocked on
  `sched_getcpu` — see
  [`issues/2026-04-30-cyrius-lang-blockers.md`](docs/development/issues/2026-04-30-cyrius-lang-blockers.md)
  item #4.

  Why minor: adds a new public output target and ring-reader API surface.
  External (dist-bundle) consumers using this target must
  `include "lib/atomic.cyr"` before `lib/sakshi.cyr`, the same way
  `sakshi_set_emit_hook` requires `lib/fnptr.cyr` (the bundle strips its own
  includes). Sibling-checkout consumers get it transitively via `src/lib.cyr`.

## [2.2.11] - 2026-06-12

### Fixed

- **`_sk_clock_now_ns_raw` timespec was undersized — the sibling the v2.2.9
  `sleep_ts` fix missed.** `_sk_clock_now_ns_raw` declared its `clock_gettime`
  output buffer as `var ts[2]`. Cyrius `var[N]` is **byte-sized**, so `[2]` =
  8 bytes — but the kernel writes a 16-byte `timespec`, and `_sk_clock_now_ns_raw`
  reads `tv_nsec` at `load64(&ts + 8)`; both ran 8 bytes past the buffer into the
  next stack local. Same class as v2.2.9's `sleep_ts[2]` → `[16]` fix, applied to
  the second `timespec` site. Fixed to `var ts[16]`. Surfaced by the cyrius
  v6.2.1 address-taken-local-array audit; latent (layout-masked) on current
  builds.

### Changed

- **`src/clock.cyr` is now single-path across all targets — the Windows PE
  special-casing is gone.** Two `#ifdef CYRIUS_TARGET_WIN` branches existed
  solely because `nanosleep(35)` returned `-ENOSYS` on PE before cyrius
  6.1.17: (1) `_sk_clock_init` used a bounded `clock_gettime` busy-spin
  instead of the portable nanosleep calibration window, and (2) `_sk_now_ns`
  sidestepped TSC calibration entirely, sourcing coarse millisecond
  timestamps from `GetTickCount64` (`syscall(228, 0, 0)`). With the 6.1.17
  pin now in place — it routes `nanosleep(35)` to `Sleep` on PE — both
  branches are removed: Linux, aarch64, AGNOS, macOS, **and Windows PE** now
  share the exact same calibrated-rdtsc path. **Windows behavior change:**
  timestamps go from `GetTickCount64` millisecond granularity to
  full rdtsc nanosecond resolution (same `_sk_ticks_to_ns` Q32 scale as
  every other target). Verified: PE smoke cross-built with `cyrius build
  --win` compiles clean (the 6.1.17 PE syscall-routing list covers both
  `35` and `228`) and the Linux suite stays 57/57.
- **cyrius pin → 6.2.1** (was 6.1.17), as part of the ecosystem-wide stdlib
  pin sweep onto the current toolchain. The unified clock path still depends on
  PE `nanosleep(35)` routing to `Sleep` (6.1.17) — 6.2.1 retains it. Verified
  green on 6.2.1: `cyrius deps` resolves cleanly, full `.tcyr` suite 57/57,
  bench 2/2.
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at v2.2.11.

## [2.2.10] - 2026-06-09

Tagged with an undated heading, which the next bump stripped. Its notes (the single-path clock, and the cyrius
6.1.17 floor) are under [2.2.11].

## [2.2.9] - 2026-06-09

### Fixed

- **`calibrate()` nanosleep timespec was undersized (roadmap P3).** The
  10 ms TSC-calibration window in `src/clock.cyr` declared its `timespec`
  as `var sleep_ts[2]`. Cyrius `var[N]` is **byte-sized** (rounded up to
  8), so `[2]` reserved only 8 bytes — the `tv_nsec` store at `+8`
  (`store64(&sleep_ts + 8, 10000000)`) landed in the *next* stack local.
  It happened to work because that store and the kernel's `nanosleep` read
  hit the same `+8` address and the adjacent slot was unused, but it was
  layout-fragile: a reordered local or future codegen change could corrupt
  it. Fixed to `var sleep_ts[16]` (two i64), so `tv_sec`/`tv_nsec` occupy
  dedicated storage. Latent on current builds — no observable behavior
  change; this is a robustness fix.

### Changed

- **`cyrius` pin bumped 6.1.16 → 6.1.17.** 6.1.17 routes `nanosleep(35)`
  to `Sleep` on Windows PE (the last sakshi syscall PE var-dispatch did not
  cover), clearing the toolchain-drift warning and unblocking the v2.2.10
  clock-path unification. No source changes in this release beyond the pin
  and the timespec fix above.
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at v2.2.9.

## [2.2.8] - 2026-06-09

### Added

- **Compile-time log-level threshold (roadmap #1, now fully shipped).**
  `#define SAKSHI_LEVEL <0..5>` before the sakshi include compiles out
  every level more verbose than the threshold in a single knob — the level
  costs zero bytes and zero cycles, not just a runtime skip. Numeric map
  (lower = higher severity): FATAL=0, ERROR=1, WARN=2, INFO=3, DEBUG=4,
  TRACE=5; e.g. `#define SAKSHI_LEVEL 3` keeps fatal..info and drops
  debug+trace. Implemented with the `#if SAKSHI_LEVEL >= n` directive
  (added to cyrius in 2.1.0 specifically for this), gated per level in
  `src/trace.cyr` and defaulted to 5 via an `#ifndef` guard, so existing
  consumers are unchanged (everything compiled in; runtime
  `sakshi_set_level` still filters). `fatal` has no threshold gate — always
  compiled in. Composes with the existing per-level `SAKSHI_DISABLE_<LEVEL>`
  flags (a disable flag always wins). Set it in source, **not** via `-D`:
  `cyrius build -D NAME` carries presence only (no integer value), and the
  directive needs a `#define NAME VALUE`. Replaces the stale `trace.cyr`
  note that claimed `#if` numeric thresholds were unavailable.
- **`tests/tcyr/level_gate.tcyr`** — regression test compiled at
  `SAKSHI_LEVEL=3` with the runtime level forced to `SK_TRACE`, so any
  suppressed emission is provably compile-time (not the runtime filter).
  Asserts error+warn+info emit, debug+trace are eliminated, and fatal
  always emits. The CI `Test` step now auto-discovers all `tests/tcyr/*.tcyr`
  (matching `scripts/test.sh`) so this runs in CI.

### Changed

- **aarch64 CI lane is now a cross-build + RUN gate.** cyrius 6.1.16
  cleared the upstream stdlib bug that crashed aarch64 binaries (the
  codegen path hit unresolved `vec_get` / `vec_len`, exit 127), which had
  held this lane at compile-only. The `build-aarch64` job now installs
  `qemu-user-static`, runs the cross-built static ELF under
  `qemu-aarch64-static`, and asserts the `sakshi smoke ok` line reaches
  stderr — the aarch64 analog of the live `build-windows`/wine gate.
  Verified locally: the aarch64 build is clean (no arity/vec warnings) and
  the binary runs under qemu, exit 0.
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at v2.2.8.

### Verified

- `cyrius build` smoke green; **full suite 60/60** (`sakshi.tcyr` 57 +
  `level_gate.tcyr` 3); bundle lint clean; PE binary still emits under
  wine; aarch64 ELF runs under qemu.

## [2.2.7] - 2026-06-09

### Fixed

- **Windows / PE output no longer silently dropped (P1) — via the clean
  upstream fix in cyrius 6.1.16.** Since v2.2.2, `src/syscalls.cyr` held
  syscall numbers in `var` slots so the arch dispatch is a value swap.
  The pre-6.1.16 Win64 PE syscall reroute (`syscall(1,…)` →
  `GetStdHandle`+`WriteFile`) only fired for a **compile-time-literal**
  number, so every sakshi I/O call (`syscall(_SK_SYS_WRITE, …)`) fell
  through to a raw, non-functional instruction and emitted **nothing** —
  no fault, exit 0. The first PE consumer (ai-hwaccel 2.3.9) shipped with
  logging silently dead. **cyrius 6.1.16 fixes this at the compiler:** it
  emits a runtime `cmp`/`jne` dispatch for non-literal PE syscall numbers
  over the Windows-routable POSIX calls (read/write/open/close/lseek/
  mmap/exit/mkdir/unlink/clock_gettime), so sakshi's portable `var`-slot
  idiom routes correctly on PE with **no sakshi-side workaround** — the
  Linux/aarch64/AGNOS/macOS paths and the Windows path now share the
  exact same source. Verified: PE binary cross-built with `cycc_win`
  emits all log/span lines under wine (was zero bytes pre-6.1.16). Full
  write-up:
  [`issues/archive/2026-06-09-windows-pe-var-syscall-no-reroute.md`](docs/development/issues/archive/2026-06-09-windows-pe-var-syscall-no-reroute.md).

### Added

- **Windows PE CI gate.** New `build-windows` lane in
  `.github/workflows/ci.yml` cross-builds the smoke program with
  `cycc_win` (DCE) and **runs it under wine**, asserting the known
  `sakshi smoke ok` line actually reaches stderr — not just "it
  compiled". This is the gate that would have caught the v2.2.6
  silent-drop regression at commit time. Unlike the aarch64 lane
  (compile-only; runtime held for qemu), the PE runtime gate is live.

### Changed

- **`cyrius` pin bumped 6.0.52 → 6.1.16.** 6.1.16 is the release that
  unblocks Windows for sakshi on two fronts: (1) it is the **first
  x86_64 tarball to actually ship `cycc_win`** (the PE cross-compiler had
  been absent from every published x86_64 tarball since cyrius 6.0.50, so
  a pinned-release install had no `~/.cyrius/bin/cycc_win` and
  `cyrius build --win` failed outright — the CI blocker); and (2) it adds
  the runtime PE dispatch of `var` syscall numbers described under Fixed.
  Verified locally on 6.1.16: `cyrius deps` clean, smoke green,
  **57/57 tests pass**, aarch64 cross-build produces a valid
  `ARM aarch64` ELF, and the PE binary **emits under wine**.
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at v2.2.7.

### Notes

- **One Windows-specific path remains, for `nanosleep` only.** 6.1.16's
  runtime dispatch covers every sakshi I/O syscall **except** `nanosleep`
  (35), which is still unrouted on PE (returns `-38`). The rdtsc clock
  calibration needs a sleep window, so on Windows `src/clock.cyr` keeps a
  single `#ifdef CYRIUS_TARGET_WIN` branch that sources timestamps from
  `GetTickCount64` (ms) instead of calibrating — coarse but monotonic and
  crash-free. Everything else uses the portable `var`-slot numbers.
- **UDP output (`SK_OUT_UDP`) remains unsupported on Windows.**
  `socket` (41) and `sendto` (44) are not routed on PE; Windows consumers
  must use the stderr or file target (both routed). Documented in
  `src/output.cyr`.

## [2.2.6] - 2026-06-03

### Changed

- `cyrius` pin bumped 6.0.1 → 6.0.52. No source changes — verified
  locally: `cyrius deps` clean, smoke green, 57/57 tests pass,
  aarch64 cross-build produces a valid `ARM aarch64` ELF.
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at v2.2.6.

## [2.2.5] - 2026-05-21

### Changed

- `cyrius` pin bumped 5.11.4 → 6.0.1. No source changes — verified
  locally: `cyrius deps` clean, smoke green, 57/57 tests pass,
  aarch64 cross-build produces a valid `ARM aarch64` ELF.
- **CI/release: `cc5_aarch64` → `cycc_aarch64`.** Cyrius 6.0 renamed
  the aarch64 backend binary; both `.github/workflows/ci.yml` and
  `.github/workflows/release.yml` now copy `cycc_aarch64` from the
  tarball top-level and the dedicated aarch64 lane verifies the new
  name. 6.0.1 still ships `cc5_aarch64` as a compat alias, but we
  track the canonical name to stay aligned with agnosys/yukti. Added
  a `cyrius --version` step to the build job to surface the resolved
  toolchain at the top of CI logs (matches agnosys posture).
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at v2.2.5.

## [2.2.4] - 2026-05-11

### Changed

- **Stdlib annotation pass**: every public fn in `src/*.cyr`
  carries a `: i64` return-type annotation. Mechanical pass
  matching cyrius's v5.11.x annotation arc; parse-only, zero
  runtime / codegen change.
- `cyrius` pin bumped 5.8.64 → 5.11.4 — required for `: i64`
  return-type syntax (v5.10.x REAL TYPE SYSTEM).
- `dist/sakshi.cyr` regenerated via `scripts/bundle.sh` at
  v2.2.4 (1133 lines). Ready for next cyrius-side fold-in slot.

### Verified

- `cyrius build programs/smoke.cyr build/sakshi-smoke`: green.

## [2.2.3] - 2026-05-05

### Changed

- `cyrius` pin bumped 5.7.48 → 5.8.64 ahead of the cyrius v5.8.65
  stdlib foldin. Sakshi is on the foldin manifest; this patch is
  the prerequisite for cyrius's `[deps].sakshi.tag` to point at
  2.2.3 in the foldin slot.
- No source changes — pure pin + version bump. `dist/sakshi.cyr`
  rebuilt at 1133 lines.

### Verified

- `cyrius test`: **57 / 57** asserts pass against cyrius 5.8.64.
- `cyrius fmt --check`: clean.

## [2.2.2] - 2026-05-01

aarch64 portability patch: arch-dispatched syscall numbers via new `src/syscalls.cyr`, plus a CI lane that cross-builds and runs the suite under qemu-user-static. Closes the v2.2.x patch lane. No breaking changes; v2.2.0 API surface is a strict subset (the new `_sk_open` and `_SK_SYS_*` are internal-only).

### Added

- **`src/syscalls.cyr`** — minimal arch-dispatched Linux syscall numbers (write, openat/open, close, nanosleep, socket, sendto, exit, clock_gettime), defined as `var` slots inside `#ifdef CYRIUS_ARCH_X86` / `_AARCH64` blocks. Avoids pulling `lib/syscalls.cyr` from cyrius stdlib (foundation-layer rule + bug-#16 enum risk for sakshi). Plus `_sk_open(path, flags, mode)` — arity-stable wrapper that calls `open` on x86_64 and `openat(AT_FDCWD, …)` on aarch64.
- **aarch64 cross-build CI lane** — new `build-aarch64` job in `.github/workflows/ci.yml`. Cross-builds smoke with `--aarch64` (DCE on), verifies `cc5_aarch64` is in the toolchain install, asserts the output is an `ARM aarch64` ELF. Compile-only — runtime execution under qemu was attempted but blocked by an upstream cyrius stdlib bug that emits unresolved `vec_get` / `vec_len` references (the compiler's own "will crash at runtime" warning is tolerable on x86 because the paths aren't reached, but on aarch64 they crash for real). Same posture as `yukti/.github/workflows/ci.yml`. Runtime aarch64 verification will land as a follow-up patch once the stdlib fix is upstream — sakshi's source is already arch-portable, this is a tooling gate.

### Changed

- **`src/clock.cyr` and `src/output.cyr`** — every inline `syscall(N, …)` migrated to `_SK_SYS_*` arch-dispatched constants (or the `_sk_open` wrapper). Pre-v2.2.2 the numbers were x86_64 literals, so cross-built aarch64 binaries would have called the wrong syscall numbers (silent UB at runtime, no warning). Now the right number is selected at compile time.
- **`tests/tcyr/sakshi.tcyr` + `tests/bcyr/sakshi.bcyr`** — same migration for the `/dev/null` open and the recalibrate test's nanosleep. Tests are now arch-portable.
- **`scripts/bundle.sh` MODULES list** — `src/syscalls.cyr` first (other modules depend on `_SK_SYS_*`).
- **`.github/workflows/ci.yml` x86 lint loop** — adds `src/syscalls.cyr`.
- **`docs/development/issues/2026-04-30-cyrius-lang-blockers.md`** — fn-body `#ifdef` entry rewritten as historical (fixed in 5.7.x). New entry on stdlib's cross-build syscall-arity warnings.

### Fixed

- **CI install picks up `cc5_aarch64`** — surfaced on the first push of v2.2.2 work: `error: compiler not found: /home/runner/.cyrius/bin/cc5_aarch64`. Cyrius 5.7.48 moved `cc5_aarch64` from `bin/` to the tarball top level; the existing `cp "$CYRIUS_DIR/bin/"*` install step silently dropped it. Both `ci.yml` and `release.yml` now copy the top-level `cc5_aarch64` explicitly after the `bin/*` copy. Same one-liner workaround as `yukti/.github/workflows/ci.yml`. Filed in the [blockers doc](docs/development/issues/2026-04-30-cyrius-lang-blockers.md); upstream fix is in cyrius's `install.sh` / next tarball.

### Notes on Cyrius 5.7.48

- **Stdlib emits 10 `syscall arity mismatch` warnings on `cyrius build --aarch64`**, irrespective of project content (reproduced with a 7-line trivial program). Line numbers track to stdlib source, not sakshi. Treated as upstream noise; the qemu CI lane is the actual aarch64 correctness validator. See blockers doc for detail.

## [2.2.1] - 2026-05-01

Internal/runtime patch: dual-define cleanup in `src/trace.cyr` (cyrius 5.7.48 fixes the fn-body `#ifdef` scope limitation that v2.1.0 worked around) and a new opt-in `sakshi_clock_recalibrate()` for long-running consumers. No breaking changes; v2.2.0 API surface is a strict subset.

### Added

- **`sakshi_clock_recalibrate()`** — re-runs the calibration loop (one nanosleep + two `clock_gettime` syscalls, ~10 ms on x86_64; instant `mrs CNTFRQ_EL0` read on aarch64) and refreshes `_sk_tsc_freq_hz` / `_sk_tsc_scale`. Returns the new freq in Hz. Useful for processes with > ~1 hour uptime where TSC drift relative to `MONOTONIC_RAW` becomes measurable. Hot path stays syscall-free — recalibration is consumer-driven, not automatic. Single-threaded contract; callers must serialize with `_sk_now_ns` users. 4 new test assertions in `tests/tcyr/sakshi.tcyr` (recalibrate freq plausibility, ≤1% drift from initial calibration on the same host, scale still set after recalibrate). Suite size: 53 → 57 tests.

### Changed

- **`src/trace.cyr` simplified** — each public log fn (`sakshi_fatal` / `_error` / `_warn` / `_info` / `_debug` / `_trace`) is now a single definition with `#ifndef SAKSHI_DISABLE_<LEVEL>` guarding the `_sk_log` call inside the body. The v2.1.0 dual-define-at-module-scope pattern (one fn for enabled, one stub for disabled) is gone — cyrius 5.7.48 evaluates user-macro `#ifdef` / `#ifndef` correctly inside fn bodies, verified via probe. Source file shrinks 64 lines → 47 lines, behavior preserved (DCE-confirmed: `cyrius build -D SAKSHI_DISABLE_TRACE -D SAKSHI_DISABLE_DEBUG` produces a 64-byte-smaller binary, matching the gated-out `_sk_log` call sites).

### Notes on Cyrius 5.7.48

- **User-macro `#ifdef` inside fn body works** (probe in v2.2.1). The v2.1.0 audit note was correct for 5.5.11 but no longer applies on 5.7.48 — both arch macros (`CYRIUS_ARCH_X86` / `_AARCH64`) and arbitrary user-defined defines (`SAKSHI_DISABLE_TRACE` etc.) gate code correctly when the directive sits inside a fn body. The v2.2.1 trace.cyr cleanup relies on this.

## [2.2.0] - 2026-04-30

Cycle-counter timestamps (roadmap #5 done). `_sk_now_ns` no longer goes through the kernel — `rdtsc` (x86_64) / `mrs cntvct_el0` (aarch64) + a calibrated Q32 mul-shift converts ticks → nanoseconds in ~22 ns. Public API surface is unchanged.

### Added

- **`src/clock.cyr`** — new internal module owning cycle-counter timestamps. Public-internal API: `_sk_now_ticks()`, `_sk_clock_init()`, `_sk_ticks_to_ns(ticks)`, `_sk_now_ns()`. Lazy first-call init: `_sk_now_ns` triggers `_sk_clock_init` on first call (CPUID feature check + 10 ms calibration on x86_64; CNTFRQ_EL0 read on aarch64). Subsequent calls are pure inline asm + arithmetic, no syscalls.
- **`tests/tcyr/sakshi.tcyr` clock test group** — 8 new assertions: TSC freq plausibility (500 MHz < freq < 10 GHz), Q32 scale populated, monotonicity over 1000 raw `_sk_now_ticks()` reads, ticks → ns scale agrees with `nanosleep(10 ms)` to within ±2 ms, init idempotency. Suite size: 45 → 53 tests.
- **`tests/bcyr/sakshi.bcyr :: clock_now_ticks` bench** — raw rdtsc cost.

### Changed

- **`_sk_now_ns()` perf: 373 ns → 22 ns** on x86_64 Linux (5.7.48). Cascading wins on the hot path: `hook_emit` 398 ns → 26 ns (15× faster, dominated by the now-cheap timestamp), `trace_info` 924 ns → 578 ns (saves the full 346 ns of timestamp cost). `span_cycle` reports 1 µs which is the bench reporting-resolution floor — actual is sub-µs. `err_*` benches unchanged (no timestamp dependency).
- **Tick origin shift (visible-but-non-breaking).** v2.2.0 timestamps count from the host's TSC origin (boot or vendor-defined); v2.1.x counted from `CLOCK_MONOTONIC_RAW` epoch. Magnitudes differ; monotonicity, ns scaling, and event ordering are preserved. Span elapsed (`t_exit - t_enter`) is unaffected because both endpoints share the new origin. Consumers comparing absolute timestamps across a 2.1 → 2.2 boundary will see a one-time jump.
- **`_sk_now_ns` migrated** from `src/format.cyr` to `src/clock.cyr`. `src/lib.cyr` includes `clock.cyr` first (other modules depend on it). `scripts/bundle.sh` `MODULES` list updated; `dist/sakshi.cyr` regenerates clean.
- **`.github/workflows/ci.yml`** — lint loop adds `src/clock.cyr`.
- **`docs/development/roadmap.md`** — roadmap #5 moved to Completed (v2.2.0). Roadmap #4 status revised: half-unblocked on 5.7.48 (atomics shipped via `lib/atomic.cyr`); per-CPU partitioning still blocked on `sched_getcpu` / `getcpu` syscall wrappers. Audit-point header updated to 5.7.48.

### Fixed

- **`scripts/version-bump.sh`** — `sed`'s `/PATTERN/i` was inserting the new "## [VERSION] - Unreleased" stub before **every** existing `## [` heading instead of just the first, multiplying duplicates on each call. Two prior bumps (2.1.0 → 2.1.1, 2.1.1 → 2.2.0) left 35 orphan stubs in `CHANGELOG.md`. Now uses a one-shot insertion before the first heading and strips any pre-existing duplicate stubs as a sweep.

### Notes on Cyrius 5.7.48

- **`#ifdef CYRIUS_ARCH_X86` / `_AARCH64` works inside fn bodies** for both `asm` blocks and ordinary cyrius statements (verified on 5.7.48 with a test probe). The v2.1.0 audit note about fn-body `#ifdef` being silently no-op'd applied to user-defined macros (`SAKSHI_DISABLE_<LEVEL>`); arch macros gate correctly. The user-macro case has not been re-verified in v2.2.0 — `SAKSHI_DISABLE_<LEVEL>` still uses the dual-define workaround.
- **Inline-asm local-store pattern is safe across includes.** `src/clock.cyr` follows the same `[rbp-N]` / `[x29-N]` store pattern used in `lib/atomic.cyr` and `lib/fnptr.cyr`. The known cyrius include-boundary store bug only affects writes through caller-supplied pointers and does not apply here.

## [2.1.1] - 2026-04-30

Toolchain bump only. No source changes. 2.1.0 API surface unchanged.

### Changed

- **Toolchain bumped to Cyrius 5.7.48** (from 5.5.11). `.cyrius-toolchain` and `cyrius.cyml` updated. Lint clean, all 45 tests pass, `dist/sakshi.cyr` regenerates byte-identical from `src/`. Bench numbers improve broadly on the 5.7.x compiler — `trace_info` 924 ns, `hook_emit` 398 ns, `span_cycle` 1 µs, `timestamp` 373 ns, `err_with_ctx` 8 ns, `err_unpack` 16 ns. The roadmap notes about `#if <int-expr>`, `__MODULE__`/`__FILE__`, and the in-fn-body `#ifdef` scope limitation remain unchanged on 5.7.48; no item moves from blocked to unblocked with this bump.


## [2.1.0] - 2026-04-20

Toolchain bump, subscriber-hook API (roadmap #7 done), compile-time level disables (roadmap #1 partial), span-path perf fix, housekeeping. No breaking changes — 2.0.0 API surface is a strict subset of 2.1.0.

### Added

- **`sakshi_set_emit_hook(fp)` / `sakshi_clear_emit_hook()`** — subscriber-vtable output target (`SK_OUT_HOOK = 4`). Closes roadmap item #7. Hook signature is `fn(ts, level, category, msg, msg_len, elapsed_ns)` and covers both log and span events (span enter/exit use level `SK_SPAN_ENTER` / `SK_SPAN_EXIT`; log events use `elapsed_ns = 0`). Dispatch goes through `lib/fnptr.cyr`'s `fncall6`; external consumers of `dist/sakshi.cyr` must `include "lib/fnptr.cyr"` before the sakshi include (the bundle strips its own includes). In-benchmark cost: **1 µs per event** when routed to a no-op hook — faster than the stderr path (2 µs) because the hook bypasses text formatting and the write syscall. `tests/tcyr/sakshi.tcyr` now has a 10-assertion hook regression.
- **`SAKSHI_DISABLE_FATAL` / `_ERROR` / `_WARN` / `_INFO` / `_DEBUG` / `_TRACE` compile-time defines** — partially unblocks roadmap item #1. `cyrius build -D SAKSHI_DISABLE_TRACE` replaces the corresponding public fn's body with an early return so per-call cost drops from ~1–2 µs to the overhead of an empty fn. Binary-size savings only appear when consumer code also drops the call site (DCE then removes the stub). `#if <expr>` numeric thresholds are still absent from cyrius 5.5.11, so we use one flag per level rather than `SAKSHI_LEVEL=<n>`.
- **Span bench** (`tests/bcyr/sakshi.bcyr :: span_cycle`) and **hook bench** (`hook_emit`). `span_cycle` lands at 4 µs (enter + exit), down from ~6 µs pre-fix. `hook_emit` is 1 µs.
- **`OutputTarget::SK_OUT_HOOK = 4`** — new enum variant.

### Changed

- **Toolchain bumped to Cyrius 5.5.11** (from 5.1.13). `.cyrius-toolchain`, `cyrius.cyml`, `lib/` symlink all moved. Cyrius 5.5.2's enum-constant fold inlines `SK_*` / `ERR_CAT_*` values at call sites; `err_with_ctx` max tightened from 12 → 7 ns as a side effect. The stale "cyrius 5.1.10" self-report noted in our 2.0.0 Known issues is resolved upstream.
- **Centralized timestamp on span + emit paths** (`src/span.cyr`, `src/output.cyr`). `sakshi_span_enter` / `_exit` were each doing two `_sk_now_ns` syscalls (one in the caller, another inside `_sk_emit_span`). Refactor: caller reads the clock once, passes `ts` through `_sk_emit_span(ts, ...)` → `_sk_write_ring_event(ts, ...)` / `_sk_write_udp_event(ts, ...)`. Saves ~1 µs per span event on x86_64 Linux (one syscall at ~1 µs each).
- **`src/trace.cyr`** — `_sk_log_level` default now `SK_INFO` instead of magic `3`; doc comment explains the dual-definition gate pattern forced by the preprocessor-in-fn-body limitation (see Notes on Cyrius 5.5.11).
- **`src/output.cyr`** — `_sk_output_target` default now `SK_OUT_STDERR` instead of magic `0`. New `include "lib/fnptr.cyr"` at the top (needed by the hook dispatch; external bundle consumers inherit this requirement).
- **`src/lib.cyr`** — API listing adds `sakshi_set_emit_hook`, `sakshi_clear_emit_hook`; usage comment now lists the two canonical include forms.
- **`docs/development/roadmap.md`** — post-v1.0 table rewritten with evidence per row and an "Unblocks when" column pointing at the specific Cyrius feature needed.

### Fixed

- **`scripts/version-bump.sh`** — was `sed`-patching `cyrius.toml` (stale path from before the 2.0.0 flatten). The manifest version was silently skipped on every bump since 2.0.0. Now targets `cyrius.cyml`.

### Removed

- **Historical v0.9.2 → v0.9.3 log-level renumber note** in `src/trace.cyr`. Stale; the CHANGELOG owns it.

### Notes on Cyrius 5.5.11

- **Preprocessor scope**: `#ifdef` / `#ifndef` are only evaluated at module scope in 5.5.11 — a guard placed inside a fn body does nothing. The `SAKSHI_DISABLE_<LEVEL>` pattern therefore dual-defines each public `sakshi_<level>` at outer scope. Worth filing upstream; failure mode is silent (no diagnostic).
- **Inline-asm include-boundary bug** ([cyrius/docs/development/issues/inline-asm-stores-silently-drop-when-fn-included.md](https://github.com/MacCracken/cyrius)): scoped to stores through caller-supplied pointers. fnptr.cyr (used by the hook) stores only to `[rbp-N]` locals and is safe. rdtsc-based timestamps (roadmap #5) follow the same pattern and are now mechanically unblocked; landing deferred to 2.2.0 / 2.3.0 pending a calibration policy.


## [2.0.0] - 2026-04-16

Flat patra-style refactor. **Breaking** — the hand-maintained `sakshi.cyr` (slim) and `sakshi_full.cyr` (full) bundles at the repo root are gone. Consumers include `src/lib.cyr` directly, or pull the generated `dist/sakshi.cyr` single-file bundle. Scaffold also modernized to match the AGNOS first-party template (Ark reference).

### Breaking

- **Removed root-level `sakshi.cyr` and `sakshi_full.cyr`**. Replace any `include "sakshi.cyr"` or `include "sakshi_full.cyr"` with either:
  - `include "src/lib.cyr"` — modular source, recommended for consumers that live alongside sakshi (Cyrius stdlib, sibling crates).
  - `include "dist/sakshi.cyr"` — single-file bundle, recommended for external consumers that pull sakshi via `[deps.sakshi] modules = [...]`.
  The public API is unchanged (same function names, same signatures); only the include path moves. The slim profile is retired — DCE (`CYRIUS_DCE=1`) prunes unused surface to roughly the same size.
- **Test layout reorganized** to `tests/tcyr/` and `tests/bcyr/` (patra convention). `tests/test_sakshi.tcyr` (slim-only coverage, fully subsumed by full) is removed; `tests/test_sakshi_full.tcyr` moves to `tests/tcyr/sakshi.tcyr`. `benches/sakshi.bcyr` moves to `tests/bcyr/sakshi.bcyr`; the top-level `benches/` directory is removed.

### Changed

- **Manifest migrated `cyrius.toml` → `cyrius.cyml`** — adds `cyrius = "5.1.13"` pin, `[build]` (entry=`programs/smoke.cyr`, defines=`SAKSHI_SMOKE`), and `[deps].stdlib` list.
- **Toolchain bumped to Cyrius 5.1.13** — `.cyrius-toolchain` updated from 5.1.1. Tests and benchmarks verified on the new toolchain (err_new 6ns, err_unpack 11ns — unchanged from 1.0.0 baseline).
- **CI workflow rewritten** — reads `.cyrius-toolchain` at runtime (was hardcoded `CYRIUS_VERSION: 3.2.6` env — stale). Adds `cyrius deps`, per-file `cyrius lint`, `CYRIUS_DCE=1 cyrius build` + smoke run, `cyrius test tests/tcyr/sakshi.tcyr`, and `cyrius bench tests/bcyr/sakshi.bcyr`. Security scan and docs job retained.
- **Release workflow** — runs the same DCE build + smoke as CI before packaging, and verifies `cyrius.cyml` version matches the tag (in addition to `VERSION`).

### Added

- **`programs/smoke.cyr`** — minimal end-to-end smoke program. Includes `src/lib.cyr`, exercises `set_level` / `info` / `span_enter` / `err_new` / `span_exit`. Built in CI with `CYRIUS_DCE=1` to validate the library compiles cleanly, DCE prunes unused surface, and the public API is consumable from a downstream project.
- **`scripts/bundle.sh`** — generates `dist/sakshi.cyr` from `src/*.cyr`, matching the patra bundling pattern. CI regenerates and diffs against the committed `dist/sakshi.cyr` to catch drift between `src/` and the bundle.
- **`fuzz/` directory** — placeholder for fuzz harnesses (patra-style layout). Empty in 2.0.0; populated in a follow-up.

### Removed

- **`src/config.cyr` + `sakshi.toml`** — the `#ref "sakshi.toml"` compile-time configuration mechanism never actually resolved under `cyrius check` / `build` / `test` on the 5.x toolchain. Previous tests only passed because they included the root bundles, which bypassed `config.cyr` entirely and used hardcoded defaults. Moving tests onto `src/lib.cyr` surfaced the dead path. Defaults (log level INFO = 3, output target stderr = 0) are baked into `src/trace.cyr` and `src/output.cyr` at their declaration sites — the runtime behavior is identical to the previous default-only configuration. Roadmap item #1 now tracks a `#define`-based replacement via `cyrius.cyml` `defines`.

### Fixed

- **`docs/architecture/overview.md`** — trace module description now lists `fatal` alongside `error/warn/info/debug/trace` (added in v0.9.3).
- **`src/span.cyr` doc-comment indentation** — normalized via `cyrius fmt` (code-example lines inside the `defer { … }` usage block were at column 1; `cyrfmt` expects them indented to match their enclosing block).

### Known issues

- The Cyrius 5.1.12 and 5.1.13 release tarballs' `cyrius` binary internally self-reports as `cyrius 5.1.10` when invoked with `cyrius version`. The tarball contents are correct; the stale version string is an upstream release-script bug in the Cyrius toolchain, not sakshi. Pinning by tarball name (`.cyrius-toolchain = 5.1.13`) still resolves the right artifact.


## [1.0.0] - 2026-04-16

**Stable release.** Zero-alloc tracing, error handling, and structured logging for the Cyrius ecosystem. Ships as part of Cyrius stdlib since v5.1.1.

### Changed

- **Toolchain pinned to Cyrius 5.1.1** — stdlib integration verified (bundled sakshi 0.9.3, log.cyr level mapping fixed, output routing fixed, sakshi_sakshi.cyr duplicate removed)
- **54 tests passing** — 19 slim profile, 35 full profile

### Summary since v0.5.0

- 6 log levels: FATAL, ERROR, WARN, INFO, DEBUG, TRACE
- Packed i64 error codes with 32-bit context field (8 categories, 8 codes)
- 16-deep span stack with nanosecond timing and trace ID correlation
- 4 output targets: stderr, file, 4KB ring buffer, UDP
- Self-describing binary format with metadata event
- Security audited (11 findings, all resolved)
- Zero heap allocation, zero external dependencies


## [0.9.3] - 2026-04-15

### Breaking

- **Log level enum renumbered** — `SK_FATAL=0` added, all existing levels shifted +1. `SK_ERROR` is now 1 (was 0), `SK_WARN` is 2 (was 1), `SK_INFO` is 3 (was 2), `SK_DEBUG` is 4 (was 3), `SK_TRACE` is 5 (was 4). Default log level updated to 3 (INFO). Consumers using enum names (`SK_INFO`, etc.) need only recompile — no source changes required. Consumers using hardcoded numeric values must update them.
- **Ring buffer metadata event** — `sakshi_output_buffer()` now emits a metadata event (level=0xFF) as the first event when ring buffer output is activated. Consumers reading raw ring data should skip or handle events with level 255. `sakshi_ring_event_count()` includes this event in the count.

### Added

- **`SK_FATAL` log level** — new most-severe level (value 0). `sakshi_fatal(msg, msg_len)` API. Always emitted at any log level setting. `_sk_level_str` outputs "FATAL". (`src/trace.cyr`, `src/output.cyr`, `sakshi.cyr`, `sakshi_full.cyr`)
- **Trace ID correlation** — `sakshi_trace_set(id)` / `sakshi_trace_id()` API for stamping a u64 correlation token across spans and events. Zero-alloc, single global. (`src/span.cyr`, `sakshi_full.cyr`)
- **Binary format metadata event** — ring buffer init emits a self-describing header: format version (1), header size (12), magic ("sakshi"). Level 0xFF marker. Enables offline tooling to validate format without hardcoding layout. (`src/output.cyr`, `sakshi_full.cyr`)
- **`.cyrius-toolchain`** — toolchain pinned to 4.10.3 (latest stdlib). Lib symlink updated from Cyrius 2.2.0.

### Changed

- **Performance: eliminated double timestamp on text path** — `_sk_fmt_line` and `_sk_fmt_span` now accept a pre-captured timestamp parameter instead of calling `_sk_now_ns()` internally. Saves one `clock_gettime` syscall per text event. (`src/format.cyr`, `src/output.cyr`, `sakshi.cyr`, `sakshi_full.cyr`)
- **Performance: ring buffer header write** — replaced 12 individual `_sk_ring_put` function calls with stack-build + byte-copy loop. Eliminates function call overhead for header construction. (`src/output.cyr`, `sakshi_full.cyr`)
- **Performance: `_sk_memcpy` 8-byte bulk copy** — uses `store64`/`load64` for aligned 8-byte chunks, byte loop for remainder. ~8x faster for larger payloads. (`src/format.cyr`, `sakshi_full.cyr`)


## [0.9.2] - 2026-04-15

### Security

- **SA-004 (HIGH): Ring decode msg_len sanity guard** — `sakshi_ring_decode_event` now rejects events with `msg_len > 4084` (max message that fits in a 4KB ring buffer). Prevents misaligned decode chains from corrupted ring data. (`src/output.cyr`, `sakshi_full.cyr`)
- **SA-007 (MEDIUM): fd validation in `sakshi_set_output_fd`** — rejects negative file descriptors, returns -1 on invalid input. Prevents silent log loss from bad fd. (`src/output.cyr`, `sakshi.cyr`, `sakshi_full.cyr`)
- **SA-010 (LOW): `clock_gettime` return check** — `_sk_now_ns()` now checks syscall return value and falls back to 0 on failure. (`src/format.cyr`, `sakshi.cyr`, `sakshi_full.cyr`)

### Fixed

- **SA-009: Removed dead `_sk_strlen`** — unused function removed from `src/format.cyr` and `sakshi_full.cyr`. Eliminates unbounded loop on non-null-terminated input risk.

### Added

- **Constraints documentation** — all public API headers (`lib.cyr`, `sakshi.cyr`, `sakshi_full.cyr`) now document: single-threaded only, UDP unencrypted/unauthenticated, 292-year timestamp overflow limit
- **UDP security warning** — `sakshi_output_udp` function comments warn that transport is unencrypted

### Changed

- All 7 deferred items from 2026-04-15 security audit resolved


## [0.9.1] - 2026-04-15

### Security

- **SA-001 (CRITICAL): UDP header msg_len unclamped** — `_sk_write_udp_event` wrote the original unclamped `msg_len` into the binary packet header while clamping only the memcpy. A receiver decoding the packet would read past the payload. Fixed: header now contains the clamped value. (`src/output.cyr`, `sakshi_full.cyr`)

### Fixed

- **`_sk_apply_config` now applies output target** — `config.cyr` was loading `sk_cfg_output_target` from `sakshi.toml` but never applying it at init. Output target config is now honored.
- **Slim profile `_sk_file_fd` init** — initialized to `-1` instead of `0` (stdin). `sakshi_output_file_close` also resets to `-1`. Prevents accidental write to fd 0 if close was called without a prior open.

### Added

- **Security audit** — `docs/audit/2026-04-15-audit.md` — 11 findings (1 CRITICAL, 3 HIGH, 4 MEDIUM, 3 LOW), CVE/0day pattern review against 7 known attack classes
- **Test coverage** — level filtering (debug/trace suppressed at INFO), TRACE level, `sakshi_set_output_fd` redirect, error edge cases (max values, overflow clamping) in slim test; span overflow (16-deep fill + reject 17th), level filtering, fd redirect in full test
- **API contract documentation** — `sakshi_ring_read_raw` (caller buffer responsibility), `sakshi_output_file` (trusted path only), `_sk_fmt_int` (24-byte minimum buffer)

### Changed

- **CLAUDE.md** — aligned with agnosticos first-party standards template (P(-1), work loop, security hardening, closeout pass processes)
- **Roadmap** — added v0.9.1 security follow-up milestone (7 deferred items), updated v1.0.0 prerequisites
- **Architecture docs** — fixed stale references: "serial" → "stderr", removed phantom `[module]` trace field, corrected `sakshi_error` → `sakshi_err_new`


## [0.9.0] - 2026-04-09

### Changed
- **Cyrius 3.2.6** — toolchain pinned to v3.2.6 (composable `#derive(Serialize)`, json_parse fix)
- **Modular src/ constants → enums** — `format.cyr`, `span.cyr`, `output.cyr` converted `var` constants to `enum` types, eliminating 5 global variable slots (matches distribution profile pattern)
- **Slim profile refactored** — `sakshi.cyr` now uses `_sk_level_str` helper and `_sk_fmt_line` formatter, matching full profile structure
- **`defer` pattern documented** — `span.cyr` documents recommended `defer { sakshi_span_exit(); }` usage for guaranteed span cleanup (Cyrius >= 3.2.0)


## [0.8.2] - 2026-04-09

Never tagged: this change first shipped in 0.9.0.

### Changed
- Cyrius toolchain pinned to v3.2.5 (cc3 compiler, minimum version)

## [0.8.1] - 2026-04-09

### Fixed

- Formatting fixes to distribution lib files


## [0.8.0] - 2026-04-09

### Changed

- **Cyrius 3.2.0** — upgraded compiler target from 2.7.2 to 3.2.0
- **Slim profile uses enums** — `sakshi.cyr` constants converted from `var` declarations to proper `enum` types, matching the full profile (bug #16 workaround removed)
- **`match` for level dispatch** — replaced `if` chains with `match` expressions in both distribution profiles and modular source
- **`_sk_level_str` helper** — centralized level-to-string mapping (full profile + modular src) using `match`, covers log levels + span actions


## [0.7.0] - 2026-04-08

### Added

- **Full profile test suite** — `tests/test_sakshi_full.tcyr` (28 assertions: spans, ring buffer, binary decode, edge cases)
- **Benchmarks** — `benches/sakshi.bcyr` (err_new 6ns, err_with_ctx 7ns, err_unpack 13ns, timestamp 430ns, trace_info 1us, trace_filtered 7ns)
- **Vidya entry** — `content/tracing/` topic with concept.toml (4 best practices, 4 gotchas, 3 performance notes with evidence) and runnable cyrius.cyr

### Fixed

- Cyrius bug #16 resolved in Cyrius 2.2.0 — enums no longer shift data section layout; full profile works without var workaround
- CI pinned to Cyrius 2.2.0


## [0.5.0] - 2026-04-08

### Added

- **error.cyr** — packed i64 error codes with 32-bit context field
  - `sakshi_err_new(code, category)` — pack code + category
  - `sakshi_err_with_ctx(code, category, context)` — pack with caller-defined context (source hash, span ID)
  - `sakshi_err_at_span(code, category)` — auto-fill context with current span depth
  - `sakshi_err_code`, `sakshi_err_category`, `sakshi_err_context` — extractors
  - `sakshi_is_err`, `sakshi_is_ok` — predicates
  - 8 error categories: syscall, io, parse, config, runtime, alloc, net, auth
  - 8 common error codes: ok, unknown, invalid, not_found, permission, timeout, overflow, busy
- **trace.cyr** — 5 log levels (error/warn/info/debug/trace) with runtime level filtering
  - `sakshi_error`, `sakshi_warn`, `sakshi_info`, `sakshi_debug`, `sakshi_trace`
  - `sakshi_set_level`, `sakshi_get_level`
  - Monotonic nanosecond timestamps on all events
- **span.cyr** — function enter/exit tracking with nanosecond timing
  - `sakshi_span_enter`, `sakshi_span_exit`, `sakshi_span_depth`
  - 16-deep fixed span stack (384 bytes, no heap)
- **output.cyr** — 4 output targets with unified dispatcher
  - **stderr** (default) — `sakshi_set_output_fd`
  - **file** — `sakshi_output_file` / `sakshi_output_file_close` (append mode)
  - **ring buffer** — 4KB power-of-2 circular buffer, binary events, overwrite-oldest policy. `sakshi_output_buffer`, `sakshi_ring_read_raw`, `sakshi_ring_len`, `sakshi_ring_clear`, `sakshi_ring_event_count`, `sakshi_ring_decode_event`
  - **UDP** — `sakshi_output_udp` / `sakshi_output_udp_close` / `sakshi_ipv4` (sendto-based)
  - `sakshi_set_output` — switch targets at runtime
  - `_sk_emit` dispatcher: binary format for buffer/UDP, text format for stderr/file
- **format.cyr** — zero-alloc internal formatting
  - Monotonic timestamps via `clock_gettime(CLOCK_MONOTONIC_RAW)`
  - 12-byte binary event header (`u64 timestamp`, `u8 level`, `u8 category`, `u16 msg_len`) — ~340 events in 4KB ring buffer
  - Text formatter: `[timestamp] [LEVEL] msg\n` for human-readable targets
- **config.cyr** — `#ref "sakshi.toml"` compile-time configuration (log level, output target)
- **lib.cyr** — single-include public API with auto-init
- **sakshi.toml** — default config file with documented options
- Test program: `programs/test_sakshi.cyr`
