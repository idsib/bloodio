#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/test.sh "$@"
mkdir -p dist
case $(uname -s) in
  Linux|MINGW*|MSYS*)
    dest=.build/portable/Bloodio
    rm -rf "$dest"
    mkdir -p "$dest"
    cp .build/desktop/{bloodio.rgba,Peer.NOTICE} assets/branding/app-icon.png LICENSE docs/licenses/* "$dest/"
    cp -R .build/desktop/{Inter*,CaptionFonts,OpenSans.OFL,Roboto.OFL} "$dest/"
    if [[ $(uname -s) == Linux ]]; then
      cp .build/desktop/{Bloodio,bloodio-peer,libwgpu_native.so} "$dest/"
      bash scripts/linux/package.sh
    else
      cp .build/desktop/{Bloodio.exe,bloodio-peer.exe,libmpv-2.dll,LICENSE.LGPL} "$dest/"
      pwsh -NoProfile -File scripts/windows/package.ps1
    fi
    exit 0 ;;
  Darwin) ;;
  *) exit 1 ;;
esac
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
