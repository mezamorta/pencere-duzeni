<img src="docs/icon.png" width="128" align="right" alt="">

# Pencere Düzeni

Her monitör kurulumunda pencerelerin yerini hatırlayan küçük bir macOS menü çubuğu uygulaması. Monitör takınca ya da çıkarınca pencereler, tam ekran olanlar dahil, o kurulum için kaydettiğin yerlere döner.

Arayüz Türkçe ve İngilizce. [English README](README.md)

## Kurulum

1. `.dmg` dosyasını [Releases](https://github.com/mezamorta/pencere-duzeni/releases/latest) sayfasından indir, aç ve **Pencere Düzeni**'ni **Applications** klasörüne sürükle.
2. Uygulamalar'dan aç. Uygulama Apple'ın onayından (notarization) geçmediği için macOS ilk açılışı engeller. Uyarıyı kapat, **Sistem Ayarları → Gizlilik ve Güvenlik**'e git, aşağı kaydır ve **Yine de Aç**'a bas ([Apple'ın anlatımı](https://support.apple.com/tr-tr/102445)).
3. **Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik**'te izin ver. macOS, başka uygulamaların pencerelerini taşıyan her uygulamadan bunu ister.

macOS 13 ya da üstü gerekir. İmzasız bir dosya çalıştırmak istemezsen [kendin derleyebilirsin](#kaynaktan-derleme).

Yeni sürüm kurunca Erişilebilirlik izni yeniden verilmeli. Anahtar açık göründüğü halde uygulama izin yok diyorsa, onu listeden **−** ile çıkarıp yeniden ekle.

## Kullanım

1. Pencereleri istediğin gibi diz.
2. Menü çubuğundaki simgeye tıkla, **Bu düzeni kaydet**'i seç. Her monitör kurulumunda bir kez yap.

Monitörler değişince uygulama yaklaşık 3 saniye bekler, o kurulumun düzenini uygular, sonra bir kez daha bakar. **Şimdi uygula** aynısını elle yapar. Tanımadığı kurulumda pencerelere dokunmaz, kaydetmeyi önerir.

- **İzlenen uygulamalar:** yalnız işaretlediklerin kaydedilir ve taşınır. Başta VS Code, Chrome ve Safari işaretlidir.
- **Düzeni şimdiki haliyle güncelle:** bu kurulumun kaydını yeniler. O an kapalı olan uygulamaların ve VS Code klasörlerinin eski yeri korunur.
- **Mac açılınca başlat** sen açana kadar kapalıdır.
- **Dil** sistem dilini izler. Yalnız bu uygulama için değiştirmek istersen: Sistem Ayarları → Genel → Dil ve Bölge → Uygulamalar.

## Pencereler nasıl eşleşir

- **Monitörler** kimliğiyle tanınır; kimlik değişmişse ad ve çözünürlükle. Çözünürlük değişirse yerler oranlanır.
- **VS Code** pencereleri klasör adıyla eşleşir. Kayıtta olmayan klasöre dokunulmaz.
- **Chrome** pencereleri profille eşleşir. Otomasyon araçlarının açtığı Chrome'lar (`--headless`, `--remote-debugging-*`, `--user-data-dir`, `--enable-automation`) dışarıda kalır.
- **Diğer uygulamalar** pencere numarasıyla, sonra sırayla eşleşir.

## Sınırlar

- Pencerenin hangi Space'te olduğu saklanmaz; macOS bunun için açık bir yol vermiyor.
- Simge durumundaki pencerelere dokunulmaz.
- Düzen uygulandıktan sonra açılan uygulama kendiliğinden yerleşmez. **Şimdi uygula**'yı kullan.
- VS Code profili kullanıyorsan pencere başlığında profil adı klasör adının önüne geçer. Klasörlerini aşağıdaki `etiketler` ayarına yazınca düzelir.
- Başka Space'lerdeki pencereler macOS'un özel fonksiyonlarıyla bulunur; bir macOS güncellemesi bu kısmı bozabilir.

**Denendiği ortam:** Apple silicon, macOS 27.3. Intel derlemesi, eski macOS sürümleri, kapak kapalı kullanım, uyku sırasındaki değişiklikler ve "Mac açılınca başlat" denenmedi.

## Gizlilik

Uygulama internete bağlanmaz. Düzenler ve günlük `~/Library/Application Support/Pencere Duzeni/` klasöründe kalır. İçlerinde klasör adları ve Chrome profil adları bulunur, profil adında e-posta adresin geçebilir; bir issue'ya eklemeden önce bak.

## Ayar dosyası

O klasördeki `duzenler.json`'da menüde olmayan iki ayar var. Değiştirmeden önce uygulamadan çık.

| Anahtar | Anlamı |
|---|---|
| `etiketler` | VS Code klasörlerinin menüde görünecek adı, ör. `{"proje": "İş"}` |
| `basligaGore` | Pencereleri, VS Code'daki gibi başlık sonundaki klasör adıyla ayırt edilen uygulamaların bundle ID'leri |

## Kaynaktan derleme

Xcode Command Line Tools gerekir (`xcode-select --install`).

```sh
./kur.sh        # derler, /Applications'a kurar, açar
./derle.sh      # yalnız derler (build/)
./paketle.sh    # .dmg üretir
```

`test/dene.sh hizli` deneme pencerelerini kaydeder, dağıtır ve yerine koyar. `test/dene.sh` aynısını sanal monitör takıp çıkararak yapar. İkisinde de terminalin Erişilebilirlik izni olmalı.

## Lisans

[MIT](LICENSE)
