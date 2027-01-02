#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/core.sh test
if [[ $(uname -s) == Darwin ]]; then python3 scripts/check-migration.py; fi
bin=.build/desktop/Bloodio
case $(uname -s) in MINGW*|MSYS*) bin+=.exe ;; esac
for scene in home navigation search-focus carousel shelves recents profiles settings spanish providers trakt player caption-style playing tracks audio captions video sources next; do
  echo "Rendering $scene"
  rm -f ".build/$scene.png"
  "$bin" --snapshot ".build/$scene.png" "$scene"
  test -s ".build/$scene.png"
done
for check in "$@"; do
  echo "Running $check"
  case "$check" in
    --live|--player-check|--vault-check) "$bin" "$check" ;;
    *) echo "Unknown check: $check" >&2; exit 1 ;;
  esac
done
