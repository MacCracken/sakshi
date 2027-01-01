# Contributing to Sakshi

Thank you for your interest in contributing to Sakshi.

## Development Setup

1. Install the Cyrius toolchain named by the `cyrius` pin in `cyrius.cyml` (the
   `cyrius` CLI switches to the pinned version when it is installed). sakshi needs
   at least 6.7.3 (`bool`, since 2.7.0; `const` needs 6.7.2).
2. Clone this repository and run `cyrius deps` (it vendors the stdlib leaves into
   `lib/`, hash-locked by the committed `cyrius.lock`).
3. `sh scripts/test.sh` runs the test suite plus the raw-include check of the bundle.
4. `sh scripts/check.sh` runs CI's gates locally: the lock, lint, `fmt --check`,
   `doc --check`, the API snapshot, `distlib --check`, the DCE smoke, the tests, the
   trace's JSON, fuzz, the tests and fuzz again in cyrius's optimized build
   (`CYRIUS_RELEASE=1`), the compile-only targets, the security scan and the Provides
   block. `sh scripts/check.sh aarch64 riscv64 qemu64 win cx` adds the cross-target lanes
   (they need qemu-user, wine and cxvm).
5. After editing `src/`, run `cyrius distlib` and commit `dist/` with it; CI fails on a
   stale bundle.

## Code Style

- Follow Cyrius conventions (see vidya reference)
- Zero heap allocation on the hot path
- Fixed buffers for all formatting
- Test every public function
- A buffer's size depends on where it is declared: a local `var buf[N]` is N bytes, a
  bare top-level `var x[N]` is N 8-byte slots. Declare top-level byte buffers as
  `var x: u8[N]`.

## Pull Requests

- One feature per PR
- Include tests
- Update CHANGELOG.md

## License

By contributing, you agree that your contributions will be licensed under GPL-3.0-only.
