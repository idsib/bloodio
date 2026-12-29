#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) == Darwin ]]
arch=$(uname -m)
case $arch in arm64|x86_64) ;; *) exit 1 ;; esac
out="$PWD/.build/$arch"
app="$out/Bloodio.app"
contents="$app/Contents"
if [[ ${1:-} != --tested-core ]]; then bash scripts/core.sh; fi
rm -rf "$app"
mkdir -p "$contents"/{MacOS,Resources}
cp Resources/Info.plist "$contents"
plutil -lint "$contents/Info.plist"
cp assets/branding/{Bloodio.icns,logo.png} LICENSE docs/licenses/{*.LICENSE,*.NOTICE,Anton.OFL} "$contents/Resources/"
cp .build/desktop/Bloodio "$contents/MacOS/"
mkdir -p "$contents/Frameworks"
cp .build/desktop/lib/libmpv.dylib "$contents/Frameworks/"
install_name_tool -rpath @loader_path/lib @loader_path/../Frameworks "$contents/MacOS/Bloodio"
cp .build/desktop/bloodio.rgba "$contents/Resources/"
sign=(--force --sign -)
if [[ -n ${BLOODIO_IDENTITY:-} ]]; then
  sign=(--force --sign "$BLOODIO_IDENTITY" --options runtime --timestamp)
fi
codesign "${sign[@]}" "$contents/Frameworks/libmpv.dylib"
codesign "${sign[@]}" "$app"
bash scripts/check-app.sh "$app"
