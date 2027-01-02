#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
sdk=${ANDROID_HOME:?Use Android SDK platform 35}
tools="$sdk/build-tools/35.0.0"
android="$sdk/platforms/android-35/android.jar"
export PATH="$JAVA_HOME/bin:$tools:$PATH"
mkdir -p .build/tv dist
out=$(mktemp -d "$PWD/.build/tv/build.XXXXXXXX")
mkdir -p "$out"/{res/drawable-nodpi,res/values,gen,classes,dex}
cp -R AndroidTV/res/. "$out/res/"
cp assets/branding/app-icon.png "$out/res/drawable-nodpi/icon.png"
cp assets/branding/logo.png "$out/res/drawable-nodpi/wordmark.png"
for i in {0..4}; do cp "assets/profiles/$i.png" "$out/res/drawable-nodpi/profile$i.png"; done
# Reuse only the built-in public catalog, never profile or addon settings.
python3 - "$out/res/values/catalog.xml" <<'PY'
from pathlib import Path
import re,sys
source=Path("Core/network.blood").read_text()
base=re.search(r'const CINEMETA: str = "(https://[a-z0-9.-]+)/manifest.json"',source)[1]
redirects=Path("Core/redirects.blood").read_text()
cdn=re.search(r'to == "(https://[a-z0-9.-]+)/\$id/catalog/',redirects)[1]
images=re.search(r'return to == "(https://[a-z0-9.-]+)/\$path"',redirects)[1]
origin=re.search(r'strip_prefix\("(https://[a-z0-9.-]+)/"',redirects.split('priv fn metahub_art')[1])[1]
Path(sys.argv[1]).write_text('<resources>'+''.join(f'<string name="{k}">{v}</string>' for k,v in dict(catalog=base,feeds=cdn,art_base=origin,art_cdn=images).items())+'</resources>')
PY
aapt2 compile --dir "$out/res" -o "$out/resources.zip"
aapt2 link -I "$android" -o "$out/app.apk" --manifest AndroidTV/AndroidManifest.xml --java "$out/gen" "$out/resources.zip"
javac -encoding UTF-8 --release 8 -classpath "$android" -d "$out/classes" $(find AndroidTV/src "$out/gen" -name '*.java')
jar cf "$out/classes.jar" -C "$out/classes" .
d8 --release --min-api 23 --lib "$android" --output "$out/dex" "$out/classes.jar"
(cd "$out/dex" && zip -q "$out/app.apk" classes.dex)
zipalign -f 4 "$out/app.apk" "$out/aligned.apk"
# Local debug identity only. Never read a release keystore.
key=.build/tv/debug.jks
if [[ ! -f $key ]]; then
    (umask 077; keytool -genkeypair -keystore "$key" -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 3650 -storepass android -keypass android -dname 'CN=Android Debug' >"$out/key.log" 2>&1)
fi
apk=dist/Bloodio-TV.apk
apksigner sign --ks "$key" --ks-pass pass:android --out "$apk" "$out/aligned.apk"
apksigner verify "$apk"
zipalign -c 4 "$apk"
aapt dump badging "$apk" | grep '^leanback-launchable-activity:'
ls -lh "$apk"
