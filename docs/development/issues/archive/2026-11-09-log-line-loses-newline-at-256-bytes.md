# A log line that fills its buffer loses its newline, so the next record runs onto it

**Filed:** 2026-11-09 (from hoosh 2.11.1, cyrius 6.7.18, sakshi 2.5.10 as vendored in `lib/sakshi.cyr`)
**Severity:** Low–Medium. There is no memory-safety problem: every write stays inside the buffer. But the output is
wrong, silently. Two records come out as one line, which breaks every line-oriented reader of the log: `grep`,
journald, log shippers, and anything that splits on `\n`. The message is also cut with no marker.
**Status:** RESOLVED in sakshi **2.6.0** (cyrius 6.7.18). `_sk_fmt_end` (`src/format.cyr`) now ends every text
line. Content that leaves room gets its newline as before, so a line that fits is byte-identical to 2.5.10's. Content
that reaches the end of the buffer is cut to exactly `cap` bytes ending in `...\n`: the cut is marked, and the next
record starts on its own line. All three sites use it: `_sk_fmt_line`, `_sk_fmt_span` (with and without the elapsed
suffix) and `sakshi_ring_decode_event`. The buffer stays 256 bytes. This filing's repro now prints four lines (256,
33, 256 and 38 bytes with their newlines) where 2.5.10 printed two. Pinned by `sakshi.tcyr`'s group "a text line that
fills its buffer keeps its newline": lines of cap - 1, cap, cap + 1 and 300 bytes, an over-long ENTER, an EXIT that
fits at cap - 1 and one that does not, and decodes into 24-, 23-, 2- and 0-byte destinations. Reverting the guard
fails 34 of its rows. See CHANGELOG [2.6.0].
**Component:** `src/format.cyr`: `_sk_fmt_line` (line 111) and `_sk_fmt_span` (line 137). Their callers in
`src/output.cyr` pass a 256-byte stack buffer (`var buf[256]` at lines 700 / 704 and 727 / 728).
`sakshi_ring_decode_event` (`src/output.cyr:202`) has the same pattern with a caller's `dst_cap`.
**sakshi's role:** the fix owner. The formatter decides what is cut, and no consumer can restore the newline.
**Repos:** hoosh 2.11.1 (`src/lib/config.cyr`, the tentib model's load log line).

## Summary

The text formatters write the timestamp, the level, then the message, each guarded by `pos < cap`, and finally the
newline, under the same guard:

```cyr
# src/format.cyr:127-130, _sk_fmt_line. The same newline guard is at :167 (_sk_fmt_span)
# and src/output.cyr:259 (sakshi_ring_decode_event).
    pos = _sk_buf_write_string(buf, pos, cap, msg, msg_len);

    # newline
    if (pos < cap) { store8(buf + pos, 10); pos = pos + 1; }
```

When the message fills the buffer, `pos == cap` by the time the newline is reached, so it is skipped. The line is
written without it, and the next record is appended to the same line. With `[timestamp] [INFO] ` taking about 26
bytes, any message over about 230 bytes triggers it.

## Reproduction

Built against `dist/sakshi.cyr` 2.5.10 from sakshi's repo root (`cyrius build repro.cyr repro`):

```cyr
include "dist/sakshi.cyr"

fn main(): i64 {
    alloc_init();
    var long = alloc(301);
    var i = 0;
    while (i < 300) { store8(long + i, 120); i = i + 1; }   # 300 x 'x'
    store8(long + 300, 0);
    sakshi_info(long, 300);
    sakshi_info("next line", 9);
    sakshi_span_enter(long, 300);
    sakshi_info("after the span", 14);
    return 0;
}
var r = main();
syscall(SYS_EXIT, r);
```

Four records come out as **two** lines, of 290 and 295 bytes (`x` runs abridged):

```
[371994366032801] [INFO] xxxx…xxxx[371994366039314] [INFO] next line
[371994366040716] [ENTER] xxxx…xxxx[371994366042750] [INFO] after the span
```

## Impact, concretely

hoosh logs a model's load with its file path, which is the operator's to choose. With a path of about 100 bytes, its
2.11.1 log line read:

```
config: tentib model loaded: /tmp/…/live/model.tpk, context 25 tokens, byte vocabulary declared, 732136 bytes of model memory (the replaced model's,[370682068697950] [INFO] signal: config reloaded
```

The memory figure's qualifier is cut mid-word, and the next record, the reload's own confirmation, is lost into the
same line. Any consumer that logs an operator-supplied string (a path, a URL, a header, an error from a peer) can hit
this, and the 256-byte buffer is not documented as a limit.

The 2.4.9 fix for `sakshi_log_kv` (`archive/2026-08-08-emit-hook-loses-structured-fields.md`) made that path report
truncation. The plain line and span paths still cut silently, and drop the newline as well.

## What hoosh did meanwhile

hoosh 2.11.1 splits its load message into two lines: the path alone, then a fixed-length line with the context,
vocabulary and memory. Its other long lines are unchanged, and a path over about 200 bytes still overflows the first
line.

## Suggested direction (sakshi's call, not a demand)

- **Reserve the last byte for the newline.** Write the content against `cap - 1`, then always write `\n` when
  `cap >= 1`. A line that fits is byte-identical to today's; a line that does not becomes exactly `cap` bytes ending
  in `\n`.
- **Optionally, mark the cut,** for example by overwriting the last three content bytes with `...` when the message
  did not fit. A reader then knows it is not the whole message.
- **Apply the same change to all three sites:** `_sk_fmt_line`, `_sk_fmt_span` (with and without the elapsed suffix),
  and `sakshi_ring_decode_event` (its `dst_cap` is the caller's, so a small `dst` hits it sooner).
- **A larger stack buffer** (512, 1024) moves the threshold but does not fix the bug. If it changes at all, it should
  change alongside the fix.

Tests that would pin it:
- a line of exactly `cap - 1`, `cap` and `cap + 1` bytes, and one of 300;
- a span over the limit, with and without `elapsed_ns`;
- `sakshi_ring_decode_event` with a `dst_cap` smaller than the event;
- the repro above, which must produce four lines.
