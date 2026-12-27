#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bin=".build/$(uname -m)/tests"
temp=$(mktemp -d "$PWD/.build/benchmark.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
export BLOODIO_BENCHMARK_CLIP="$temp/clip.mp4"
sw_vers >&2
sysctl hw.model machdep.cpu.brand_string hw.logicalcpu hw.memsize >&2
"$bin" --write-clip
"$bin" --benchmark
