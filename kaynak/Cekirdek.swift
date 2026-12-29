import Cocoa

// Özel API: başka Space'teki pencereleri de okuyabilmek ve pencere numarası almak için (AltTab, yabai aynı yolu kullanır).
@_silgen_name("_AXUIElementCreateWithRemoteToken") private func AXFromToken(_ d: CFData) -> Unmanaged<AXUIElement>?
@_silgen_name("_AXUIElementGetWindow") private func AXGetWindow(_ e: AXUIElement, _ w: UnsafeMutablePointer<CGWindowID>) -> AXError

// MARK: - Dil

/// Arayüz dili: sistem dili Türkçeyse Türkçe, değilse İngilizce. PENCERE_DIL (tr, en) ile değiştirilebilir.
let turkce = (ProcessInfo.processInfo.environment["PENCERE_DIL"] ?? Locale.preferredLanguages.first ?? "en").hasPrefix("tr")
func L(_ tr: String, _ en: String) -> String { turkce ? tr : en }

// MARK: - Dosya yolları ve günlük

enum Yol {
    static let ozel = ProcessInfo.processInfo.environment["PENCERE_KLASOR"]   // testler gerçek kayda dokunmasın diye
    static let yalnizPid = ProcessInfo.processInfo.environment["PENCERE_PID"].flatMap { Int32($0) }   // test: yalnız bu süreç
    static let klasor: URL = {
        let u = ozel.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Pencere Duzeni")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    static let depo = klasor.appendingPathComponent("duzenler.json")
    static let onceki = klasor.appendingPathComponent("duzenler-onceki.json")
    static let gunluk = klasor.appendingPathComponent("gunluk.log")
}

private let gunlukKilidi = NSLock()
func gunluk(_ s: String) {
    gunlukKilidi.lock(); defer { gunlukKilidi.unlock() }
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let satir = "\(f.string(from: Date())) \(s)\n"
    if let boy = try? FileManager.default.attributesOfItem(atPath: Yol.gunluk.path)[.size] as? Int, boy > 500_000,
       let eski = try? String(contentsOf: Yol.gunluk, encoding: .utf8) {
        try? String(eski.suffix(200_000)).write(to: Yol.gunluk, atomically: true, encoding: .utf8)
    }
    if let h = try? FileHandle(forWritingTo: Yol.gunluk) {
        h.seekToEndOfFile(); h.write(Data(satir.utf8)); try? h.close()
    } else {
        try? Data(satir.utf8).write(to: Yol.gunluk)
    }
}

// MARK: - Kayıt modeli

struct Ekran: Codable, Equatable {
    var uuid: String, ad: String
    var x: Double, y: Double, w: Double, h: Double      // sol üst köşe kökenli genel koordinat
    var cerceve: CGRect { CGRect(x: x, y: y, width: w, height: h) }
}

struct PencereKaydi: Codable {
    var uygulama: String, uygulamaAdi: String
    var anahtar: String                                  // VS Code'da klasör adı, Chrome'da profil, diğerlerinde boş
    var pencereNo: UInt32
    var ekran: String                                    // Ekran.uuid
    var x: Double, y: Double, w: Double, h: Double       // ekranın sol üst köşesine göre
    var tamEkran: Bool
}

struct Duzen: Codable {
    var kimlik: String, ad: String, tarih: Date
    var ekranlar: [Ekran]
    var pencereler: [PencereKaydi]
}

struct Depo: Codable {
    var otomatik = true
    var uygulamalar = ["com.microsoft.VSCode", "com.google.Chrome", "com.apple.Safari"]
    var basligaGore = ["com.microsoft.VSCode"]           // pencereleri başlık sonundaki klasör adıyla ayırt edilenler
    var etiketler: [String: String] = [:]                // isteğe bağlı: klasör adı → menüde görünecek ad
    var duzenler: [Duzen] = []

    static func oku() -> Depo {
        guard let d = try? Data(contentsOf: Yol.depo) else { return Depo() }
        let c = JSONDecoder(); c.dateDecodingStrategy = .iso8601
        do { return try c.decode(Depo.self, from: d) } catch {
            // Okunamayan kaydın üstüne yazma, kenara al.
            let yedek = Yol.klasor.appendingPathComponent("duzenler-bozuk-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: Yol.depo, to: yedek)
            gunluk(L("HATA kayıt dosyası okunamadı, \(yedek.lastPathComponent) olarak saklandı: \(error)", "ERROR could not read the layout file, kept as \(yedek.lastPathComponent): \(error)"))
            return Depo()
        }
    }

    @discardableResult func yaz() -> Bool {
        let c = JSONEncoder(); c.dateEncodingStrategy = .iso8601; c.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let d = try c.encode(self)
            if let eski = try? Data(contentsOf: Yol.depo), eski != d { try? eski.write(to: Yol.onceki, options: .atomic) }
            try d.write(to: Yol.depo, options: .atomic)
            return true
        } catch { gunluk(L("HATA kayıt yazılamadı: \(error)", "ERROR could not write the layout file: \(error)")); return false }
    }
}

extension Depo {
    /// Eksik alan varsayılan değeri alır; eski sürümün kaydı yeni sürümde de okunur.
    init(from c: Decoder) throws {
        self.init()
        let k = try c.container(keyedBy: CodingKeys.self)
        otomatik = try k.decodeIfPresent(Bool.self, forKey: .otomatik) ?? otomatik
        uygulamalar = try k.decodeIfPresent([String].self, forKey: .uygulamalar) ?? uygulamalar
        basligaGore = try k.decodeIfPresent([String].self, forKey: .basligaGore) ?? basligaGore
        etiketler = try k.decodeIfPresent([String: String].self, forKey: .etiketler) ?? etiketler
        duzenler = try k.decodeIfPresent([Duzen].self, forKey: .duzenler) ?? duzenler
    }
}

// MARK: - Ekranlar

enum Ekranlar {
    static func simdi() -> [Ekran] {
        // NSScreen ana iş parçacığı dışında güncellenmeyebilir; listeyi doğrudan CoreGraphics'ten al.
        var n: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &n)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(n))
        CGGetActiveDisplayList(n, &ids, &n)
        let adlar = adlariOku()
        return ids.prefix(Int(n)).filter { CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay }.compactMap { id in
            guard let u = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
            let b = CGDisplayBounds(id)
            let sistemAdi = adlar[id] ?? L("Monitör", "Display")
            let ad = CGDisplayIsBuiltin(id) != 0 && !sistemAdi.hasPrefix("iMac") ? "MacBook" : sistemAdi
            return Ekran(uuid: CFUUIDCreateString(nil, u) as String, ad: ad, x: b.minX, y: b.minY, w: b.width, h: b.height)
        }.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
    }

    private static func adlariOku() -> [CGDirectDisplayID: String] {
        let oku = { () -> [CGDirectDisplayID: String] in
            var s: [CGDirectDisplayID: String] = [:]
            for e in NSScreen.screens {
                if let n = e.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber { s[n.uint32Value] = e.localizedName }
            }
            return s
        }
        return Thread.isMainThread ? oku() : DispatchQueue.main.sync(execute: oku)
    }

    static func kimlik(_ e: [Ekran]) -> String { e.map(\.uuid).sorted().joined(separator: "+") }
    static func ad(_ e: [Ekran]) -> String { e.map(\.ad).joined(separator: " + ") }

    /// Kayıtlı düzendeki ekranları şimdiki ekranlarla eşler. Önce kimlik; kimlik değişmişse (başka port, adaptör) ad ve çözünürlük.
    static func esle(_ kayitli: [Ekran], _ simdi: [Ekran]) -> [String: Ekran]? {
        guard kayitli.count == simdi.count else { return nil }
        var sonuc: [String: Ekran] = [:], kalan = simdi
        for k in kayitli { if let i = kalan.firstIndex(where: { $0.uuid == k.uuid }) { sonuc[k.uuid] = kalan.remove(at: i) } }
        for k in kayitli where sonuc[k.uuid] == nil {
            guard let i = kalan.firstIndex(where: { $0.ad == k.ad && $0.w == k.w && $0.h == k.h }) else { return nil }
            sonuc[k.uuid] = kalan.remove(at: i)
        }
        return sonuc
    }
}

// MARK: - Pencereler

final class Pencere {
    let ax: AXUIElement, no: CGWindowID, pid: pid_t, uygulama: String, uygulamaAdi: String, anahtar: String, etiket: String
    init(ax: AXUIElement, no: CGWindowID, pid: pid_t, uygulama: String, uygulamaAdi: String, anahtar: String, etiket: String) {
        self.ax = ax; self.no = no; self.pid = pid; self.uygulama = uygulama; self.uygulamaAdi = uygulamaAdi; self.anahtar = anahtar; self.etiket = etiket
    }
    var cerceve: CGRect {
        var p = CGPoint.zero, s = CGSize.zero
        if let v = AX.oku(ax, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
        if let v = AX.oku(ax, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
        return CGRect(origin: p, size: s)
    }
    var tamEkran: Bool { AX.oku(ax, "AXFullScreen") as? Bool ?? false }
    var simgeDurumunda: Bool { AX.oku(ax, kAXMinimizedAttribute) as? Bool ?? false }
}

enum Adlar {
    static func etiket(_ uygulama: String, _ anahtar: String, _ etiketler: [String: String]) -> String {
        anahtar.isEmpty ? uygulama : "\(uygulama) · \(etiketler[anahtar] ?? anahtar)"
    }
    /// VS Code başlığı "sekme — klasör" (varsa " — profil") biçimindedir; Chrome başlığı "sayfa - Google Chrome - profil".
    /// VS Code profili kullanılıyorsa klasörü tanımak için klasör adının `etiketler`de olması gerekir.
    static func anahtar(uygulama: String, baslik: String, basligaGore: [String], etiketler: [String: String]) -> String {
        if basligaGore.contains(uygulama) {
            let p = baslik.components(separatedBy: " — ")
            return p.reversed().first { etiketler[$0] != nil } ?? p.last ?? ""
        }
        if uygulama == "com.google.Chrome", let r = baslik.range(of: " - Google Chrome - ", options: .backwards) {
            return String(baslik[r.upperBound...])
        }
        return ""
    }
}

enum AX {
    static func oku(_ e: AXUIElement, _ a: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
    }
    @discardableResult static func yaz(_ e: AXUIElement, _ a: String, _ v: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(e, a as CFString, v) == .success
    }
    static func konum(_ e: AXUIElement, _ p: CGPoint) { var p = p; if let v = AXValueCreate(.cgPoint, &p) { yaz(e, kAXPositionAttribute, v) } }
    static func boyut(_ e: AXUIElement, _ s: CGSize) { var s = s; if let v = AXValueCreate(.cgSize, &s) { yaz(e, kAXSizeAttribute, v) } }

    static func pencereNo(_ e: AXUIElement) -> CGWindowID? {
        var w: CGWindowID = 0
        return AXGetWindow(e, &w) == .success && w != 0 ? w : nil
    }

    /// Uygulamanın bütün Space'lerdeki standart pencereleri.
    static func pencereler(_ pid: pid_t) -> [CGWindowID: AXUIElement] {
        var s: [CGWindowID: AXUIElement] = [:]
        func ekle(_ e: AXUIElement) {
            guard oku(e, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole, let no = pencereNo(e), s[no] == nil else { return }
            s[no] = e
        }
        (oku(AXUIElementCreateApplication(pid), kAXWindowsAttribute) as? [AXUIElement] ?? []).forEach(ekle)

        // kAXWindows yalnız görünen Space'i verir. Kalanı öğe numaralarını tarayarak bul; hepsi bulununca ya da süre dolunca dur.
        var beklenen = Set<CGWindowID>()
        for w in CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? [] {
            guard w[kCGWindowOwnerPID as String] as? pid_t == pid, w[kCGWindowLayer as String] as? Int == 0,
                  let b = w[kCGWindowBounds as String] as? [String: Any], let r = CGRect(dictionaryRepresentation: b as CFDictionary),
                  r.width >= 30, r.height >= 30, let no = w[kCGWindowNumber as String] as? UInt32 else { continue }   // Stage Manager kenardaki pencereyi küçük bildirir
            beklenen.insert(no)
        }
        beklenen.subtract(s.keys)
        let bitis = Date().addingTimeInterval(1.5)
        var i: UInt64 = 0
        while !beklenen.isEmpty, i < 40_000 {
            if i % 256 == 0, Date() > bitis { break }
            var d = Data(capacity: 20)
            withUnsafeBytes(of: pid) { d.append(contentsOf: $0) }
            withUnsafeBytes(of: Int32(0)) { d.append(contentsOf: $0) }
            withUnsafeBytes(of: Int32(0x636f_636f)) { d.append(contentsOf: $0) }
            withUnsafeBytes(of: i) { d.append(contentsOf: $0) }
            if let e = AXFromToken(d as CFData)?.takeRetainedValue() {
                let once = s.count
                ekle(e)
                if s.count > once { beklenen.subtract(s.keys) }
            }
            i += 1
        }
        return s
    }
}

enum Surec {
    /// Otomasyonun açtığı Chrome'lar (MCP, headless) kendi profil klasörü ya da uzaktan kumanda bayrağıyla başlar; onlara dokunma.
    static func otomasyonMu(_ pid: pid_t) -> Bool {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid], boy = 0
        guard sysctl(&mib, 3, nil, &boy, nil, 0) == 0, boy > 0 else { return false }
        var t = [UInt8](repeating: 0, count: boy)
        guard sysctl(&mib, 3, &t, &boy, nil, 0) == 0 else { return false }
        let m = String(decoding: t.prefix(boy).map { $0 == 0 ? 32 : $0 }, as: UTF8.self)
        return ["--user-data-dir", "--remote-debugging-", "--enable-automation", "--headless"].contains { m.contains($0) }
    }
}

// MARK: - Kaydetme ve uygulama

struct Sonuc {
    var tasinan = 0, yerinde = 0
    var sorunlar: [String] = []
    var ozet: String {
        var s = L("\(tasinan) pencere taşındı, \(yerinde) zaten yerindeydi", "\(tasinan) moved, \(yerinde) already in place")
        if !sorunlar.isEmpty { s += L(", \(sorunlar.count) sorun", ", \(sorunlar.count) failed") }
        return s
    }
}

enum Motor {
    static func hazirla() { AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0) }

    static func pencereler(_ depo: Depo) -> [Pencere] {
        var s: [Pencere] = []
        for a in NSWorkspace.shared.runningApplications {
            guard let b = a.bundleIdentifier, depo.uygulamalar.contains(b) else { continue }
            if let yalniz = Yol.yalnizPid { if a.processIdentifier != yalniz { continue } } else if Surec.otomasyonMu(a.processIdentifier) { continue }
            let ad = a.localizedName ?? b
            for (no, e) in AX.pencereler(a.processIdentifier) {
                let baslik = AX.oku(e, kAXTitleAttribute) as? String ?? ""
                let k = Adlar.anahtar(uygulama: b, baslik: baslik, basligaGore: depo.basligaGore, etiketler: depo.etiketler)
                s.append(Pencere(ax: e, no: no, pid: a.processIdentifier, uygulama: b, uygulamaAdi: ad, anahtar: k,
                                 etiket: Adlar.etiket(ad, k, depo.etiketler)))
            }
        }
        return s.sorted { ($0.uygulama, $0.anahtar, $0.no) < ($1.uygulama, $1.anahtar, $1.no) }
    }

    static func ekran(_ r: CGRect, _ e: [Ekran]) -> Ekran? {
        let m = CGPoint(x: r.midX, y: r.midY)
        return e.first { $0.cerceve.contains(m) } ?? e.max { a, b in
            let x = a.cerceve.intersection(r), y = b.cerceve.intersection(r)
            return (x.isNull ? 0 : x.width * x.height) < (y.isNull ? 0 : y.width * y.height)
        }
    }

    static func duzenBul(_ depo: Depo, _ e: [Ekran]) -> Duzen? {
        depo.duzenler.first { $0.kimlik == Ekranlar.kimlik(e) } ?? depo.duzenler.first { Ekranlar.esle($0.ekranlar, e) != nil }
    }

    /// Şimdiki pencerelerden bu monitör kurulumunun düzenini çıkarır. O an kapalı olan pencerelerin eski yeri korunur.
    static func duzenCikar(_ depo: Depo) -> Duzen? {
        let ekr = Ekranlar.simdi()
        guard !ekr.isEmpty else { return nil }
        var kayit: [PencereKaydi] = []
        for p in pencereler(depo) where !p.simgeDurumunda {
            let c = p.cerceve
            guard c.width >= 200, c.height >= 200, let e = ekran(c, ekr) else { continue }
            kayit.append(PencereKaydi(uygulama: p.uygulama, uygulamaAdi: p.uygulamaAdi, anahtar: p.anahtar, pencereNo: p.no, ekran: e.uuid,
                                      x: c.minX - e.x, y: c.minY - e.y, w: c.width, h: c.height, tamEkran: p.tamEkran))
        }
        guard !kayit.isEmpty else { return nil }
        if let eski = duzenBul(depo, ekr), let es = Ekranlar.esle(eski.ekranlar, ekr) {
            for var k in eski.pencereler where !kayit.contains(where: { $0.uygulama == k.uygulama && $0.anahtar == k.anahtar }) {
                guard let e = es[k.ekran] else { continue }
                k.ekran = e.uuid; kayit.append(k)
            }
        }
        return Duzen(kimlik: Ekranlar.kimlik(ekr), ad: Ekranlar.ad(ekr), tarih: Date(), ekranlar: ekr, pencereler: kayit)
    }

    /// Hangi pencere hangi kayıtlı yere gidecek.
    static func eslestir(_ p: [Pencere], _ duzen: Duzen, basligaGore: [String]) -> [(Pencere, PencereKaydi)] {
        var s: [(Pencere, PencereKaydi)] = []
        for (_, grup) in Dictionary(grouping: p, by: { $0.uygulama + "\u{0}" + $0.anahtar }) {
            let ilk = grup[0]
            let uyg = duzen.pencereler.filter { $0.uygulama == ilk.uygulama }
            var yerler = uyg.filter { $0.anahtar == ilk.anahtar }
            // Klasörü tanınmayan VS Code penceresine dokunma; diğer uygulamalarda uygulamanın ilk yerini kullan.
            guard let yedek = yerler.first ?? (basligaGore.contains(ilk.uygulama) ? nil : uyg.first) else { continue }
            var kalan: [Pencere] = []
            for w in grup {
                if let i = yerler.firstIndex(where: { $0.pencereNo == w.no }) { s.append((w, yerler.remove(at: i))) } else { kalan.append(w) }
            }
            for w in kalan.sorted(by: { $0.no < $1.no }) { s.append((w, yerler.isEmpty ? yedek : yerler.removeFirst())) }
        }
        return s.sorted { (!$0.1.tamEkran && $1.1.tamEkran) }   // tam ekranlar en sona
    }

    static func hedef(_ k: PencereKaydi, _ kayitli: Ekran, _ e: Ekran) -> CGRect {
        let ox = e.w / kayitli.w, oy = e.h / kayitli.h
        let w = min(k.w * ox, e.w), h = min(k.h * oy, e.h)
        return CGRect(x: (e.x + k.x * ox).rounded(), y: (e.y + k.y * oy).rounded(), width: w.rounded(), height: h.rounded())
    }

    static func yakin(_ a: CGRect, _ b: CGRect, _ t: CGFloat = 12) -> Bool {
        abs(a.minX - b.minX) <= t && abs(a.minY - b.minY) <= t && abs(a.width - b.width) <= t && abs(a.height - b.height) <= t
    }

    static func bekle(_ enCok: Double, _ kosul: () -> Bool) -> Bool {
        let bitis = Date().addingTimeInterval(enCok)
        while Date() < bitis { if kosul() { return true }; usleep(100_000) }
        return kosul()
    }

    enum Yerlesim { case yerinde, tasindi, simge, olmadi(String) }

    static func yerlestir(_ p: Pencere, _ hedef: CGRect, _ e: Ekran, tamEkran: Bool) -> Yerlesim {
        if p.simgeDurumunda { return .simge }
        if p.tamEkran {
            let c = p.cerceve
            if tamEkran, e.cerceve.contains(CGPoint(x: c.midX, y: c.midY)) { return .yerinde }
            AX.yaz(p.ax, "AXFullScreen", kCFBooleanFalse)
            guard bekle(5, { !p.tamEkran }) else { return .olmadi(L("tam ekrandan çıkmadı", "did not leave full screen")) }
            usleep(900_000)     // çıkış animasyonu bitmeden konum yazılırsa geri alınıyor
        } else if !tamEkran, yakin(p.cerceve, hedef) { return .yerinde }

        // Bu özellik açıkken Chrome/Electron pencereleri animasyonla ve eksik taşınıyor; taşırken kapat.
        let uyg = AXUIElementCreateApplication(p.pid)
        let gelismis = AX.oku(uyg, "AXEnhancedUserInterface") as? Bool ?? false
        if gelismis { AX.yaz(uyg, "AXEnhancedUserInterface", kCFBooleanFalse) }
        defer { if gelismis { AX.yaz(uyg, "AXEnhancedUserInterface", kCFBooleanTrue) } }

        var oldu = false
        for _ in 0..<4 {
            AX.boyut(p.ax, hedef.size); AX.konum(p.ax, hedef.origin); AX.boyut(p.ax, hedef.size)
            if bekle(0.5, { yakin(p.cerceve, hedef) }) { oldu = true; break }
        }
        if tamEkran {
            let c = p.cerceve
            guard e.cerceve.contains(CGPoint(x: c.midX, y: c.midY)) else { return .olmadi(L("doğru ekrana taşınamadı", "could not be moved to the right display")) }
            AX.yaz(p.ax, "AXFullScreen", kCFBooleanTrue)
            guard bekle(5, { p.tamEkran }) else { return .olmadi(L("tam ekran yapılamadı", "could not enter full screen")) }
            usleep(900_000)
            return .tasindi
        }
        if oldu { return .tasindi }
        let c = p.cerceve
        return .olmadi(L("istenen \(yaziyla(hedef)), olan \(yaziyla(c))", "wanted \(yaziyla(hedef)), got \(yaziyla(c))"))
    }

    static func yaziyla(_ r: CGRect) -> String { "\(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))×\(Int(r.height))" }

    /// Düzeni uygular. Uygularken monitörler yeniden değişirse durur.
    static func uygula(_ duzen: Duzen, _ depo: Depo) -> Sonuc {
        var s = Sonuc()
        let ekr = Ekranlar.simdi(), kimlik = Ekranlar.kimlik(ekr)
        guard let es = Ekranlar.esle(duzen.ekranlar, ekr) else { s.sorunlar.append(L("monitörler düzenle eşleşmiyor", "displays do not match the layout")); return s }
        let onde = NSWorkspace.shared.frontmostApplication
        var tamEkranDegisti = false
        for (p, k) in eslestir(pencereler(depo), duzen, basligaGore: depo.basligaGore) {
            guard Ekranlar.kimlik(Ekranlar.simdi()) == kimlik else { s.sorunlar.append(L("monitörler yeniden değişti, durdu", "displays changed again, stopped")); break }
            guard let kayitli = duzen.ekranlar.first(where: { $0.uuid == k.ekran }), let e = es[k.ekran] else { continue }
            let tamdi = p.tamEkran
            switch yerlestir(p, hedef(k, kayitli, e), e, tamEkran: k.tamEkran) {
            case .yerinde: s.yerinde += 1
            case .tasindi: s.tasinan += 1; if tamdi || k.tamEkran { tamEkranDegisti = true }
            case .simge: gunluk("  \(p.etiket): " + L("simge durumunda, dokunulmadı", "minimized, left alone"))
            case .olmadi(let n): s.sorunlar.append("\(p.etiket): \(n)")
            }
        }
        if tamEkranDegisti { onde?.activate() }   // tam ekran geçişi Space değiştirir; öndeki uygulamaya dön
        gunluk(L("uygulandı", "applied") + " [\(duzen.ad)]: \(s.ozet)")
        s.sorunlar.forEach { gunluk("  \($0)") }
        return s
    }
}
