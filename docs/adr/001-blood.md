# 001 · Use the same Blood source on both Macs

**Decision:** target macOS 15+ and pin Blood
[`e83dea2`](https://github.com/anomalyco/blood/commit/e83dea253205952e73833e9725eb1e62f99694c1).
Blood v0.0.23 ships an Apple Silicon seed. Its Intel code generator has a
[Mach-O relocation defect](https://github.com/anomalyco/blood/pull/6212).
The pinned revision contains the upstream fix. Both downloads are checked
against committed SHA-256 values before extraction.

On Apple Silicon, run `bash scripts/bootstrap-blood.sh --with-intel`. It
stages an isolated workspace from the upstream sources, builds a compiler
and matching standard library, then cross-compiles the Intel compiler.
The [toolchain workflow](../../.github/workflows/toolchain.yml) also runs
a new project on each native CPU. Intel developers can unpack the
`blood-x86_64.tgz` from the `blood-x86_64` artifact of a verified run into
`.build/toolchain/`. Apple Silicon uses `blood-arm64` in the same way.
Check the archive SHA-256 against the native verification step log.

The sealed standard library is CPU-specific. When building manually, copy
`blood-x86_64` (renamed `blood`), `LICENSE` and `REVISION` into a fresh
`.build/toolchain/` on the Intel Mac. Run `bash scripts/bootstrap-blood.sh
--native-store` there. An arm64 `std-store` causes the Intel compiler to
reject the sysroot. Keep the native `blood` and `std-store` together.
These compilers are development tools
and must never be embedded in the application.

Read the [Blood skill for the pinned revision](https://github.com/anomalyco/blood/blob/e83dea253205952e73833e9725eb1e62f99694c1/skills/blood/SKILL.md).
With the compiler on `PATH`, run `blood pkg fetch` in `Core/` to verify the
dependencies in `package.lock`, then `blood test` while editing. The full
test script also performs this fetch. BloodHeroUI is pinned at
[`17348da`](https://github.com/Porabuild/BloodHeroUI/tree/17348da31a19a7436e05d93e83b3df591407926c).
Set `BLOOD_BIN` to the absolute path of a matching installed compiler to
use it in the build scripts. Keep its `std-store` beside the executable.

Use the C ABI shared-library output for both CPUs. Intel currently lacks
the static-library target. Re-evaluate the bootstrap when a tested release
provides both compilers. Keep networking on the system TLS stack.
