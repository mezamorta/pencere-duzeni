// Deneme uygulaması: başlıkları VS Code gibi olan pencereler. SIGUSR1 → ikinci ekrana dizer, SIGUSR2 → pencereleri dağıtır.
import Cocoa
let app = NSApplication.shared
app.setActivationPolicy(.regular)
var w: [NSWindow] = []
for (i, t) in ["a — proje-1", "b — proje-2", "c — proje-3"].enumerated() {
    let p = NSWindow(contentRect: NSRect(x: 200 + i * 60, y: 200 + i * 40, width: 500 + i * 50, height: 400), styleMask: [.titled, .resizable, .closable, .miniaturizable], backing: .buffered, defer: false)
    p.title = t; p.isReleasedWhenClosed = false; p.collectionBehavior = .fullScreenPrimary; p.orderFrontRegardless(); w.append(p)
}
func sinyal(_ s: Int32, _ f: @escaping () -> Void) -> DispatchSourceSignal {
    signal(s, SIG_IGN); let k = DispatchSource.makeSignalSource(signal: s, queue: .main); k.setEventHandler(handler: f); k.resume(); return k
}
let k1 = sinyal(SIGUSR1) {
    guard NSScreen.screens.count > 1, let e = NSScreen.screens.last?.visibleFrame else { return }
    w[0].setFrame(NSRect(x: e.minX, y: e.minY, width: e.width / 2, height: e.height), display: true)
    w[1].setFrame(NSRect(x: e.midX, y: e.minY, width: e.width / 2, height: e.height), display: true)
    if ProcessInfo.processInfo.environment["TAM"] == "1" { w[2].setFrame(NSRect(x: e.minX + 100, y: e.minY + 100, width: 700, height: 500), display: true); w[2].toggleFullScreen(nil) }
}
let k2 = sinyal(SIGUSR2) { for (i, p) in w.enumerated() where !p.styleMask.contains(.fullScreen) { p.setFrame(NSRect(x: 30 + i * 200, y: 60, width: 420, height: 330), display: true) } }
app.run()
