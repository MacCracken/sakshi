# Sakshi — Claude Code Instructions

## Project Identity

**Sakshi** (Sanskrit: साक्षी — witness) — Tracing, error handling, and structured logging for the Cyrius ecosystem.

- **Type**: Shared library
- **License**: GPL-3.0-only
- **Language**: Cyrius (sovereign systems language; toolchain pinned in `cyrius.cyml` `[package] cyrius`, compiler cycc)
- **Version**: SemVer, version file at `VERSION`
- **Status**: flat patra-style layout (since 2.0.0), single distribution bundle; current version in `VERSION`
- **Genesis repo**: [agnosticos](https://github.com/MacCracken/agnosticos)
- **Standards**: [First-Party Standards](https://github.com/MacCracken/agnosticos/blob/main/docs/development/applications/first-party-standards.md)
- **Shared crates**: [shared-crates.md](https://github.com/MacCracken/agnosticos/blob/main/docs/development/applications/shared-crates.md)

## Scaffolding

**This project was scaffolded using:**
- New project: `cyrius init sakshi` then `cyrius init --ci`

**Do not manually create project structure.** Use the tools. They ensure consistency with first-party standards across all AGNOS repos. If the tools are missing something, fix the tools.

## Consumers

| Project | Usage |
|---------|-------|
| Every AGNOS Cyrius project | Foundation include — tracing, error handling, structured logging |

## Architecture

```
src/
  lib.cyr         — public API, includes all modules
  syscalls.cyr    — arch-dispatched syscall numbers and open flags (x86_64 / aarch64 / AGNOS / cx)
  clock.cyr       — cycle-counter timestamps, calibrated and anchored to the platform clock
  error.cyr       — packed i64 error codes (code + category + context)
  trace.cyr       — log levels (fatal/error/warn/info/debug/trace), structured output
  span.cyr        — enter/exit function tracking with nanosecond timing; level-gated spans
  format.cyr      — fixed-buffer message formatting, binary event format
  output.cyr      — stderr, file, ring, atomic ring, UDP, hook targets; chrome trace sink
dist/
  sakshi.cyr      — generated single-file bundle (`cyrius distlib`)
  sakshi.deps     — its stdlib leaves (fnptr, atomic), written by distlib
```

Single distribution. Every consumer includes the generated bundle as `lib/sakshi.cyr` (the cyrius stdlib folds it in; `[deps.sakshi]` vendors it). `include "src/lib.cyr"` is for sakshi's own tests and programs and resolves only from this repo's root. The pre-2.0 slim/full split is gone — `CYRIUS_DCE=1` prunes the API fns a program never calls (see docs/architecture/overview.md for what it cannot prune).

## Development Process

### P(-1): Scaffold Hardening (before any new features)

0. Read roadmap, CHANGELOG, and open issues — know what was intended
1. Cleanliness check: `cyrius build`, `cyrlint`, all tests pass (`sh scripts/check.sh` runs every CI gate locally; `sh scripts/check.sh aarch64 qemu64 win cx` adds the cross-target lanes)
2. Benchmark baseline: `cyrius bench`
3. Internal deep review — gaps, optimizations, correctness, docs
4. External research — domain completeness, best practices
5. **Security audit** — review all input handling, syscall usage, buffer sizes, pointer validation. Run against known CVE patterns for the domain. File findings in `docs/audit/YYYY-MM-DD-audit.md`
6. Additional tests/benchmarks from findings
7. Post-review benchmarks — prove the wins
8. Documentation audit
9. Repeat if heavy

### Work Loop / Working Loop (continuous)

1. Work phase — new features, roadmap items, bug fixes
2. Build check: `cyrius build`
3. Test + benchmark additions for new code
4. Internal review — performance, memory, correctness
5. **Security check** — any new syscall usage, user input handling, buffer allocation reviewed for safety
6. Documentation — update CHANGELOG, roadmap, docs
7. Version check — VERSION is the source of truth (`cyrius.cyml` reads it via `${file:VERSION}`)
8. Return to step 1

### Security Hardening (before release)

Run a dedicated security audit pass before any version release:

1. **Input validation** — every function that accepts external data (user input, file content, network data) validates bounds, types, and ranges before use
2. **Buffer safety** — every buffer declaration and `alloc(N)` verified: compute its size from its form (local `var buf[N]` = N bytes, top-level bare `var x[N]` = N 8-byte slots = 8N bytes, `: u8[N]` = N, `: i64[N]` = 8N), max access offset < that size, no adjacent-variable overflow, and no top-level byte buffer declared bare
3. **Syscall review** — every `syscall()` and `sys_*()` call reviewed: arguments validated, return values checked, error paths handled
4. **Pointer validation** — no raw pointer dereference of untrusted input without bounds checking
5. **No command injection** — no `sys_system()` or `exec_cmd()` with unsanitized user input. Use `exec_vec()` with explicit argv instead
6. **No path traversal** — file paths from external input validated against allowed directories. No `../` escape
7. **Known CVE check** — review dependencies and patterns against current CVE databases
8. **File findings** — all issues documented in `docs/audit/YYYY-MM-DD-audit.md` with severity, file, line, and fix

Severity levels:
- **CRITICAL** — exploitable immediately, remote or privilege escalation
- **HIGH** — exploitable with moderate effort
- **MEDIUM** — exploitable under specific conditions
- **LOW** — defense-in-depth improvement

### Closeout Pass (before every minor/major bump)

Run a closeout pass before tagging x.Y.0 or x.0.0. Ship as the last patch of the current minor (e.g. 0.9.x before 1.0.0):

1. **Full test suite** — all .tcyr pass, zero failures
2. **Benchmark baseline** — `cyrius bench`, save CSV for comparison
3. **Dead code audit** — check for unused functions, remove dead source code
4. **Stale comment sweep** — grep for old version refs, outdated TODOs
5. **Security re-scan** — quick grep for new `sys_system`, unchecked writes, unsanitized input, buffer size mismatches
6. **Downstream check** — all consumers that depend on this crate still build and pass tests with the new version
7. **CHANGELOG/roadmap sync** — all docs reflect current state, version numbers consistent
8. **Version verify** — VERSION, the `dist/sakshi.cyr` header and the CHANGELOG header all match
9. **Full build from clean** — `rm -rf build && cyrius deps && cyrius build` passes clean

### Task Sizing

- **Low/Medium effort**: Batch freely — multiple items per work loop cycle
- **Large effort**: Small bites only — break into sub-tasks, verify each before moving to the next
- **If unsure**: Treat it as large

## Key Principles

- **Correctness is the optimum sovereignty** — if it's wrong, you don't own it, the bugs own you
- Test after EVERY change, not after the feature is done
- ONE change at a time — never bundle unrelated changes
- Research before implementation — check vidya for existing patterns
- Study working programs (`cyrius/programs/*.cyr`) before writing new code
- Programs must call main() at top level: `var exit_code = main(); syscall(60, exit_code);`
- `cyrius build` handles everything — NEVER use raw `cat file | cycc`
- Source files only need project includes — deps auto-resolve from cyrius.cyml
- Every buffer declaration is a contract, and its size depends on where it sits: a local `var buf[N]` is N bytes; a bare top-level `var x[N]` is N 8-byte slots (8N bytes). Declare a top-level byte buffer as `var x: u8[N]` (N bytes anywhere) and a slot array as `var x: i64[N]`
- Zero heap allocation on the hot path — all error creation and trace output uses fixed buffers
- Packed error format — error code + category in a single i64, matching agnosys pattern
- Compiled binary contribution: as small as DCE allows; 2-3KB was the original target (measured figures in docs/architecture/overview.md)
- No dependencies beyond the stdlib leaves in `dist/sakshi.deps` (fnptr, atomic) — this is the foundation everything else builds on

## DO NOT

- **Do not commit or push** — the user handles all git operations
- **NEVER use `gh` CLI** — use `curl` to GitHub API only
- Do not add unnecessary dependencies (there should be close to zero)
- Do not skip tests before claiming changes work
- Do not use `sys_system()` with unsanitized input — command injection risk
- Do not trust external data (file content, network input, user args) without validation

## Documentation Structure

```
Root files (required):
  README.md, CHANGELOG.md, CLAUDE.md, CONTRIBUTING.md,
  SECURITY.md, CODE_OF_CONDUCT.md, VERSION, LICENSE

docs/ (required):
  development/roadmap.md — completed, backlog, future

docs/ (when earned):
  adr/ — architectural decision records
  audit/ — security audit reports (YYYY-MM-DD-audit.md)
  guides/ — usage patterns, integration
  sources/ — academic/domain citations
```

## CHANGELOG Format

Follow [Keep a Changelog](https://keepachangelog.com/). Performance claims MUST include benchmark numbers. Breaking changes get a **Breaking** section with migration guide. Security fixes get a **Security** section with CVE references where applicable.
