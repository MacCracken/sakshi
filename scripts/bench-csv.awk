# bench-csv.awk: `cyrius bench` output -> CSV, one line per bench row.
#
#   awk -f scripts/bench-csv.awk build/bench.txt > build/bench.csv
#
# Columns: benchmark,avg_ns,min_ns,max_ns,iters. `cyrius bench` has no CSV
# output (6.7.18), so this reads the row lib/bench.cyr's bench_report prints, a
# grammar the stdlib documents as consumer-facing (goonj, hisab and others
# parse it):
#
#   "  NAME: T avg (min=T max=T) [N iters]"
#
# where T is <int>ns, or <int>.<3 digits> followed by us, ms or s. Every other
# line is skipped: the "  [timer floor ...]" and "    [per op in ps: ...]"
# lines (they start with '[' and carry no " avg"), the === banners and the
# compiler's notes. Times are converted exactly, with no floating-point
# rounding: "1.235us" is 1235 ns.
#
# Exits 1 when the input holds no row at all, so a change to the grammar shows
# up as an error instead of an empty CSV. scripts/check.sh's bench gate turns
# that into a warning: the CSV is a trend, never a gate.
#
# POSIX awk only: CI may run it with mawk.

# T -> integer nanoseconds as a string, or "" when T does not parse.
function ns(t,    unit, num, scale, dot, whole, frac) {
    if (t ~ /^-?[0-9]+ns$/) { return substr(t, 1, length(t) - 2) + 0 }
    if (t ~ /^[0-9]+(\.[0-9]+)?us$/)      { unit = 2; scale = 1000 }
    else if (t ~ /^[0-9]+(\.[0-9]+)?ms$/) { unit = 2; scale = 1000000 }
    else if (t ~ /^[0-9]+(\.[0-9]+)?s$/)  { unit = 1; scale = 1000000000 }
    else { return "" }
    num = substr(t, 1, length(t) - unit)
    dot = index(num, ".")
    if (dot == 0) { return sprintf("%.0f", num * scale) }
    whole = substr(num, 1, dot - 1)
    # The grammar prints exactly three decimals; pad or cut to three anyway.
    frac = substr(substr(num, dot + 1) "000", 1, 3)
    return sprintf("%.0f", whole * scale + frac * (scale / 1000))
}

function csv(s) {
    if (s ~ /[",]/) { gsub(/"/, "\"\"", s); s = "\"" s "\"" }
    return s
}

BEGIN { print "benchmark,avg_ns,min_ns,max_ns,iters"; rows = 0; bad = 0 }

/^  [^ []/ && / avg \(min=[^ ]+ max=[^ ]+\) \[[0-9]+ iters\]$/ {
    # NAME ends at the ": " that opens "T avg (min=".
    if (!match($0, /: -?[0-9][0-9.]*(ns|us|ms|s) avg \(min=/)) { next }
    name = substr($0, 3, RSTART - 3)
    n = split(substr($0, RSTART + 2), f, " ")
    # f[1]=T f[2]="avg" f[3]="(min=T" f[4]="max=T)" f[5]="[N" f[6]="iters]"
    if (n != 6) { next }
    avg = ns(f[1])
    mn = ns(substr(f[3], 6))
    mx = ns(substr(f[4], 5, length(f[4]) - 5))
    it = substr(f[5], 2)
    if (avg == "" || mn == "" || mx == "" || it !~ /^[0-9]+$/) {
        printf "bench-csv.awk: line %d: cannot parse the row: %s\n", NR, $0 > "/dev/stderr"
        bad = 1
        next
    }
    print csv(name) "," avg "," mn "," mx "," it
    rows++
}

END {
    if (rows == 0) {
        print "bench-csv.awk: no bench row in the input" > "/dev/stderr"
        exit 1
    }
    if (bad) { exit 1 }
}
