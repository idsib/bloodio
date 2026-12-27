#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/$(uname -m)"
bash scripts/core.sh test
xcrun swiftc -target "$(uname -m)-apple-macosx15.0" -O -warnings-as-errors \
  -import-objc-header "$out/BloodioCore.h" -L "$out" -lBloodioCore \
  -Xlinker -rpath -Xlinker @executable_path \
  Sources/*.swift Tests/*.swift Benchmarks/Workload.swift -o "$out/tests"
"$out/tests" "$@" | tee "$out/test.log"
grep -qx 'All native tests passed' "$out/test.log"
