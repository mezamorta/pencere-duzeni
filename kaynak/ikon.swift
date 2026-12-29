// Uygulama ikonunu çizer. Kullanım: ikon <çıktı.iconset klasörü>   (derle.sh bunu .icns'e çevirir)
import SwiftUI

func renk(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}
func yuvarlak(_ r: CGRect, _ k: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil) }

/// macOS ikon biçimi: köşeleri kesintisiz kıvrılan kare.
func kare(_ r: CGRect) -> CGPath { RoundedRectangle(cornerRadius: r.width * 0.225, style: .continuous).path(in: r).cgPath }

/// Gölge ölçüleri tuval ölçeğinden etkilenmez; küçük boylarda taşmasın diye elle ölçekle.
var olcek: CGFloat = 1
func golge(_ c: CGContext, _ y: CGFloat, _ blur: CGFloat, _ r: CGColor) { c.setShadow(offset: CGSize(width: 0, height: y * olcek), blur: blur * olcek, color: r) }

func gecis(_ c: CGContext, _ yol: CGPath, _ ust: CGColor, _ alt: CGColor) {
    let b = yol.boundingBox
    c.saveGState(); c.addPath(yol); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [ust, alt] as CFArray, locations: nil)!,
                         start: CGPoint(x: b.midX, y: b.maxY), end: CGPoint(x: b.midX, y: b.minY), options: [])
    c.restoreGState()
}

let mavi: (UInt32, UInt32) = (0x5AB0FF, 0x1E74F0), turuncu: (UInt32, UInt32) = (0xFFC062, 0xFB8A1E)
let yesil: (UInt32, UInt32) = (0x6BE3A0, 0x1FB46A), mor: (UInt32, UInt32) = (0xC59BFF, 0x8A4DF0)

func pencere(_ c: CGContext, _ r: CGRect, _ k: CGFloat, _ t: (UInt32, UInt32), nokta: CGFloat) {
    gecis(c, yuvarlak(r, k), renk(t.0), renk(t.1))
    guard nokta > 0 else { return }
    c.setFillColor(renk(0xFFFFFF, 0.85))
    for i in 0..<3 { c.fillEllipse(in: CGRect(x: r.minX + nokta * (1.3 + CGFloat(i) * 1.7), y: r.maxY - nokta * 2.3, width: nokta, height: nokta)) }
}

/// 1024 birimlik tuvale çizer. sade: 32 px ve altı için laptopsuz, iri parçalı hali.
func ciz(_ c: CGContext, sade: Bool) {
    let g = CGRect(x: 100, y: 100, width: 824, height: 824), zemin = kare(g)
    c.saveGState()
    golge(c, -12, 28, renk(0x000000, 0.35))
    c.addPath(zemin); c.setFillColor(renk(0x1B2350)); c.fillPath()
    c.restoreGState()
    gecis(c, zemin, renk(0x46549C), renk(0x151B40))

    let govdeUst = renk(0xFFFFFF), govdeAlt = renk(0xCDD5EA), ekran = renk(0x0D1230)
    // Monitör
    let m = sade ? CGRect(x: 180, y: 330, width: 664, height: 464) : CGRect(x: 186, y: 384, width: 604, height: 408)
    let kenar: CGFloat = sade ? 40 : 22, kose: CGFloat = sade ? 64 : 46
    let ayakX = m.midX - (sade ? 0 : 40)
    c.saveGState()
    golge(c, -14, 34, renk(0x000000, 0.4))
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    gecis(c, CGPath(rect: CGRect(x: ayakX - 52, y: m.minY - 86, width: 104, height: 100), transform: nil), renk(0xAEB8D4), renk(0xDDE3F2))
    gecis(c, yuvarlak(CGRect(x: ayakX - 140, y: m.minY - 112, width: 280, height: sade ? 48 : 34), 17), govdeUst, govdeAlt)
    gecis(c, yuvarlak(m, kose), govdeUst, govdeAlt)
    c.endTransparencyLayer(); c.restoreGState()
    let e = m.insetBy(dx: kenar, dy: kenar)
    c.addPath(yuvarlak(e, kose - kenar * 0.6)); c.setFillColor(ekran); c.fillPath()

    let ara: CGFloat = sade ? 28 : 16, i = e.insetBy(dx: ara, dy: ara), k: CGFloat = sade ? 22 : 18
    let sol = (i.width - ara) * 0.58, sag = i.width - ara - sol, yari = (i.height - ara) / 2
    pencere(c, CGRect(x: i.minX, y: i.minY, width: sol, height: i.height), k, mavi, nokta: sade ? 0 : 17)
    pencere(c, CGRect(x: i.minX + sol + ara, y: i.minY + yari + ara, width: sag, height: yari), k, turuncu, nokta: sade ? 0 : 13)
    pencere(c, CGRect(x: i.minX + sol + ara, y: i.minY, width: sag, height: yari), k, yesil, nokta: sade ? 0 : 13)
    if sade { return }

    // Laptop, monitörün önünde
    let l = CGRect(x: 530, y: 262, width: 290, height: 196), t = CGRect(x: 488, y: 230, width: 374, height: 36)
    c.saveGState()
    golge(c, -10, 40, renk(0x060A22, 0.75))
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    gecis(c, yuvarlak(l, 26), govdeUst, renk(0xDCE2F1))
    gecis(c, yuvarlak(t, 17), govdeUst, renk(0xB9C3DE))
    c.endTransparencyLayer(); c.restoreGState()
    let le = CGRect(x: l.minX + 14, y: l.minY + 16, width: l.width - 28, height: l.height - 30)
    c.addPath(yuvarlak(le, 14)); c.setFillColor(ekran); c.fillPath()
    pencere(c, le.insetBy(dx: 11, dy: 11), 10, mor, nokta: 12)
    c.addPath(yuvarlak(CGRect(x: t.midX - 34, y: t.maxY - 10, width: 68, height: 10), 5)); c.setFillColor(renk(0xA7B2D0)); c.fillPath()
}

func png(_ px: Int, _ yol: String) {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high; c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    olcek = CGFloat(px) / 1024
    ciz(c, sade: px <= 32)
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: yol))
}

let klasor = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: klasor, withIntermediateDirectories: true)
for b in [16, 32, 128, 256, 512] { png(b, "\(klasor)/icon_\(b)x\(b).png"); png(b * 2, "\(klasor)/icon_\(b)x\(b)@2x.png") }
