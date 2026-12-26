#!/bin/bash
set -euo pipefail
app=${1:?Pass the path to Bloodio.app}
contents="$app/Contents"
cmp "$contents/Info.plist" Resources/Info.plist
codesign --verify --deep --strict --verbose=2 "$app"
for file in "$contents/MacOS/Bloodio" "$contents/Frameworks/libBloodioCore.dylib"; do
  [[ $(lipo -archs "$file") == "$(uname -m)" ]]
  [[ $(otool -l "$file" | awk '$1 == "minos" {print $2}') == 15.0 ]]
done
[[ $(plutil -extract LSMinimumSystemVersion raw "$contents/Info.plist") == 15.0 ]]
[[ $(plutil -extract CFBundleIconFile raw "$contents/Info.plist") == Bloodio.icns ]]
for file in logo.png Bloodio.icns; do
  cmp "$contents/Resources/$file" "assets/branding/$file"
done
for file in LICENSE docs/licenses/{*.LICENSE,Anton.OFL}; do
  cmp "$contents/Resources/${file##*/}" "$file"
done
"$contents/MacOS/Bloodio" --smoke-test
