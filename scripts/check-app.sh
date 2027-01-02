#!/bin/bash
set -euo pipefail
app=${1:?Pass the path to Bloodio.app}
contents="$app/Contents"
cmp "$contents/Info.plist" Resources/Info.plist
codesign --verify --deep --strict --verbose=2 "$app"
file="$contents/MacOS/Bloodio"
[[ $(lipo -archs "$file") == "$(uname -m)" ]]
[[ $(lipo -archs "$contents/MacOS/bloodio-peer") == "$(uname -m)" ]]
cmp "$contents/Resources/Peer.NOTICE" .build/desktop/Peer.NOTICE
for font in {Inter,OpenSans,Roboto}; do
  cmp "$contents/Resources/$font.OFL" ".build/desktop/$font.OFL"
  for weight in Regular Bold; do
    cmp "$contents/Resources/CaptionFonts/$font-$weight.ttf" ".build/desktop/CaptionFonts/$font-$weight.ttf"
  done
done
[[ $(otool -l "$file" | awk '$1 == "minos" {print $2}') == 15.0 ]]
lib="$contents/Frameworks/libmpv.dylib"
[[ $(lipo -archs "$lib") == "$(uname -m)" ]]
otool -L "$file" "$lib" | awk '/^[[:space:]]/ && $1 != "@rpath/libmpv.dylib" && ($1 !~ /^\/(System\/Library|usr\/lib)\// || $1 ~ /libswift/) {exit 1}'
[[ $(plutil -extract LSMinimumSystemVersion raw "$contents/Info.plist") == 15.0 ]]
[[ $(plutil -extract CFBundleIconFile raw "$contents/Info.plist") == Bloodio.icns ]]
for file in logo.png Bloodio.icns; do
  cmp "$contents/Resources/$file" "assets/branding/$file"
done
for file in LICENSE docs/licenses/{*.LICENSE,*.NOTICE,Anton.OFL}; do
  cmp "$contents/Resources/${file##*/}" "$file"
done
executable=$(cd "$contents/MacOS" && pwd)/Bloodio
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd /
env -u DYLD_LIBRARY_PATH -u DYLD_FRAMEWORK_PATH "$executable" --snapshot "$work/home.png" home
test -s "$work/home.png"
