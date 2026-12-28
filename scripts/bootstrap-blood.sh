#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/.build/toolchain"
rev=427981f4d5a53da52eaa1f70b75170bd23c2de46
export SOURCE_DATE_EPOCH=0 BLOOD_TOOLCHAIN_AUTO=0
mkdir -p "$root/.build"
tmp=$(mktemp -d "$root/.build/bootstrap.XXXXXXXX")
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
cd "$tmp"
download() {
  curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 "$1" -o "$2"
  if command -v sha256sum >/dev/null; then
    echo "$3  $2" | sha256sum -c -
  else
    echo "$3  $2" | shasum -a 256 -c -
  fi
}
case "$(uname -sm):${1:-}" in
  'Darwin arm64:'|'Darwin arm64:--with-intel')
    archive=macos-arm64.tar.gz
    sum=d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566 ;;
  'Darwin x86_64:--native-store') ;;
  'Linux x86_64:')
    archive=linux-x86_64.tar.gz
    sum=0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84
    gpu=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;;
  'Linux aarch64:')
    archive=linux-arm64.tar.gz
    sum=68a0dd09f4386ee8a39c4120857e015fc94afa1830ca98341bb7a0fb294b2249
    gpu=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;;
  MINGW*' x86_64:'|MSYS*' x86_64:')
    archive=windows-x86_64.zip
    sum=5a1b0c39c73243f5371d05e60f9f9880255f1d8e3b5069a86c4c77f4bf81b914 ;;
  *) echo "Unsupported host or bootstrap option. See docs/adr/001-blood.md." >&2; exit 1 ;;
esac
if [[ -n ${1:-} ]]; then
  export MACOSX_DEPLOYMENT_TARGET=15.0
  download "https://codeload.github.com/anomalyco/blood/tar.gz/$rev" src.tgz \
    dfb8e56d2ba0c6db691c971b5eaff9f90c2eaffb21c30b80cf037b14817ba0a6
  tar -xzf src.tgz
  sh "blood-$rev/tools/stage-bootstrap-ws.sh" "$tmp/workspace"
fi
if [[ ${1:-} == --native-store ]]; then
  [[ $(cat "$out/REVISION") == "$rev" && ! -e "$out/std-store" ]]
  lipo "$out/blood" -verify_arch x86_64
  cd workspace
  BLOOD_STD_STORE=0 "$out/blood" build --std-store "$tmp/std-store"
  mv "$tmp/std-store" "$out/"
  exit 0
fi
if [[ -e $out || -L $out ]]; then echo "Use a fresh .build/toolchain directory." >&2; exit 1; fi
download "https://github.com/anomalyco/blood/releases/download/v0.0.25/blood-0.0.25-$archive" "$archive" "$sum"
mkdir tools
if [[ $archive == *.zip ]]; then
  7z x "$archive" -otools -y -bso0
else
  tar xzf "$archive" -C tools
fi
echo "$rev" > tools/REVISION
if [[ ${1:-} == --with-intel ]]; then
  (cd workspace && BLOOD_STD_STORE=0 "$tmp/tools/blood" build --target macos-x64 blood.drive.main -o "$tmp/tools/blood-x86_64")
  lipo tools/blood-x86_64 -verify_arch x86_64
elif [[ -n ${gpu:-} ]]; then
  download "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-$(uname -m)-release.zip" wgpu.zip "$gpu"
  unzip -q wgpu.zip 'include/webgpu/*' 'lib/libwgpu_native.so' -d tools/wgpu
fi
mv tools "$out"
