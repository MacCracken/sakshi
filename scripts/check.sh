#!/bin/sh
# check.sh: sakshi's CI gates, run locally.
#
# CI calls these same gates by name (`sh scripts/check.sh <gate>` in
# .github/workflows/ci.yml), so a gate that passes here has run the commands
# of the CI step that calls it.
#
#   sh scripts/check.sh            the build job's gates in CI's order, then the
#                                  Security Scan's and the Documentation job's:
#                                  deps lint fmt doc api distlib smoke test trace
#                                  fuzz optimized xcompile security provides
#   sh scripts/check.sh GATE...    only the named gates, in the order given
#
# Opt-in gates, not in the default run:
#   bench     cyrius bench; its rows as build/bench.csv (a trend, never a gate)
#   aarch64   every tests/tcyr file built --aarch64 and run under qemu-aarch64
#   riscv64   every tests/tcyr file built --riscv64 and run under qemu-riscv64
#   qemu64    every tests/tcyr file run under qemu-x86_64 -cpu qemu64: an x86
#             host without an invariant TSC
#   win       every tests/tcyr file built --win and run under wine
#   cx        every tests/tcyr file built for cx and run on cxvm
#
# Left to CI: installing the toolchain and the runners, and the two checks
# that need a clean checkout (that cyrius.lock and a regenerated dist/ are
# committed). This script never regenerates dist/ (it runs `distlib --check`,
# never `distlib`) and writes only under build/, besides the files the tests
# themselves write in /tmp.
#
# POSIX sh: CI runs it with ubuntu's /bin/sh, which is dash.

set -eu

cd "$(dirname "$0")/.."

DEFAULT_GATES="deps lint fmt doc api distlib smoke test trace fuzz optimized xcompile security provides"
ALL_GATES="$DEFAULT_GATES bench aarch64 riscv64 qemu64 win cx"

# The smoke's static data (bss) budget, in bytes. 2.5.10 cut sakshi's static
# data from 69,232 B to 9,088 B by declaring four top-level buffers in bytes
# instead of 8-byte slots; the DCE smoke measured 11,728 B of bss at 2.6.0, of
# which about 2.4 KB is the prepended stdlib's. Raise this deliberately, with
# the reason in the CHANGELOG, when a release adds a buffer.
# It bounds memory, not file size: since 6.7.20 cyrius leaves zero-initialised
# globals out of the file. 11,448 B at 2.7.2 on cyrius 6.8.0.
SMOKE_BSS_BUDGET=16384

# sakshi.tcyr runs at least this many rows on each run lane: 2.7.0's counts
# (2.6.2 held them to 2.6.1's: 371, 354, 309, 294). A unit fenced off a target
# prints "0 passed, 0 failed" and passes suite(), so without a floor a fence
# that swallowed the suite on one target would pass there. Until 2.6.2 only cx
# had one (226, 2.6.0's count). Lower a floor deliberately, with the reason in
# the CHANGELOG, when a release removes rows.
ROWS_AARCH64=453
ROWS_RISCV64=453
ROWS_QEMU64=436
ROWS_WIN=383
ROWS_CX=368

# The syscalls src/ may make, by their _SK_SYS_ names. A new syscall in a
# logging library is a security-relevant change (CLAUDE.md, work loop step 5),
# so it fails the security gate until it is reviewed and added here.
SYSCALL_ALLOW="WRITE OPEN OPENAT CLOSE LSEEK SOCKET SENDTO NANOSLEEP CLOCK_GETTIME GETPID GETTID QPC QPF UPTIME_US UPTIME_MS"

# The stdlib leaves src/ may include (dist/sakshi.deps records the same two).
STDLIB_ALLOW="lib/atomic.cyr lib/fnptr.cyr"

API_SNAPSHOT=docs/api.snapshot

# tests/tcyr/chrome_trace.tcyr writes its trace here (its ct_path).
CHROME_TRACE=/tmp/sakshi_chrome_trace_test.json

err() { printf '::error::%s\n' "$*"; }

need_cyrius() {
    if [ -n "${CYRIUS:-}" ]; then
        :
    elif command -v cyrius >/dev/null 2>&1; then
        CYRIUS=cyrius
    elif [ -x "$HOME/.cyrius/bin/cyrius" ]; then
        CYRIUS="$HOME/.cyrius/bin/cyrius"
    elif [ -x ./build/cyrius ]; then
        CYRIUS=./build/cyrius
    else
        echo "error: cyrius not found" >&2
        exit 1
    fi
    export CYRIUS
}

need_tool() {
    command -v "$1" >/dev/null 2>&1 || { err "$1 not found: $2"; exit 1; }
}

# Every source, program, test, bench and fuzz file, plus the bundle. POSIX sh
# has no nullglob: an unmatched glob (fuzz/*.fcyr before the first harness)
# stays literal, so each name is tested.
src_files() {
    for f in src/*.cyr programs/*.cyr tests/tcyr/*.tcyr tests/bcyr/*.bcyr fuzz/*.fcyr dist/sakshi.cyr; do
        if [ -e "$f" ]; then printf '%s\n' "$f"; fi
    done
}

# gated LOG CMD...: run a build command with its output in LOG and on stdout.
# Returns 1 when it fails, or when it warns on sakshi's own sources
# ("warning:src/..."; the stdlib's own warnings, lib/..., are not sakshi's to
# gate). This is how the PE lane caught the 2.2.6 class of bug: a call the
# target cannot route compiles, warns, and does nothing at run time.
gated() {
    g_log=$1
    shift
    g_rc=0
    "$@" > "$g_log" 2>&1 || g_rc=$?
    cat "$g_log"
    if [ "$g_rc" -ne 0 ]; then
        err "build failed (exit $g_rc): $*"
        return 1
    fi
    if grep -q 'warning:src/' "$g_log"; then
        err "the build warns on sakshi's own sources: $*"
        grep 'warning:src/' "$g_log"
        return 1
    fi
    return 0
}

gate_deps() {
    need_cyrius
    if ! "$CYRIUS" deps --verify; then
        err "lib/ does not match cyrius.lock. A fresh clone: run 'cyrius deps' first. A pin move: 'cyrius deps --relock', then commit cyrius.lock."
        exit 1
    fi
}

gate_lint() {
    need_cyrius
    # Plain `cyrius lint` exits 0 on warnings. With --exit-with-count the exit
    # status is the warning count (clamped to 255), or 1 for a file it cannot
    # read, so the status is the gate.
    # shellcheck disable=SC2046 # one word per file is the point
    if ! "$CYRIUS" lint --exit-with-count $(src_files); then
        err "lint: warnings present (each is named by file and line above)"
        exit 1
    fi
}

gate_fmt() {
    need_cyrius
    # cyrfmt exits 1 and names the first differing line. Fix with `cyrius fmt <file>`.
    fmt_fail=0
    for f in $(src_files); do
        if ! "$CYRIUS" fmt --check "$f"; then
            printf "::error file=%s::not canonically formatted: run 'cyrius fmt %s'\n" "$f" "$f"
            fmt_fail=1
        fi
    done
    [ "$fmt_fail" -eq 0 ] || { err "fmt: files are not canonically formatted"; exit 1; }
    echo "fmt: every file canonically formatted"
}

gate_doc() {
    need_cyrius
    # `cyrius doc --check` counts the public sakshi_* surface only, not the
    # _sk_* internals, and names each fn with no doc comment. src/ only:
    # dist/sakshi.cyr is src/ concatenated, and tests are not API.
    doc_fail=0
    for f in src/*.cyr; do
        [ -e "$f" ] || continue
        doc_rc=0
        doc_out=$("$CYRIUS" doc --check "$f" 2>&1) || doc_rc=$?
        printf '%s: %s\n' "$f" "$doc_out"
        if [ "$doc_rc" -ne 0 ] || printf '%s\n' "$doc_out" | grep -q 'undocumented:'; then
            doc_fail=1
        fi
    done
    [ "$doc_fail" -eq 0 ] || { err "doc: undocumented public functions present"; exit 1; }
    echo "doc: every public sakshi_* function documented"
}

gate_api() {
    need_cyrius
    # cyrius api-surface records each public fn of src/ as module::name/arity.
    # It fails on its own when one is removed or changes arity.
    if ! "$CYRIUS" api-surface --scope=project --snapshot="$API_SNAPSHOT"; then
        err "a public fn was removed or changed arity (above). If that is intended, it is a breaking change: refresh $API_SNAPSHOT with 'cyrius api-surface --update --scope=project --snapshot=$API_SNAPSHOT' and record it under Breaking in CHANGELOG.md."
        exit 1
    fi
    # It passes an added fn, but a snapshot that lacks the fn could not catch
    # its later removal, so the snapshot must match exactly.
    mkdir -p build
    "$CYRIUS" api-surface --update --scope=project --snapshot=build/api.snapshot.now > /dev/null
    if ! diff -u "$API_SNAPSHOT" build/api.snapshot.now; then
        err "$API_SNAPSHOT is out of date ('+' lines are public fns it does not record): run 'cyrius api-surface --update --scope=project --snapshot=$API_SNAPSHOT' and commit it."
        exit 1
    fi
}

gate_distlib() {
    need_cyrius
    # Regenerates dist/sakshi.cyr and dist/sakshi.deps into scratch copies and
    # compares; it never rewrites dist/.
    if ! "$CYRIUS" distlib --check; then
        err "dist/ is stale: run 'cyrius distlib' and commit dist/"
        exit 1
    fi
}

gate_smoke() {
    need_cyrius
    need_tool size "the static-data gate reads the smoke's bss with binutils' size"
    mkdir -p build
    # SAKSHI_SMOKE comes from cyrius.cyml's [build] defines; an explicit -D
    # would replace that list.
    CYRIUS_DCE=1 "$CYRIUS" build programs/smoke.cyr build/sakshi-smoke
    # Assert the line: without SAKSHI_SMOKE the smoke never calls main() and
    # exits 0 having printed nothing.
    sm_rc=0
    sm_out=$(./build/sakshi-smoke 2>&1) || sm_rc=$?
    printf '%s\n' "$sm_out"
    [ "$sm_rc" -eq 0 ] || { err "the smoke exited $sm_rc"; exit 1; }
    printf '%s\n' "$sm_out" | grep -q "sakshi smoke ok" || { err "the smoke emitted no 'sakshi smoke ok' line"; exit 1; }

    # Static data. DCE also drops a global that only dead code names (cyrius
    # 6.7.21), so the smoke's bss holds the buffers a program that logs and opens
    # a span pays for: both rings among them.
    bss=$(size build/sakshi-smoke | awk 'NR == 2 { print $3 }')
    case $bss in
        ''|*[!0-9]*) err "could not read the smoke's bss from size: '$bss'"; exit 1 ;;
    esac
    echo "smoke static data (bss): $bss B (budget $SMOKE_BSS_BUDGET B)"
    if [ "$bss" -gt "$SMOKE_BSS_BUDGET" ]; then
        err "static data grew to $bss B (budget $SMOKE_BSS_BUDGET B; 2.5.10 cut it from 69,232 B)"
        exit 1
    fi
    # The smoke opens no chrome trace, so DCE must drop the JSON writer: its
    # only reference is the `&_sk_chrome_write` in a fn the smoke never calls
    # (2.7.2; cyrius before 6.7.21 kept it, about 4 KB).
    if grep -aq '"ph":"' build/sakshi-smoke; then
        err "the DCE smoke carries the chrome trace's JSON writer, which it never uses"
        exit 1
    fi
    # The exact 2.5.10 defect, whatever its size: a top-level `var name[N]` is
    # N 8-byte slots, not N bytes. Declare a top-level buffer `var name: u8[N]`.
    if grep -nE '^var[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\[' src/*.cyr; then
        err "a bare top-level 'var name[N]' in src/ reserves N 8-byte slots: declare it 'var name: u8[N]'"
        exit 1
    fi
}

gate_test() {
    need_cyrius
    # Every tests/tcyr file (cyrius test), then the raw include of
    # dist/sakshi.cyr built with nothing prepended.
    sh scripts/test.sh
}

gate_trace() {
    need_cyrius
    need_tool python3 "the trace gate parses with Python's json module"
    # chrome_trace.tcyr checks the trace it writes byte for byte. This loads the
    # trace with a parser that is not the test's own. It runs the test itself,
    # after removing the old trace, so it cannot pass on a stale file.
    rm -f "$CHROME_TRACE"
    "$CYRIUS" test tests/tcyr/chrome_trace.tcyr
    python3 -I -c '
import json, sys
t = json.load(open(sys.argv[1], encoding="utf-8"))
# 2.6.1: the array opens with a process_name metadata record.
assert t[0] == {"name": "process_name", "ph": "M", "pid": t[0]["pid"], "tid": t[0]["tid"],
                "args": {"name": "sakshi"}}, t[0]
t = t[1:]
assert [r["ph"] for r in t] == ["B", "i", "B", "E", "B", "E", "E"], t
assert t[1]["args"] == {"iter": "42"}, t[1]
assert t[2]["name"] == "a\"b\\c\n\t\x01", t[2]
assert t[4]["name"] == "x" * 396 + "...", t[4]["name"]
assert all(a["ts"] <= b["ts"] for a, b in zip(t, t[1:]))
print(len(t), "event records parse, after the metadata record")
' "$CHROME_TRACE"
}

gate_fuzz() {
    need_cyrius
    # `cyrius fuzz` with no operand walks fuzz/ and tests/, recursively, for
    # *.fcyr, and since cyrius 6.7.9 it fails when it finds none. So look first.
    if [ -z "$(find fuzz tests -type f -name '*.fcyr' 2>/dev/null | head -n 1)" ]; then
        echo "fuzz: no *.fcyr harness under fuzz/ or tests/, nothing to run"
        return 0
    fi
    # Each harness is compiled and must exit 0: once as consumers build it, and
    # once in the allocator poison mode (--poison). Poison mode gives alloc()
    # and arena blocks redzones and a fill, and stops a harness that overwrites
    # one with exit 86. It does not cover stack or static memory, which holds
    # all of sakshi's own buffers, so it guards the heap inputs a harness hands
    # in. --poison=ab, which also exposes overreads, runs each harness twice and
    # compares their stdout byte for byte, so it needs harness output that does
    # not depend on the clock.
    "$CYRIUS" fuzz
    "$CYRIUS" fuzz --poison
}

# The tests and the fuzz harnesses again in cyrius's optimized build (2.7.5):
# CYRIUS_RELEASE=1, what `cyrius build --release` sets for a program that ships.
# The compiler then writes nearly every fn of sakshi a second time, with its
# values in registers, so the plain runs above say nothing about that code.
gate_optimized() {
    need_cyrius
    if [ "$(uname -m)" != x86_64 ]; then
        echo "optimized: cyrius optimizes for x86_64 only, so this host has no such build to run"
        return 0
    fi
    # A toolchain that does not read the switch (before 6.8.8) would run the plain
    # build twice and pass: the smoke must come out as other bytes.
    mkdir -p build
    CYRIUS_RELEASE=0 "$CYRIUS" build programs/smoke.cyr build/smoke-plain
    CYRIUS_RELEASE=1 "$CYRIUS" build programs/smoke.cyr build/smoke-optimized
    if cmp -s build/smoke-plain build/smoke-optimized; then
        err "CYRIUS_RELEASE=1 builds the same smoke as CYRIUS_RELEASE=0: nothing was optimized (the switch needs cyrius 6.8.8)"
        exit 1
    fi
    (
        export CYRIUS_RELEASE=1
        gate_test
        gate_fuzz
    )
    echo "optimized: the tests and the fuzz harnesses pass with CYRIUS_RELEASE=1"
}

gate_xcompile() {
    need_cyrius
    need_tool file "it checks each output is the target's format"
    xc_dir=build/xcompile
    xc_src=tests/tcyr/syscall_consts.tcyr
    mkdir -p "$xc_dir"
    # Compile-only: CI has no AGNOS or macOS runner. syscall_consts.tcyr's
    # #assert rows are the test, and they must compile for each target.
    # --agnos is env-injected. This probe does not compile unless it defines
    # CYRIUS_TARGET_AGNOS, which proves the AGNOS #assert block, not the Linux
    # one, is what the next build checks.
    printf '%s\n' '#ifndef CYRIUS_TARGET_AGNOS' \
        '#assert 0 == 1, "cyrius build --agnos did not define CYRIUS_TARGET_AGNOS"' \
        '#endif' 'syscall(60, 0);' > "$xc_dir/agnos_probe.cyr"
    gated "$xc_dir/agnos_probe.log" "$CYRIUS" build --agnos --no-deps "$xc_dir/agnos_probe.cyr" "$xc_dir/agnos_probe" || exit 1
    gated "$xc_dir/agnos.log" "$CYRIUS" build --agnos "$xc_src" "$xc_dir/syscall_consts.agnos" || exit 1
    # Mach-O is selected by environment variable, not a flag.
    gated "$xc_dir/macho.log" env CYRIUS_MACHO=1 "$CYRIUS" build "$xc_src" "$xc_dir/syscall_consts.macho" || exit 1
    file "$xc_dir/syscall_consts.macho" | grep -q 'Mach-O 64-bit x86_64' || { err "CYRIUS_MACHO=1 did not produce an x86_64 Mach-O"; exit 1; }
    gated "$xc_dir/macho-arm.log" env CYRIUS_MACHO_ARM=1 "$CYRIUS" build --aarch64 "$xc_src" "$xc_dir/syscall_consts.macho-arm" || exit 1
    file "$xc_dir/syscall_consts.macho-arm" | grep -q 'Mach-O 64-bit arm64' || { err "CYRIUS_MACHO_ARM=1 did not produce an arm64 Mach-O"; exit 1; }
    echo "xcompile: syscall_consts.tcyr compiles for AGNOS, Mach-O x86_64 and Mach-O arm64"
    # An architecture sakshi has no arm for (2.7.3). The bundle with x86_64's arms
    # under a name nothing defines: this compiler is then one no arm knows. The
    # build must fail and name each place that needs an arm. Until 2.7.3 it said
    # only that _SK_SYS_WRITE was undefined.
    sed 's/CYRIUS_ARCH_X86$/CYRIUS_ARCH_NONE/' dist/sakshi.cyr > "$xc_dir/no_arch.cyr"
    if "$CYRIUS" build --no-deps "$xc_dir/no_arch.cyr" "$xc_dir/no_arch" > "$xc_dir/no_arch.log" 2>&1; then
        err "the bundle builds for an architecture it has no arm for"
        exit 1
    fi
    for xc_fn in lib/sakshi.cyr _sk_open _sk_now_ticks _sk_clock_init; do
        grep -q "#assert failed: $xc_fn has no arm for this architecture" "$xc_dir/no_arch.log" || {
            cat "$xc_dir/no_arch.log"
            err "$xc_fn does not refuse an architecture it has no arm for"
            exit 1
        }
    done
    echo "xcompile: an architecture with no arm is refused by name"
}

# sec_scan FILE...: the security gate's rules 1 to 4, line by line. Names each
# violation and returns 1 when there is one.
sec_scan() {
    awk -v allow="$(printf '%s' "$SYSCALL_ALLOW" | tr ' ' '|')" '
        function report(rule) {
            printf "%s:%d: %s\n    %s\n", FILENAME, FNR, rule, $0
            bad = 1
        }
        # The value of a number in hex (upper case) or decimal, -1 for any other token.
        function num(t,   i, v) {
            if (t ~ /^[0-9]+$/) return t + 0
            if (t !~ /^0X[0-9A-F]+$/) return -1
            v = 0
            for (i = 3; i <= length(t); i++) v = v * 16 + index("0123456789ABCDEF", substr(t, i, 1)) - 1
            return v
        }
        FNR == 1 { b1 = b2 = b3 = b4 = -1; prev = "" }
        /^[ \t]*#([^a-z]|$)/ { next }
        {
            # 1. syscall() takes an allowlisted _SK_SYS_ name as its number:
            #    not a literal, not any other name. Every call on the line.
            s = $0
            while (match(s, /(^|[^A-Za-z0-9_])syscall[ \t]*\(/)) {
                s = substr(s, RSTART + RLENGTH)
                a = s
                sub(/^[ \t]*/, "", a)
                tok = a
                sub(/[^A-Za-z0-9_].*$/, "", tok)
                after = substr(a, length(tok) + 1)
                sub(/^[ \t]*/, "", after)
                if (tok !~ ("^_SK_SYS_(" allow ")$") || after !~ /^[,)]/)
                    report("syscall() whose number is not an allowlisted _SK_SYS_ name")
            }
            # 2. Every _SK_SYS_ name is allowlisted, wherever it appears:
            #    const, var, #define or a use.
            s = $0
            while (match(s, /_SK_SYS_[A-Za-z0-9_]*/)) {
                name = substr(s, RSTART + 8, RLENGTH - 8)
                s = substr(s, RSTART + RLENGTH)
                if (name !~ ("^(" allow ")$"))
                    report("_SK_SYS_" name " is not in the reviewed syscall list (SYSCALL_ALLOW)")
            }
            # 3. No process creation or shell-out (CLAUDE.md: no sys_system or
            #    exec_cmd), and no hardcoded /etc path.
            if ($0 ~ /(^|[^A-Za-z0-9_])(sys_system|sys_exec[A-Za-z0-9_]*|sys_spawn[A-Za-z0-9_]*|sys_fork|sys_vfork|sys_clone[A-Za-z0-9_]*|exec_(cmd|vec|env|capture)[A-Za-z0-9_]*|fork_with_pre_exec|async_spawn_process)[ \t]*\(/)
                report("process creation or shell-out")
            if ($0 ~ /"\/etc\//)
                report("hardcoded /etc path")
            # 4. No syscall instruction in inline asm, where rule 1 cannot see
            #    it: x86 syscall (0F 05), sysenter (0F 34) and int 0x80 (CD 80),
            #    aarch64 svc with any number (01 00 00 D4 is svc #0), riscv64
            #    ecall (73 00 00 00), or a mnemonic of one. It is read by token,
            #    as cyrius reads asm: a ";" is optional there, and a line may end
            #    between two bytes (2.7.3). b1 to b4 are the last four tokens, as
            #    numbers.
            u = toupper($0)
            gsub(/"[^"]*"/, "", u)
            sub(/#.*$/, "", u)
            gsub(/;/, " ", u)
            gsub(/[{}]/, " & ", u)
            n = split(u, w)
            for (i = 1; i <= n; i++) {
                b1 = b2; b2 = b3; b3 = b4; b4 = num(w[i])
                if (w[i] ~ /^(SYSENTER|SVC|ECALL)$/ || (prev == "INT" && b4 >= 0) ||
                    (prev == "SYSCALL" && w[i] !~ /^\(/) ||
                    (b3 == 15 && (b4 == 5 || b4 == 52)) || (b3 == 205 && b4 == 128) ||
                    (b1 % 32 == 1 && b2 >= 0 && b3 >= 0 && b3 < 32 && b4 == 212) ||
                    (b1 == 115 && b2 == 0 && b3 == 0 && b4 == 0))
                    report("a syscall instruction in inline asm")
                prev = w[i]
            }
        }
        END { exit bad }
    ' "$@"
}

# Syscall instructions rule 4 must see, one per line, as they stand between the
# braces of an asm block (\n is a new line). cyrius compiles every one.
SEC_PLANTS='ecall;
ecall
ecall nop
nop ecall
\n        ecall\n
0x73; 0x00; 0x00; 0x00;
0x73 0x00 0x00 0x00
0x73; 0; 0; 0;
0x73;\n        0x00;\n        0x00;\n        0x00;
svc;
svc
svc 0;
svc #0;\n
svc ret
0x01; 0x00; 0x00; 0xD4;
0x01; 0x10; 0x00; 0xD4;
0x01 0x00 0x00 0xD4
int 0x80;
int 0x80
int 128;
int 0x80 nop
int\n        0x80;
0xCD; 0x80;
0xCD 0x80
0x0F; 0x05;
0x0f; 0x05
0x0F 0x05
0x0F;\n        0x05;
15; 5;
0x0F; 0x34;'

gate_security() {
    # Static scan of src/, no toolchain needed. Proven to fail before it was
    # trusted (2.6.1): each rule was run against a scratch src/ with one
    # violation added, and exits 1 on it. Comment lines ('#' then a non-letter)
    # are skipped; directives (#ifdef, #define, #assert) are scanned as code.
    # The #assert rows in tests/tcyr/syscall_consts.tcyr pin each name's
    # number per target; this pins which names exist.
    sec_fail=0
    sec_scan src/*.cyr || sec_fail=1
    # Rule 4 against its plants. src/ is the other half of this test: its own
    # asm (rdtsc, cpuid, mrs, rdtime, shrd, mul) must stay clean.
    mkdir -p build/security
    sec_n=0
    while IFS= read -r sec_form; do
        printf 'fn f() {\n    asm {%b}\n}\n' "$sec_form" > build/security/planted.cyr
        sec_n=$((sec_n + 1))
        if ! sec_scan build/security/planted.cyr | grep -q 'a syscall instruction in inline asm'; then
            err "the scan does not see a syscall instruction: asm {$sec_form}"
            sec_fail=1
        fi
    done << EOF
$SEC_PLANTS
EOF
    # 5. src/ includes its own modules and exactly the two stdlib leaves the
    #    bundle requires, nothing else.
    inc=$(grep -hE '^[[:space:]]*include[[:space:]]' src/*.cyr | sed 's/^[[:space:]]*include[[:space:]]*"\([^"]*\)".*$/\1/' | LC_ALL=C sort -u)
    libs=$(printf '%s\n' "$inc" | grep '^lib/' | tr '\n' ' ' | sed 's/ $//')
    other=$(printf '%s\n' "$inc" | grep -v '^lib/' | grep -vE '^src/[A-Za-z0-9_]+\.cyr$' || true)
    if [ "$libs" != "$STDLIB_ALLOW" ]; then
        printf 'src/ includes these stdlib leaves: %s\n' "$libs"
        err "src/'s stdlib includes changed (expected exactly: $STDLIB_ALLOW)"
        sec_fail=1
    fi
    if [ -n "$other" ]; then
        printf 'src/ includes: %s\n' "$other"
        err "src/ includes a path that is neither src/<module>.cyr nor an allowed stdlib leaf"
        sec_fail=1
    fi
    if [ "$sec_fail" -ne 0 ]; then
        err "security scan failed (above)"
        exit 1
    fi
    echo "security scan: clean, and sees $sec_n planted syscall instructions (syscalls: $SYSCALL_ALLOW; stdlib: $STDLIB_ALLOW)"
}

gate_provides() {
    # src/lib.cyr's Provides: block lists the public API for internal
    # consumers. The 2026-09-07 audit fixed it drifting from the code (SK-2026-05)
    # and 2.6.0 drifted it again, so it must name exactly the fn sakshi_*
    # definitions in src/.
    mkdir -p build
    grep -ohE '^fn sakshi_[a-z0-9_]+' src/*.cyr | sed 's/^fn //' | LC_ALL=C sort -u > build/provides.defined
    sed -n '/^# Provides:/,/^# Defaults:/{/^# Defaults:/!p;}' src/lib.cyr | grep -oE 'sakshi_[a-z0-9_]+' | LC_ALL=C sort -u > build/provides.listed
    if ! diff build/provides.defined build/provides.listed; then
        err "src/lib.cyr's Provides: block is out of sync with src/ ('<' a fn it does not list, '>' a name with no definition)"
        exit 1
    fi
    echo "provides: src/lib.cyr lists all $(wc -l < build/provides.defined | tr -d ' ') public fns"
}

gate_bench() {
    need_cyrius
    mkdir -p build
    # The whole output is kept in build/bench.txt. cyrius bench has no CSV
    # output of its own, so scripts/bench-csv.awk reads the rows into
    # build/bench.csv. The numbers are a trend and never a gate; a bench that
    # does not build or run still fails.
    b_rc=0
    "$CYRIUS" bench tests/bcyr > build/bench.txt 2>&1 || b_rc=$?
    cat build/bench.txt
    [ "$b_rc" -eq 0 ] || { err "cyrius bench failed (exit $b_rc)"; exit 1; }
    if awk -f scripts/bench-csv.awk build/bench.txt > build/bench.csv; then
        echo "bench: $(($(wc -l < build/bench.csv) - 1)) rows in build/bench.csv"
    else
        echo "::warning::scripts/bench-csv.awk could not read cyrius bench's rows (has the row grammar changed?); build/bench.csv is incomplete"
    fi
}

# qemu_bin ARCH: the qemu-user binary for ARCH, under its -static name or its
# plain one (ubuntu 26.04 installs the plain one).
qemu_bin() {
    for q in "qemu-$1-static" "qemu-$1"; do
        if command -v "$q" >/dev/null 2>&1; then
            command -v "$q"
            return 0
        fi
    done
    return 1
}

# run_on TARGET BIN: run one built unit on TARGET's runner, 300 s at most.
run_on() {
    case $1 in
        aarch64) timeout 300 "$QEMU_AARCH64" "$2" ;;
        riscv64) timeout 300 "$QEMU_RISCV64" "$2" ;;
        qemu64)  timeout 300 "$QEMU_X86_64" -cpu qemu64 "$2" ;;
        win)     timeout 300 wine "$2" ;;
        cx)      timeout 300 cxvm < "$2" ;;
    esac
}

# suite TARGET: every tests/tcyr/*.tcyr built for TARGET and run on it, by
# glob, so a new test file is picked up with no edit here or in CI.
#
# A unit passes when its build does not warn on src/, it exits 0, and its last
# line reads "N passed, 0 failed". A file whose body is fenced off the target
# prints "0 passed, 0 failed (0 total)" and passes; rows_floor then holds
# sakshi.tcyr to a minimum row count per lane. raw_include.tcyr is built
# with --no-deps (nothing prepended: what a raw `include "dist/sakshi.cyr"`
# consumer gets); it prints nothing, and its exit status is its failure count.
# Every unit runs even after one fails, and each failure is named.
suite() {
    s_target=$1
    s_dir=build/$s_target
    mkdir -p "$s_dir"
    s_fail=0
    s_units=0
    for s_src in tests/tcyr/*.tcyr; do
        [ -e "$s_src" ] || continue
        s_t=$(basename "$s_src" .tcyr)
        s_nodeps=
        if [ "$s_t" = raw_include ]; then s_nodeps=--no-deps; fi
        case $s_target in
            aarch64) s_bin=$s_dir/$s_t;     s_flag=--aarch64 ;;
            riscv64) s_bin=$s_dir/$s_t;     s_flag=--riscv64 ;;
            qemu64)  s_bin=$s_dir/$s_t;     s_flag= ;;
            win)     s_bin=$s_dir/$s_t.exe; s_flag=--win ;;
            cx)      s_bin=$s_dir/$s_t.cyx; s_flag=--target=cx ;;
        esac
        s_units=$((s_units + 1))
        # shellcheck disable=SC2086 # an empty flag must expand to no word
        if ! gated "$s_dir/$s_t.build.log" "$CYRIUS" build $s_flag $s_nodeps "$s_src" "$s_bin"; then
            err "tests/tcyr/$s_t.tcyr does not build cleanly for $s_target"
            s_fail=1
            continue
        fi
        s_rc=0
        run_on "$s_target" "$s_bin" > "$s_dir/$s_t.out" 2>&1 || s_rc=$?
        s_last=$(tail -n 1 "$s_dir/$s_t.out")
        s_ok=1
        [ "$s_rc" -eq 0 ] || s_ok=0
        if [ "$s_t" != raw_include ]; then
            case $s_last in
                *" passed, 0 failed"*) ;;
                *) s_ok=0 ;;
            esac
        fi
        printf '%s on %s: %s (exit %s)\n' "$s_t" "$s_target" "${s_last:-no output}" "$s_rc"
        if [ "$s_ok" -eq 0 ]; then
            echo "----- tests/tcyr/$s_t.tcyr on $s_target: FAIL lines, then its last lines -----"
            grep 'FAIL' "$s_dir/$s_t.out" | head -n 20 || true
            echo "..."
            tail -n 15 "$s_dir/$s_t.out"
            err "tests/tcyr/$s_t.tcyr fails on $s_target"
            s_fail=1
        fi
    done
    [ "$s_units" -gt 0 ] || { err "no tests/tcyr/*.tcyr to run"; exit 1; }
    [ "$s_fail" -eq 0 ] || { err "$s_target: a unit failed (above)"; exit 1; }
    echo "$s_target: all $s_units units pass"
}

# rows_floor TARGET FLOOR: the last line of sakshi.tcyr's run on TARGET counts
# at least FLOOR passed rows. Run after suite TARGET.
rows_floor() {
    r_rows=$(tail -n 1 "build/$1/sakshi.out" | sed -n 's/^\([0-9][0-9]*\) passed.*/\1/p')
    echo "sakshi.tcyr on $1: ${r_rows:-no} rows (floor $2)"
    if [ -z "$r_rows" ] || [ "$r_rows" -lt "$2" ]; then
        err "sakshi.tcyr ran only ${r_rows:-0} rows on $1 (floor $2)"
        exit 1
    fi
}

gate_aarch64() {
    need_cyrius
    if [ -z "${QEMU_AARCH64:-}" ]; then
        QEMU_AARCH64=$(qemu_bin aarch64) || { err "no qemu-aarch64-static or qemu-aarch64 on PATH (or set QEMU_AARCH64)"; exit 1; }
    fi
    suite aarch64
    rows_floor aarch64 "$ROWS_AARCH64"
}

# qemu's time CSR runs at the host's rate, about 2 GHz; a board's runs at 24 MHz. So this lane is not a board run.
gate_riscv64() {
    need_cyrius
    if [ -z "${QEMU_RISCV64:-}" ]; then
        QEMU_RISCV64=$(qemu_bin riscv64) || { err "no qemu-riscv64-static or qemu-riscv64 on PATH (or set QEMU_RISCV64)"; exit 1; }
    fi
    suite riscv64
    rows_floor riscv64 "$ROWS_RISCV64"
}

gate_qemu64() {
    need_cyrius
    if [ -z "${QEMU_X86_64:-}" ]; then
        QEMU_X86_64=$(qemu_bin x86_64) || { err "no qemu-x86_64-static or qemu-x86_64 on PATH (or set QEMU_X86_64)"; exit 1; }
    fi
    # The qemu64 CPU model clears CPUID 0x80000007 EDX bit 8 (invariant TSC),
    # so every unit runs on the reference clock, a host 2.6.0 made supported.
    suite qemu64
    rows_floor qemu64 "$ROWS_QEMU64"
    if ! grep -q "the reference clock: nothing to calibrate" build/qemu64/clock_init.out; then
        err "clock_init.tcyr did not take its reference-clock branch under -cpu qemu64"
        exit 1
    fi
    echo "no invariant TSC: every unit passes on the reference clock"
}

gate_win() {
    need_cyrius
    need_tool wine "the PE lane runs each unit under wine"
    # CI sets these for the job. The units are console programs: no .NET or
    # HTML engine (no first-run download of either), no crash dialog, and no
    # display, which is what lets wine's first-run installer dialog appear.
    # The default prefix keeps a local run out of ~/.wine.
    : "${WINEDEBUG:=-all}" "${WINEDLLOVERRIDES:=mscoree,mshtml=}" "${WINEDBG_NOCRASHDLG:=1}" "${WINEARCH:=win64}"
    : "${WINEPREFIX:=$PWD/build/wineprefix}"
    export WINEDEBUG WINEDLLOVERRIDES WINEDBG_NOCRASHDLG WINEARCH WINEPREFIX
    unset DISPLAY WAYLAND_DISPLAY
    suite win
    rows_floor win "$ROWS_WIN"
}

gate_cx() {
    need_cyrius
    need_tool cxvm "the cx lane runs each unit on cxvm"
    # The cx driver reads no manifest, so nothing is prepended: each test's own
    # includes are what it gets.
    suite cx
    rows_floor cx "$ROWS_CX"
}

usage() {
    echo "usage: sh scripts/check.sh [GATE...]"
    echo "  default: $DEFAULT_GATES"
    echo "  opt-in:  bench aarch64 riscv64 qemu64 win cx"
}

if [ "$#" -eq 0 ]; then
    # shellcheck disable=SC2086 # one word per gate
    set -- $DEFAULT_GATES
fi
for g in "$@"; do
    case " $ALL_GATES " in
        *" $g "*) ;;
        *)
            case $g in
                -h|--help) usage; exit 0 ;;
            esac
            echo "check.sh: unknown gate '$g'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

check_gate=
on_exit() {
    c_rc=$?
    if [ "$c_rc" -ne 0 ] && [ -n "$check_gate" ]; then
        printf 'check.sh: FAILED at gate "%s" (exit %s)\n' "$check_gate" "$c_rc" >&2
    fi
}
trap on_exit EXIT

for g in "$@"; do
    check_gate=$g
    echo "=== check: $g ==="
    "gate_$g"
done
check_gate=
echo "=== check: passed: $* ==="
