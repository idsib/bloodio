#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
exe=
case "$(uname -s)" in
  MINGW*|MSYS*) exe=.exe; compiler=bin/blood.exe ;;
  Darwin) compiler=blood; export MACOSX_DEPLOYMENT_TARGET=15.0 ;;
  Linux) compiler=blood; export BLOOD_CC="$root/scripts/linux/clang" ;;
  *) exit 1 ;;
esac
blood=${BLOOD_BIN:-"$root/.build/toolchain/$compiler"}
if [[ ! -x $blood ]]; then
  echo "Missing Blood compiler. Follow docs/adr/001-blood.md." >&2
  exit 1
fi
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CPU=generic
"$blood" --version | grep -E '^blood 0\.0\.25( |$)'
out="$root/.build/desktop"
mkdir -p "$out"
cd "$root"
if [[ -n $exe ]]; then python scripts/runtime.py "$@"; else python3 scripts/runtime.py "$@"; fi
for package in Artwork Core; do
  cd "$root/$package"
  if [[ $package == Core && -n $exe ]]; then export PATH="$out:$PATH"; fi
  "$blood" pkg fetch
  if [[ ${1:-} == test ]]; then
    # Scope the generator to its source; unused BloodUI app services need no host privileges.
    scope=.
    if [[ $package == Artwork ]]; then scope=main.blood; fi
    "$blood" check "$scope"
    "$blood" lint "$scope"
    if [[ $package == Core && $(uname -s) == Darwin ]]; then
      BLOOD_CC="$root/scripts/test-clang" "$blood" test --release
    else
      "$blood" test --release
    fi
  fi
  if [[ $package == Artwork ]]; then
    "$blood" build --release -o "$out/artwork$exe"
    "$out/artwork$exe" ../assets ../.build/desktop/bloodio.rgba
  else
    "$blood" build --release -o "$out/Bloodio$exe"
    if [[ $(uname -s) == Linux ]]; then
      cp "$root/.build/toolchain/wgpu/lib/libwgpu_native.so" "$out/"
      patchelf --set-rpath '$ORIGIN' "$out/Bloodio"
      env -u LD_LIBRARY_PATH ldd "$out/Bloodio" | grep 'libwgpu_native.so => .*desktop/libwgpu_native.so'
    fi
    if [[ ${1:-} == test ]]; then "$out/Bloodio$exe" --peer-check; fi
  fi
done
