#!/bin/bash
set -euo pipefail
app=${1:?Pass the path to Bloodio.app}
contents="$app/Contents"
cmp "$contents/Info.plist" Resources/Info.plist
codesign --verify --deep --strict --verbose=2 "$app"
for file in "$contents/MacOS/Bloodio" "$contents/Frameworks/libBloodioCore.dylib"; do
  [[ $(lipo -archs "$file") == "$(uname -m)" ]]
  [[ $(otool -l "$file" | awk '$1 == "minos" {print $2}') == 15.0 ]]
  otool -L "$file" | awk 'NR > 1 && $1 !~ /^\/(System\/Library|usr\/lib)\// && $1 != "@rpath/libBloodioCore.dylib" {exit 1}'
done
[[ $(plutil -extract LSMinimumSystemVersion raw "$contents/Info.plist") == 15.0 ]]
[[ $(plutil -extract CFBundleIconFile raw "$contents/Info.plist") == Bloodio.icns ]]
for file in logo.png Bloodio.icns; do
  cmp "$contents/Resources/$file" "assets/branding/$file"
done
for file in LICENSE docs/licenses/{*.LICENSE,*.NOTICE,Anton.OFL}; do
  cmp "$contents/Resources/${file##*/}" "$file"
done
executable=$(cd "$contents/MacOS" && pwd)/Bloodio
cd /
env -u DYLD_LIBRARY_PATH -u DYLD_FRAMEWORK_PATH "$executable" --smoke-test
