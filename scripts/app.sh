#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) == Darwin ]]
arch=$(uname -m)
case $arch in arm64|x86_64) ;; *) exit 1 ;; esac
out="$PWD/.build/$arch"
app="$out/Bloodio.app"
contents="$app/Contents"
if [[ ${BLOODIO_SKIP_CHECKS:-} != 1 && ${1:-} != --tested-core ]]; then bash scripts/core.sh; fi
rm -rf "$app"
mkdir -p "$contents"/{MacOS,Resources}
cp Resources/Info.plist "$contents"
plutil -lint "$contents/Info.plist"
cp assets/branding/{Bloodio.icns,logo.png} LICENSE docs/licenses/{*.LICENSE,*.NOTICE,Anton.OFL} "$contents/Resources/"
cp .build/desktop/{Bloodio,bloodio-peer} "$contents/MacOS/"
cp .build/desktop/Peer.NOTICE "$contents/Resources/"
cp -R .build/desktop/{CaptionFonts,Inter.OFL,OpenSans.OFL,Roboto.OFL} "$contents/Resources/"
if [[ -n ${BLOODIO_UI_FONTS:-} ]]; then
  for weight in Regular Medium SemiBold Bold; do
    cp "$BLOODIO_UI_FONTS/JetBrainsSans-$weight.ttf" "$contents/Resources/"
  done
fi
mkdir -p "$contents/Frameworks"
cp .build/desktop/lib/libmpv.dylib "$contents/Frameworks/"
install_name_tool -rpath @loader_path/lib @loader_path/../Frameworks "$contents/MacOS/Bloodio"
cp .build/desktop/bloodio.rgba "$contents/Resources/"
sign=(--force --sign -)
if [[ -n ${BLOODIO_IDENTITY:-} ]]; then
  sign=(--force --sign "$BLOODIO_IDENTITY" --options runtime --timestamp)
fi
codesign "${sign[@]}" "$contents/Frameworks/libmpv.dylib"
codesign "${sign[@]}" "$contents/MacOS/bloodio-peer"
codesign "${sign[@]}" "$app"
if [[ ${BLOODIO_SKIP_CHECKS:-} != 1 ]]; then bash scripts/check-app.sh "$app"; fi
