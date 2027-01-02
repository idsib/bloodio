#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_SERIAL:?Choose a dedicated Android TV emulator}"
[[ "$ANDROID_SERIAL" == emulator-* ]] || exit 2
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/build-tools/35.0.0:$PATH"
android="$ANDROID_HOME/platforms/android-35/android.jar"
out=$(mktemp -d "$PWD/.build/tv/test.XXXXXXXX")
mkdir -p "$out"/{res/raw,classes,dex}
"${FFMPEG:-ffmpeg}" -loglevel error -f lavfi -i testsrc2=size=480x270:rate=24 -an -t 24 -c:v libx264 -preset ultrafast -g 24 -pix_fmt yuv420p "$out/res/raw/pattern.mp4"
aapt2 compile --dir "$out/res" -o "$out/resources.zip"
aapt2 link -I "$android" -0 mp4 -o "$out/test.apk" --manifest AndroidTV/test/AndroidManifest.xml "$out/resources.zip"
javac --release 8 -classpath "$android" -d "$out/classes" AndroidTV/test/RemoteTest.java
jar cf "$out/classes.jar" -C "$out/classes" .
d8 --min-api 23 --lib "$android" --output "$out/dex" "$out/classes.jar"
(cd "$out/dex" && zip -q "$out/test.apk" classes.dex)
zipalign -f 4 "$out/test.apk" "$out/aligned.apk"
apksigner sign --ks .build/tv/debug.jks --ks-pass pass:android --out "$out/signed.apk" "$out/aligned.apk"
adb install -r dist/Bloodio-TV.apk
adb install -r "$out/signed.apk"
adb shell am instrument -w io.github.idsib.bloodio.tv.test/.RemoteTest >"$out/result"
grep -E '^INSTRUMENTATION_(CODE|RESULT): (failure=|result=|-?[0-9])' "$out/result"
grep -q 'result=PASS' "$out/result"
