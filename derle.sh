#!/bin/zsh
# Builds "build/Pencere Düzeni.app" (Apple Silicon + Intel). Needs only the Xcode Command Line Tools.
# "build/Pencere Düzeni.app"i derler (Apple Silicon + Intel). Yalnız Xcode Command Line Tools ister.
set -euo pipefail
cd "${0:A:h}"

app="$PWD/build/Pencere Düzeni.app"
exe="PencereDuzeni"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

isler=()
for a in arm64 x86_64; do
  swiftc -O -swift-version 5 -target $a-apple-macos13.0 kaynak/Cekirdek.swift kaynak/main.swift \
    -framework ServiceManagement -o "$tmp/$a" 2>"$tmp/$a.log" & isler+=$!
done
{ swiftc kaynak/ikon.swift -o "$tmp/ikon" && "$tmp/ikon" "$tmp/$exe.iconset" && iconutil -c icns "$tmp/$exe.iconset" -o "$tmp/$exe.icns" } 2>"$tmp/ikon.log" & isler+=$!
for i in $isler; do wait $i || { cat "$tmp"/*.log >&2; exit 1 }; done

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$app/Contents/MacOS/$exe"
cp "$tmp/$exe.icns" "$app/Contents/Resources/"
cp kaynak/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app" 2>/dev/null     # ad-hoc: no Apple Developer ID
codesign --verify --strict "$app"
echo "$app"
