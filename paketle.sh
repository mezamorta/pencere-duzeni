#!/bin/zsh
# Builds the app and packs it into build/Pencere-Duzeni-<version>.dmg.
# Uygulamayı derler ve build/Pencere-Duzeni-<sürüm>.dmg olarak paketler.
set -euo pipefail
cd "${0:A:h}"

./derle.sh
surum=$(plutil -extract CFBundleShortVersionString raw kaynak/Info.plist)
dmg="build/Pencere-Duzeni-$surum.dmg"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ditto "build/Pencere Düzeni.app" "$tmp/Pencere Düzeni.app"
ln -s /Applications "$tmp/Applications"
cp kaynak/kurulum.txt "$tmp/Install - Kurulum.txt"
rm -f "$dmg"
hdiutil create -quiet -volname "Pencere Düzeni $surum" -srcfolder "$tmp" -fs HFS+ -format UDZO "$dmg"
hdiutil verify -quiet "$dmg"
shasum -a 256 "$dmg"
