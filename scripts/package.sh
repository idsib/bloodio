#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/test.sh "$@"
bash scripts/app.sh --tested-core
/usr/bin/python3 -m venv .build/packaging
python=.build/packaging/bin/python
"$python" -m pip install --disable-pip-version-check --only-binary=:all: --require-hashes \
  -r scripts/installer-requirements.txt
"$python" scripts/dmg.py
arch=$(uname -m)
work=$(mktemp -d "$PWD/dist/archive.XXXXXX")
trap 'rm -rf "$work"' EXIT
name="Bloodio-macOS-$arch.zip"
ditto -c -k --keepParent --norsrc --noextattr ".build/$arch/Bloodio.app" "$work/$name"
ditto -x -k "$work/$name" "$work/extracted"
bash scripts/check-app.sh "$work/extracted/Bloodio.app"
mv "$work/$name" "dist/$name"
echo "Validated standalone app archive and launch: $arch"
