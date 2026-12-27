#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
arch=$(uname -m)
case $arch in arm64|x86_64) ;; *) exit 1 ;; esac
out="$PWD/.build/$arch"
app="$out/Bloodio.app"
contents="$app/Contents"
if [[ ${1:-} != --tested-core ]]; then bash scripts/core.sh; fi
rm -rf "$app"
mkdir -p "$contents"/{MacOS,Resources,Frameworks}
cp Resources/Info.plist "$contents"
plutil -lint "$contents/Info.plist"
cp assets/branding/{Bloodio.icns,logo.png} LICENSE docs/licenses/{*.LICENSE,*.NOTICE,Anton.OFL} "$contents/Resources/"
cp "$out/libBloodioCore.dylib" "$contents/Frameworks/"
xcrun swiftc -target "$arch-apple-macosx15.0" -O -whole-module-optimization -warnings-as-errors \
  -import-objc-header "$out/BloodioCore.h" -L "$out" -lBloodioCore \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  -Xlinker -dead_strip Sources/*.swift Sources/App/main.swift -o "$contents/MacOS/Bloodio"
sign=(--force --sign -)
if [[ -n ${BLOODIO_IDENTITY:-} ]]; then
  sign=(--force --sign "$BLOODIO_IDENTITY" --options runtime --timestamp)
fi
codesign "${sign[@]}" "$contents/Frameworks/libBloodioCore.dylib"
codesign "${sign[@]}" "$app"
bash scripts/check-app.sh "$app"
