# 001 · Build one Blood application for five desktop targets

Bloodio uses [Blood 0.0.25](https://github.com/anomalyco/blood/tree/427981f4d5a53da52eaa1f70b75170bd23c2de46).
The [bootstrap script](../../scripts/bootstrap-blood.sh) verifies each
download against a pinned SHA-256. Start with a fresh `.build/toolchain`.
The compiler and its sealed `std-store` must stay together. The build
disables automatic toolchain switching and sets `BLOOD_CPU=generic`.

## Native toolchains

- **Apple Silicon:** use macOS 15+ and Xcode Command Line Tools 16.3+.
  Run `bash scripts/bootstrap-blood.sh`. To also prepare the Intel compiler,
  run `bash scripts/bootstrap-blood.sh --with-intel` instead. It builds
  `blood.drive.main` for `macos-x64` in an isolated upstream workspace.
- **Intel Mac:** extract `intel.tgz` from the trusted `bootstrap-macos`
  artifact of the matching [native workflow](../../.github/workflows/native.yml)
  into `.build/toolchain/`. Alternatively copy `blood-x86_64` as `blood`,
  plus `LICENSE` and `REVISION`, from the Apple Silicon toolchain.
  Run `bash scripts/bootstrap-blood.sh --native-store` on Intel. The
  Apple Silicon standard library cannot be reused.
- **Linux:** use Ubuntu 24.04 x86_64 or arm64, Clang and LLD 19, patchelf,
  and the Wayland, XCB, xkbcommon, HarfBuzz, FreeType, Fontconfig and Vulkan
  prerequisites in the native workflow. Run `bash scripts/bootstrap-blood.sh`.
  This also verifies wgpu-native `v29.0.1.1`. Install its public headers
  in Blood's trusted include tree:

  ```sh
  sudo install -Dm644 .build/toolchain/wgpu/include/webgpu/*.h -t /usr/local/include/bloodio-v29/webgpu
  ```

  `scripts/linux/clang` gives test executables a build-time library path.
  Packaging resets the application runpath to `$ORIGIN` and checks resolution
  with `LD_LIBRARY_PATH` removed.
- **Windows x64:** install Git Bash, LLVM with `lld-link`, Visual Studio
  C++ Build Tools, Windows SDK, 7-Zip, PowerShell 7 and Inno Setup 6.
  Use LF checkouts and run `bash scripts/bootstrap-blood.sh` from Git Bash.
  Keep `lld-link` on `PATH`. The build generates a delay-load import library
  from the libmpv symbols in `Core/package.blood` so isolated tests can start
  without a system-wide DLL. The compiler's Windows support is experimental.

`BLOOD_BIN` can point to an existing matching compiler. The Linux build
still needs the verified renderer. See [Contributing](../../CONTRIBUTING.md)
for test and packaging commands.

## Locked dependencies

`Core/package.lock` and `Artwork/package.lock` record revisions and content
hashes. BloodHeroUI is pinned at
[`9ba142d`](https://github.com/Porabuild/BloodHeroUI/tree/9ba142db506c52d034abbe92f3d2b79d4418cfe3).
The build-only BloodUI generator uses
[`8e129c5`](https://github.com/Mail-0/BloodUI/tree/8e129c536e8def87f799469c1e4cc00bcd188736).
Only `ui.desktop` uses [juddisjudd's `9a61ebb`](https://github.com/juddisjudd/blood/commit/9a61ebb830e580c2813a07f00ff2e31fdb717ba4)
for [the Windows header issue](https://github.com/anomalyco/blood/issues/214).
Blood requires all `ui.*` packages to use one repository URL, so this
commit is resolved through the shared GitHub fork network. Verify its
locked hash and review the package diff before changing the pin.
