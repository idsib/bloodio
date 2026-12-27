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
