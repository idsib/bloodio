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
`blood-x86_64.tgz` from the `blood-macos` artifact of a verified run into
`.build/toolchain/`. Check its SHA-256 against the archive step log. Keep
`blood` and `std-store` together. These compilers are development tools
and must never be embedded in the application.

Use the C ABI shared-library output for both CPUs. Intel currently lacks
the static-library target. Re-evaluate the bootstrap when a tested release
provides both compilers. Keep networking on the system TLS stack.
