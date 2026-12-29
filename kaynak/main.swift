import Cocoa
import ServiceManagement

// MARK: - Ekran köşesindeki kısa bilgi kutusu

final class Bilgi {
    private var panel: NSPanel?
    private var kapanis: DispatchWorkItem?
    private var eylem: (() -> Void)?

    func goster(_ baslik: String, _ alt: String, dugme: String? = nil, sure: Double = 4, eylem: (() -> Void)? = nil) {
        kapat()
        self.eylem = eylem
        let b = NSTextField(labelWithString: baslik); b.font = .systemFont(ofSize: 13, weight: .semibold)
        let a = NSTextField(wrappingLabelWithString: alt); a.font = .systemFont(ofSize: 12); a.textColor = .secondaryLabelColor
        a.preferredMaxLayoutWidth = 300; a.widthAnchor.constraint(equalToConstant: 300).isActive = true
        let y = NSStackView(views: [b, a]); y.orientation = .vertical; y.alignment = .leading; y.spacing = 4
        if let dugme {
            let k = NSButton(title: dugme, target: self, action: #selector(tikla)); k.keyEquivalent = ""
            let v = NSButton(title: L("Kapat", "Dismiss"), target: self, action: #selector(kapatTikla))
            let s = NSStackView(views: [k, v]); s.spacing = 8
            y.addArrangedSubview(s); y.setCustomSpacing(10, after: a)
        }
        y.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        y.translatesAutoresizingMaskIntoConstraints = false
        let z = NSVisualEffectView(); z.material = .popover; z.state = .active; z.wantsLayer = true
        z.layer?.cornerRadius = 12; z.layer?.masksToBounds = true
        z.addSubview(y)
        NSLayoutConstraint.activate([y.topAnchor.constraint(equalTo: z.topAnchor), y.bottomAnchor.constraint(equalTo: z.bottomAnchor),
                                     y.leadingAnchor.constraint(equalTo: z.leadingAnchor), y.trailingAnchor.constraint(equalTo: z.trailingAnchor)])
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.contentView = z; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true
        p.level = .statusBar; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.setContentSize(z.fittingSize)
        if let e = NSScreen.screens.first?.visibleFrame { p.setFrameTopLeftPoint(NSPoint(x: e.maxX - p.frame.width - 14, y: e.maxY - 10)) }
        p.orderFrontRegardless()
        panel = p
        let i = DispatchWorkItem { [weak self] in self?.kapat() }
        kapanis = i
        DispatchQueue.main.asyncAfter(deadline: .now() + sure, execute: i)
    }
    @objc private func tikla() { let e = eylem; kapat(); e?() }
    @objc private func kapatTikla() { kapat() }
    func kapat() { kapanis?.cancel(); kapanis = nil; panel?.orderOut(nil); panel = nil; eylem = nil }
}

// MARK: - Menü çubuğu uygulaması

final class Uygulama: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var simge: NSStatusItem!
    private let bilgi = Bilgi()
    private let sira = DispatchQueue(label: "pencere-duzeni")
    private var depo = Depo.oku()
    private var sonKimlik = ""
    private var degisti = false
    private var kilitli = false
    private var bekleyen: DispatchWorkItem?
    private var sonOzet = ""
    private let gecikme = Double(ProcessInfo.processInfo.environment["PENCERE_GECIKME"] ?? "") ?? 3

    func applicationDidFinishLaunching(_ n: Notification) {
        Motor.hazirla()
        simge = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let m = NSMenu(); m.delegate = self; m.autoenablesItems = false; simge.menu = m
        sonKimlik = Ekranlar.kimlik(Ekranlar.simdi())
        simgeyiYenile()
        gunluk(L("açıldı, ekranlar", "started, displays") + ": \(Ekranlar.ad(Ekranlar.simdi())), " + L("izin", "permission") + ": \(AXIsProcessTrusted() ? L("var", "yes") : L("yok", "no"))")

        let nc = NotificationCenter.default, ws = NSWorkspace.shared.notificationCenter, d = DistributedNotificationCenter.default()
        nc.addObserver(self, selector: #selector(ekranDegisti), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        ws.addObserver(self, selector: #selector(ekranDegisti), name: NSWorkspace.didWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(ekranDegisti), name: NSWorkspace.screensDidWakeNotification, object: nil)
        d.addObserver(self, selector: #selector(kilitlendi), name: NSNotification.Name("com.apple.screenIsLocked"), object: nil)
        d.addObserver(self, selector: #selector(kilitAcildi), name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)
        if !AXIsProcessTrusted() { izinIste() }
        if depo.duzenler.isEmpty {
            bilgi.goster(L("Pencere Düzeni menü çubuğunda", "Pencere Düzeni is in the menu bar"),
                         L("Erişilebilirlik iznini ver, pencerelerini diz, sonra menüden “Bu düzeni kaydet”i seç. Hangi uygulamaların izleneceği de menüde.",
                           "Allow Accessibility access, arrange your windows, then choose “Save this layout” from the menu. You can pick the watched apps there too."), sure: 20)
        }
    }

    // MARK: Monitör değişikliği

    @objc private func kilitlendi() { kilitli = true }
    @objc private func kilitAcildi() { kilitli = false; ekranDegisti() }

    @objc private func ekranDegisti() {
        // A → B → A gibi kısa gidiş gelişlerde de pencereler dağılır; son hal aynı olsa bile değişikliği unutma.
        if Ekranlar.kimlik(Ekranlar.simdi()) != sonKimlik { degisti = true }
        bekleyen?.cancel()
        let i = DispatchWorkItem { [weak self] in self?.duruldu() }
        bekleyen = i
        DispatchQueue.main.asyncAfter(deadline: .now() + gecikme, execute: i)
    }

    private func duruldu() {
        let e = Ekranlar.simdi()
        guard !e.isEmpty, degisti, !kilitli else { simgeyiYenile(); return }   // kilitliyse kilit açılınca yeniden denenir
        degisti = false
        sonKimlik = Ekranlar.kimlik(e)
        simgeyiYenile()
        gunluk(L("monitör değişti", "displays changed") + ": \(Ekranlar.ad(e))")
        guard depo.otomatik else { return }
        guard AXIsProcessTrusted() else { bilgi.goster("Pencere Düzeni", L("Erişilebilirlik izni olmadığı için düzen uygulanamadı.", "The layout was not applied: Accessibility access is off.")); return }
        if Motor.duzenBul(depo, e) != nil { uygula(ikinciTur: true) } else {
            bilgi.goster(L("Yeni monitör kurulumu", "New display setup"),
                         L("\(Ekranlar.ad(e)) için kayıtlı düzen yok. Pencereleri dizip kaydedebilirsin.", "No layout saved for \(Ekranlar.ad(e)). Arrange your windows, then save."),
                         dugme: L("Bu düzeni kaydet", "Save this layout"), sure: 60) { [weak self] in self?.kaydet() }
        }
    }

    // MARK: Eylemler

    @objc private func uygulaTikla() { uygula(ikinciTur: false) }

    private func uygula(ikinciTur: Bool) {
        guard izinVar() else { return }
        let depo = self.depo
        sira.async {
            guard let d = Motor.duzenBul(depo, Ekranlar.simdi()) else { return }
            let s = Motor.uygula(d, depo)
            DispatchQueue.main.async {
                self.sonuc(s)
                guard ikinciTur else { return }
                // macOS monitör takıldıktan sonra pencereleri birkaç saniye daha oynatabiliyor; bir kez daha bak.
                self.sira.asyncAfter(deadline: .now() + 3) {
                    guard Ekranlar.kimlik(Ekranlar.simdi()) == d.kimlik else { return }
                    let t = Motor.uygula(d, depo)
                    if t.tasinan > 0 || !t.sorunlar.isEmpty { DispatchQueue.main.async { self.sonuc(t) } }
                }
            }
        }
    }

    private func sonuc(_ s: Sonuc) {
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        sonOzet = L("Son uygulama", "Last applied") + " \(f.string(from: Date())): \(s.ozet)"
        bilgi.goster(s.sorunlar.isEmpty ? L("Düzen uygulandı", "Layout applied") : L("Düzen kısmen uygulandı", "Layout partly applied"),
                     ([s.ozet] + s.sorunlar.prefix(3)).joined(separator: "\n"), sure: s.sorunlar.isEmpty ? 3 : 8)
    }

    @objc private func kaydet() {
        guard izinVar() else { return }
        let depo = self.depo
        sira.async {
            let d = Motor.duzenCikar(depo)
            DispatchQueue.main.async {
                guard let d else { self.bilgi.goster(L("Kaydedilmedi", "Not saved"), L("İzlenen uygulamaların açık penceresi bulunamadı.", "No open windows of the watched apps were found.")); return }
                let e = Ekranlar.simdi()
                self.depo.duzenler.removeAll { $0.kimlik == d.kimlik || Ekranlar.esle($0.ekranlar, e) != nil }
                self.depo.duzenler.append(d)
                let oldu = self.depo.yaz()
                gunluk(L("kaydedildi", "saved") + " [\(d.ad)]: \(d.pencereler.count) " + L("pencere", "windows"))
                self.simgeyiYenile()
                self.bilgi.goster(oldu ? L("Düzen kaydedildi", "Layout saved") : L("Düzen dosyaya yazılamadı", "Could not write the layout file"), "\(d.ad)\n\(d.pencereler.count) " + L("pencere", "windows"))
            }
        }
    }

    @objc private func otomatikDegistir() { depo.otomatik.toggle(); depo.yaz() }

    @objc private func uygulamaDegistir(_ s: NSMenuItem) {
        guard let b = s.representedObject as? String else { return }
        if let i = depo.uygulamalar.firstIndex(of: b) { depo.uygulamalar.remove(at: i) } else { depo.uygulamalar.append(b) }
        depo.yaz()
    }

    @objc private func duzenSil(_ s: NSMenuItem) {
        guard let k = s.representedObject as? String, let d = depo.duzenler.first(where: { $0.kimlik == k }) else { return }
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert(); a.messageText = L("“\(d.ad)” düzeni silinsin mi?", "Delete the layout “\(d.ad)”?")
        a.informativeText = L("Pencereler yerinde kalır; yalnızca kayıt silinir.", "Your windows stay where they are; only the saved layout is deleted.")
        a.addButton(withTitle: L("Sil", "Delete")); a.addButton(withTitle: L("Vazgeç", "Cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { return }
        depo.duzenler.removeAll { $0.kimlik == k }; depo.yaz(); simgeyiYenile()
    }

    @objc private func baslangicDegistir() {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
        catch { gunluk(L("HATA giriş öğesi", "ERROR login item") + ": \(error)"); bilgi.goster(L("Giriş öğesi değiştirilemedi", "Could not change the login item"), error.localizedDescription) }
    }

    @objc private func gunlukAc() { NSWorkspace.shared.open(Yol.gunluk) }
    @objc private func izinIste() { AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) }
    private func izinVar() -> Bool { if AXIsProcessTrusted() { return true }; izinIste(); return false }

    // MARK: Menü

    private func simgeyiYenile() {
        let var_ = Motor.duzenBul(depo, Ekranlar.simdi()) != nil
        let ad = var_ ? "rectangle.3.group" : "rectangle.badge.plus"
        let g = NSImage(systemSymbolName: ad, accessibilityDescription: "Pencere Düzeni"); g?.isTemplate = true
        simge.button?.image = g
        if g == nil { simge.button?.title = "PD" }
        simge.button?.toolTip = var_ ? "Pencere Düzeni" : L("Pencere Düzeni: bu kurulum için düzen yok", "Pencere Düzeni: no layout for this display setup")
    }

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func yazi(_ t: String, _ n: NSMenu) { let i = NSMenuItem(title: t, action: nil, keyEquivalent: ""); i.isEnabled = false; n.addItem(i) }
        @discardableResult func oge(_ t: String, _ a: Selector, _ n: NSMenu, acik: Bool = true, isaret: Bool = false, veri: String? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; i.isEnabled = acik; i.state = isaret ? .on : .off
            i.representedObject = veri; n.addItem(i); return i
        }
        let e = Ekranlar.simdi(), d = Motor.duzenBul(depo, e), f = DateFormatter()
        f.locale = Locale(identifier: L("tr_TR", "en_US")); f.dateFormat = "d MMM HH:mm"
        yazi(Ekranlar.ad(e), m)
        yazi(d.map { L("Düzen kayıtlı", "Layout saved") + ": \(f.string(from: $0.tarih)), \($0.pencereler.count) " + L("pencere", "windows") } ?? L("Bu kurulum için düzen yok", "No layout for this setup"), m)
        if !sonOzet.isEmpty { yazi(sonOzet, m) }
        m.addItem(.separator())
        if !AXIsProcessTrusted() { oge(L("Erişilebilirlik izni ver…", "Allow Accessibility access…"), #selector(izinIste), m); m.addItem(.separator()) }
        oge(L("Şimdi uygula", "Apply now"), #selector(uygulaTikla), m, acik: d != nil)
        oge(d == nil ? L("Bu düzeni kaydet", "Save this layout") : L("Düzeni şimdiki haliyle güncelle", "Update layout to current windows"), #selector(kaydet), m)
        m.addItem(.separator())

        let kd = NSMenu(); kd.autoenablesItems = false
        if depo.duzenler.isEmpty { yazi(L("Henüz yok", "None yet"), kd) }
        for x in depo.duzenler {
            let alt = NSMenu(); alt.autoenablesItems = false
            for p in x.pencereler {
                let en = x.ekranlar.first { $0.uuid == p.ekran }?.ad ?? "?"
                yazi("\(Adlar.etiket(p.uygulamaAdi, p.anahtar, depo.etiketler)) → \(en), \(p.tamEkran ? L("tam ekran", "full screen") : "\(Int(p.w))×\(Int(p.h))")", alt)
            }
            alt.addItem(.separator()); oge(L("Sil…", "Delete…"), #selector(duzenSil(_:)), alt, veri: x.kimlik)
            let i = NSMenuItem(title: x.ad, action: nil, keyEquivalent: ""); i.state = x.kimlik == d?.kimlik ? .on : .off; i.submenu = alt; kd.addItem(i)
        }
        let ki = NSMenuItem(title: L("Kayıtlı düzenler", "Saved layouts"), action: nil, keyEquivalent: ""); ki.submenu = kd; m.addItem(ki)

        let um = NSMenu(); um.autoenablesItems = false
        var adlar: [String: String] = [:]
        for b in depo.uygulamalar {     // kurulu olmayanı listeleme
            if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: b) { adlar[b] = (FileManager.default.displayName(atPath: u.path) as NSString).deletingPathExtension }
        }
        for a in NSWorkspace.shared.runningApplications where a.activationPolicy == .regular { if let b = a.bundleIdentifier { adlar[b] = a.localizedName ?? b } }
        for (b, ad) in adlar.sorted(by: { $0.value.localizedCompare($1.value) == .orderedAscending }) {
            oge(ad, #selector(uygulamaDegistir(_:)), um, isaret: depo.uygulamalar.contains(b), veri: b)
        }
        let ui = NSMenuItem(title: L("İzlenen uygulamalar", "Watched apps"), action: nil, keyEquivalent: ""); ui.submenu = um; m.addItem(ui)
        m.addItem(.separator())
        oge(L("Monitör değişince kendiliğinden uygula", "Apply automatically when displays change"), #selector(otomatikDegistir), m, isaret: depo.otomatik)
        oge(L("Mac açılınca başlat", "Start at login"), #selector(baslangicDegistir), m, isaret: SMAppService.mainApp.status == .enabled)
        oge(L("Günlüğü aç", "Open log"), #selector(gunlukAc), m)
        m.addItem(.separator())
        let c = NSMenuItem(title: L("Çık", "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); m.addItem(c)
    }

    /// Test: menü içeriğini metin olarak verir.
    func menuMetni() -> String {
        let m = NSMenu(); menuNeedsUpdate(m)
        func yaz(_ m: NSMenu, _ g: String) -> String {
            m.items.map { $0.isSeparatorItem ? g + "—" : g + ($0.state == .on ? "✓ " : "") + $0.title + ($0.submenu.map { "\n" + yaz($0, g + "    ") } ?? "") }.joined(separator: "\n")
        }
        return yaz(m, "")
    }
}

// MARK: - Komut satırı (test ve hata ayıklama)

let arg = CommandLine.arguments.dropFirst().first ?? ""
switch arg {
case "--ekranlar":
    let e = Ekranlar.simdi()
    e.forEach { print("\($0.ad)  \($0.uuid)  \(Motor.yaziyla($0.cerceve))") }
    print(L("kayıtlı düzen:", "saved layout:"), Motor.duzenBul(Depo.oku(), e)?.ad ?? L("yok", "none"))
case "--listele":
    Motor.hazirla()
    let e = Ekranlar.simdi()
    for p in Motor.pencereler(Depo.oku()) {
        let c = p.cerceve
        print("\(p.no)  \(p.etiket)  \(Motor.ekran(c, e)?.ad ?? "?")  \(Motor.yaziyla(c))\(p.tamEkran ? L("  tam ekran", "  full screen") : "")\(p.simgeDurumunda ? L("  simge", "  minimized") : "")")
    }
case "--kaydet":
    Motor.hazirla()
    var depo = Depo.oku()
    guard let d = Motor.duzenCikar(depo) else { print(L("pencere bulunamadı", "no windows found")); exit(1) }
    depo.duzenler.removeAll { $0.kimlik == d.kimlik }; depo.duzenler.append(d)
    print(depo.yaz() ? L("kaydedildi", "saved") + ": \(d.ad), \(d.pencereler.count) " + L("pencere", "windows") : L("yazılamadı", "could not write"))
case "--uygula":
    Motor.hazirla()
    let depo = Depo.oku()
    guard let d = Motor.duzenBul(depo, Ekranlar.simdi()) else { print(L("bu kurulum için düzen yok", "no layout for this setup")); exit(1) }
    let s = Motor.uygula(d, depo); print(s.ozet); s.sorunlar.forEach { print("  ", $0) }
case "--menu":
    let u = Uygulama(); print(u.menuMetni())
default:
    let app = NSApplication.shared, u = Uygulama()
    app.delegate = u
    app.setActivationPolicy(.accessory)
    app.run()
}
