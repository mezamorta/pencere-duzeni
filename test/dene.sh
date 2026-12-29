#!/bin/zsh
# Testler: sanal monitör + deneme pencereleri. Gerçek düzen kaydına ve gerçek pencerelere dokunmaz. Terminalin Erişilebilirlik izni olmalı.
# Kullanım: ./dene.sh          → tak-çıkar ve bilinmeyen monitör
#           ./dene.sh hizli    → monitör takmadan: kaydet, pencereleri dağıt, uygula
#           ./dene.sh tam      → tak-çıkar, bir pencere tam ekranken (ekran birkaç kez kayar)
#           ./dene.sh chrome   → ayrı profille açılan geçici Chrome'da taşıma ve tam ekran
set -u
cd "${0:A:h}"
mod=${1:-}
t=$(mktemp -d); export PENCERE_DIL=tr PENCERE_KLASOR=$t/veri; mkdir -p $PENCERE_KLASOR
[[ $mod == tam ]] && export TAM=1 || export TAM=0
pids=()
trap 'kill $pids 2>/dev/null; sleep 0.5; rm -rf $t 2>/dev/null' EXIT INT TERM
b="$t/Pencere Test.app/Contents"; mkdir -p "$b/MacOS"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" ../kaynak/Cekirdek.swift ../kaynak/main.swift -framework ServiceManagement -o $t/pd & d1=$!
clang -fobjc-arc -undefined dynamic_lookup -framework Cocoa sanal-monitor.m -o $t/sanal 2>/dev/null & d2=$!
swiftc pencereler.swift -o "$b/MacOS/pencere-test" & d3=$!
wait $d1 && wait $d2 && wait $d3 || { echo "derleme hatası"; exit 1 }
G=$PENCERE_KLASOR/gunluk.log; touch $G
bekle() { local i; for i in {1..60}; do (( $(grep -c "$1" $G) >= $2 )) && return 0; sleep 0.5; done; echo "ZAMAN AŞIMI: $1 x$2"; return 1 }
kiyas() { diff $t/$2 $t/$3 >/dev/null && echo "$1: TAMAM" || { echo "$1: FARKLI"; diff $t/$2 $t/$3 } }
ayar() { echo '{"otomatik":true,"uygulamalar":["'$1'"],"basligaGore":["io.github.mezamorta.pencere-test"],"duzenler":[]}' > $PENCERE_KLASOR/duzenler.json }

if [[ $mod == chrome ]]; then
  ayar com.google.Chrome
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --user-data-dir=$t/profil --no-first-run --no-default-browser-check --window-position=100,100 --window-size=900,700 about:blank >/dev/null 2>&1 &
  export PENCERE_PID=$!; pids+=$PENCERE_PID
  for i in {1..30}; do $t/pd --listele | grep -q . && break; sleep 0.5; done; sleep 1
  yaz() { python3 -c "
import json,sys
p='$PENCERE_KLASOR/duzenler.json'; d=json.load(open(p)); k=d['duzenler'][0]['pencereler'][0]
k['x'],k['y'],k['w'],k['h']=map(float,sys.argv[1:5]); k['tamEkran']=sys.argv[5]=='1'; json.dump(d,open(p,'w'))" $@ }
  $t/pd --kaydet; $t/pd --listele
  echo "== taşı"; yaz 40 60 1200 900 0; $t/pd --uygula; $t/pd --listele
  echo "== tam ekran yap"; yaz 40 60 1200 900 1; $t/pd --uygula; $t/pd --listele
  echo "== tam ekrandan çıkar ve taşı"; yaz 300 100 1000 800 0; $t/pd --uygula; $t/pd --listele
  exit
fi

plutil -create xml1 "$b/Info.plist"; plutil -insert CFBundleIdentifier -string io.github.mezamorta.pencere-test "$b/Info.plist"
plutil -insert CFBundleExecutable -string pencere-test "$b/Info.plist"; plutil -insert CFBundlePackageType -string APPL "$b/Info.plist"
codesign --force --sign - "$t/Pencere Test.app" 2>/dev/null
ayar io.github.mezamorta.pencere-test
"$b/MacOS/pencere-test" 2>/dev/null & tp=$!; pids+=$tp; sleep 1.5
echo "== 1. ilk düzen"; $t/pd --kaydet; $t/pd --listele | tee $t/a.txt
if [[ $mod == hizli ]]; then
  kill -USR2 $tp; sleep 0.5; echo "== 2. pencereler dağıtıldı"; $t/pd --listele | tee $t/d.txt
  cmp -s $t/a.txt $t/d.txt && { echo "pencereler dağılmadı, test geçersiz"; exit 1 }
  echo "== 3. uygula"; $t/pd --uygula; $t/pd --listele > $t/a2.txt; kiyas "uygulayınca düzen" a.txt a2.txt
  exit
fi
$t/sanal 7001 1920 1080 & sp=$!; pids+=$sp; sleep 3
kill -USR1 $tp; sleep 3
echo "== 2. sanal monitör takıldı, pencereler oraya dizildi"; $t/pd --kaydet; $t/pd --listele | tee $t/b.txt
PENCERE_GECIKME=2 $t/pd & pids+=$!; bekle açıldı 1
echo "== 3. monitör ÇIKTI"; kill $sp; bekle uygulandı 2; $t/pd --listele | tee $t/a2.txt
kill -USR2 $tp; sleep 0.5
echo "== 4. pencereler dağıtıldı, monitör TAKILDI"; $t/sanal 7001 1920 1080 & sp=$!; pids+=$sp; bekle uygulandı 4; $t/pd --listele | tee $t/b2.txt
if [[ $mod != tam ]]; then
  echo "== 5. bilinmeyen monitör"; kill $sp; bekle uygulandı 6; $t/pd --listele > $t/c1.txt
  $t/sanal 7002 1600 900 & sp=$!; pids+=$sp; bekle 7002 1; sleep 1; $t/pd --listele > $t/c2.txt
fi
echo "== SONUÇ"
kiyas "çıkınca düzen" a.txt a2.txt; kiyas "takınca düzen" b.txt b2.txt
[[ $mod == tam ]] || kiyas "bilinmeyende dokunmadı" c1.txt c2.txt
echo "== günlük"; cat $G
