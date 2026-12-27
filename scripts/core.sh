#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
blood=${BLOOD_BIN:-"$root/.build/toolchain/blood"}
if [[ ! -x $blood ]]; then
  echo "Missing Blood compiler. Follow docs/adr/001-blood.md." >&2
  exit 1
fi
export BLOOD_TOOLCHAIN_AUTO=0 MACOSX_DEPLOYMENT_TARGET=15.0
out="$root/.build/$(uname -m)"
mkdir -p "$out"
cd "$root/Core"
"$blood" pkg fetch
if [[ ${1:-} == test ]]; then
  "$blood" check
  "$blood" lint
  "$blood" test --release
fi
lib="$out/libBloodioCore.dylib"
"$blood" build bloodio --release --emit cdylib --emit-header "$out/BloodioCore.h" -o "$lib"
install_name_tool -id @rpath/libBloodioCore.dylib "$lib"
lipo "$lib" -verify_arch "$(uname -m)"
codesign --force --sign - "$lib"
