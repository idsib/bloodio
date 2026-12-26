#!/bin/bash
# Build the compiler containing Blood #6212 from its upstream release seed.
set -euo pipefail
case "$(uname -sm):${1:-}" in
  'Darwin arm64:'|'Darwin arm64:--with-intel'|'Darwin x86_64:--native-store') ;;
  *) echo "Bootstrap on Apple Silicon, or use --native-store with the Intel compiler." >&2; exit 1 ;;
esac
root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/.build/toolchain"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/bloodio.XXXXXXXX")
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
rev=e83dea253205952e73833e9725eb1e62f99694c1
export SOURCE_DATE_EPOCH=0 BLOOD_TOOLCHAIN_AUTO=0 MACOSX_DEPLOYMENT_TARGET=15.0
cd "$tmp"
download() {
  curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 "$1" -o "$2"
  echo "$3  $2" | shasum -a 256 -c -
}
download "https://codeload.github.com/anomalyco/blood/tar.gz/$rev" \
  src.tgz 672aa6907fbba3dcdc99916c84e12d33e4f1b2635e311c675a09d2dd0d864c87
tar -xzf src.tgz
sh "blood-$rev/tools/stage-bootstrap-ws.sh" "$tmp/workspace"
if [[ ${1:-} == --native-store ]]; then
  [[ $(cat "$out/REVISION") == "$rev" && ! -e "$out/std-store" ]]
  lipo "$out/blood" -verify_arch x86_64
  cd workspace
  BLOOD_STD_STORE=0 "$out/blood" build --std-store "$tmp/std-store"
  mv "$tmp/std-store" "$out/"
  exit 0
fi
download https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-macos-arm64.tar.gz \
  seed.tgz f211878a859e2c230a952092a10b07979783afc18d68ab321f4ea927c3e34355
mkdir seed tools
tar -xzf seed.tgz -C seed
cd workspace
"$tmp/seed/blood" build blood.drive.main -o "$tmp/tools/blood"
BLOOD_STD_STORE=0 "$tmp/tools/blood" build --std-store "$tmp/tools/std-store"
"$tmp/tools/blood" --version
if [[ ${1:-} == --with-intel ]]; then
  "$tmp/tools/blood" build --target macos-x64 blood.drive.main -o "$tmp/tools/blood-x86_64"
  lipo "$tmp/tools/blood-x86_64" -verify_arch x86_64
fi
cp "$tmp/blood-$rev/LICENSE" "$tmp/tools/LICENSE"
echo "$rev" > "$tmp/tools/REVISION"
mkdir -p "$root/.build"
if [[ -d $out ]]; then
  chmod -R u+w "$out"
  rm -rf "$out"
fi
mv "$tmp/tools" "$out"
