#!/bin/bash
set -euo pipefail
app=${1:?Pass the path to Bloodio.app}
contents="$app/Contents"
codesign --verify --deep --strict --verbose=2 "$app"
for file in "$contents/MacOS/Bloodio" "$contents/Frameworks/libBloodioCore.dylib"; do
  [[ $(lipo -archs "$file") == "$(uname -m)" ]]
done
[[ $(plutil -extract CFBundleIconFile raw "$contents/Info.plist") == Bloodio.icns ]]
for file in logo.png Bloodio.icns; do
  cmp "$contents/Resources/$file" "assets/branding/$file"
done
"$contents/MacOS/Bloodio" --smoke-test
