#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case $(uname -m) in
  x86_64) arch=x86_64; deb=amd64 ;;
  aarch64) arch=arm64; deb=arm64 ;;
  *) exit 1 ;;
esac
out="dist/Bloodio-Linux-$arch"
temp=$(mktemp -d "$PWD/.build/package.XXXXXX")
trap 'rm -rf "$temp"' EXIT
tar -czf "$out.tar.gz" -C .build/portable Bloodio
tar -xzf "$out.tar.gz" -C "$temp"
"$temp/Bloodio/Bloodio" --window-check
"$temp/Bloodio/Bloodio" --snapshot "$temp/portable.png" profiles
test -s "$temp/portable.png"
base="$temp/deb"
mkdir -p "$base"/{DEBIAN,usr/{bin,lib,share/{applications,icons/hicolor/1024x1024/apps}}}
cp -R "$temp/Bloodio" "$base/usr/lib/bloodio"
ln -s ../lib/bloodio/Bloodio "$base/usr/bin/bloodio"
cp assets/branding/app-icon.png "$base/usr/share/icons/hicolor/1024x1024/apps/bloodio.png"
cat > "$base/usr/share/applications/bloodio.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Bloodio
Exec=bloodio
Icon=bloodio
Terminal=false
Categories=AudioVideo;Video;Player;
EOF
cat > "$base/DEBIAN/control" <<EOF
Package: bloodio
Version: 5.0.0
Architecture: $deb
Maintainer: Bloodio contributors <idsib@users.noreply.github.com>
Section: video
Priority: optional
Depends: libc6 (>= 2.39), libgcc-s1, libwayland-client0, libxcb1, libxcb-randr0, libxkbcommon0, libfontconfig1, libfreetype6, libharfbuzz0b, libvulkan1, curl, libmpv2 (>= 0.37), xdg-utils, zenity | kdialog, libsecret-tools
Recommends: mesa-vulkan-drivers, gnome-keyring
Description: Native Bloodio desktop media client
EOF
dpkg-deb --root-owner-group --build "$base" "$out.deb"
dpkg-deb --extract "$out.deb" "$temp/check"
"$temp/check/usr/bin/bloodio" --window-check
"$temp/check/usr/bin/bloodio" --snapshot "$temp/deb.png" home
test -s "$temp/deb.png"
