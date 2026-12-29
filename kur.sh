#!/bin/zsh
# Builds from source, installs to /Applications and opens it.   ./kur.sh --acma → do not open
# Kaynaktan derler, /Applications'a kurar ve açar.              ./kur.sh --acma → açmaz
# The ad-hoc signature changes with every build, so macOS asks for Accessibility access again.
# Ad-hoc imza her derlemede değişir; Erişilebilirlik izni yeniden verilmeli.
set -euo pipefail
cd "${0:A:h}"

hedef="${HEDEF:-/Applications}/Pencere Düzeni.app"
./derle.sh
[[ -n "${HEDEF:-}" ]] || pkill -x PencereDuzeni 2>/dev/null || true
rm -rf "$hedef"
ditto "build/Pencere Düzeni.app" "$hedef"
# The old grant no longer matches but still looks switched on in the list; remove this app's entry only.
[[ -n "${HEDEF:-}" ]] || tccutil reset Accessibility io.github.mezamorta.pencere-duzeni >/dev/null 2>&1 || true
echo "Installed / Kuruldu: $hedef"
[[ "${1:-}" == "--acma" ]] || open "$hedef"
