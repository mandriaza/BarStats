// Gera Resources/AppIcon.icns: medidor com ponteiro, nas cores da pressão da memória.
// Uso: swift Tools/make-icon.swift   (precisa de iconutil, que já vem no macOS)
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Desenha o ícone numa tela de 1024 unidades, escalada para `pixels`.
func draw(into cg: CGContext, pixels: CGFloat) {
    let k = pixels / 1024
    cg.scaleBy(x: k, y: k)

    // Corpo no formato do macOS: 824 x 824 no centro de 1024, com cantos arredondados.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: color(0x000000, 0.4).cgColor)
    cg.addPath(bodyPath)
    cg.setFillColor(color(0x1B1E26).cgColor)
    cg.fillPath()
    cg.restoreGState()

    cg.saveGState()
    cg.addPath(bodyPath)
    cg.clip()
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let gradient = CGGradient(colorsSpace: space,
                              colors: [color(0x323746).cgColor, color(0x13151B).cgColor] as CFArray,
                              locations: [0, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    // Medidor
    let center = CGPoint(x: 512, y: 470)
    let radius: CGFloat = 270
    func rad(_ deg: CGFloat) -> CGFloat { deg * .pi / 180 }

    // Trilho escuro por baixo das faixas coloridas
    cg.setLineWidth(76)
    cg.setLineCap(.round)
    cg.setStrokeColor(color(0x000000, 0.35).cgColor)
    cg.addArc(center: center, radius: radius, startAngle: rad(210), endAngle: rad(-30), clockwise: true)
    cg.strokePath()

    // Faixas: verde, amarelo, vermelho (210° -> -30°, passando pelo topo)
    let bands: [(CGFloat, CGFloat, UInt32)] = [
        (206, 134, 0x34C759), (130, 50, 0xFFCC00), (46, -26, 0xFF3B30),
    ]
    cg.setLineWidth(56)
    cg.setLineCap(.round)
    for (from, to, hex) in bands {
        cg.setStrokeColor(color(hex).cgColor)
        cg.addArc(center: center, radius: radius, startAngle: rad(from), endAngle: rad(to), clockwise: true)
        cg.strokePath()
    }

    // Marcas
    cg.setLineCap(.butt)
    cg.setLineWidth(8)
    cg.setStrokeColor(color(0xFFFFFF, 0.45).cgColor)
    for i in 0...8 {
        let a = rad(210 - CGFloat(i) * 30)
        let r1: CGFloat = radius - 62, r2: CGFloat = radius - 90
        cg.move(to: CGPoint(x: center.x + cos(a) * r1, y: center.y + sin(a) * r1))
        cg.addLine(to: CGPoint(x: center.x + cos(a) * r2, y: center.y + sin(a) * r2))
        cg.strokePath()
    }

    // Ponteiro, na faixa verde (pressão normal)
    let needleAngle = rad(148)
    let tip = CGPoint(x: center.x + cos(needleAngle) * (radius - 30), y: center.y + sin(needleAngle) * (radius - 30))
    let perp = needleAngle + .pi / 2
    let baseHalf: CGFloat = 20
    let b1 = CGPoint(x: center.x + cos(perp) * baseHalf, y: center.y + sin(perp) * baseHalf)
    let b2 = CGPoint(x: center.x - cos(perp) * baseHalf, y: center.y - sin(perp) * baseHalf)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 16, color: color(0x000000, 0.5).cgColor)
    cg.move(to: tip)
    cg.addLine(to: b1)
    cg.addLine(to: b2)
    cg.closePath()
    cg.setFillColor(color(0xF5F5F7).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Eixo
    cg.setFillColor(color(0xF5F5F7).cgColor)
    cg.fillEllipse(in: CGRect(x: center.x - 50, y: center.y - 50, width: 100, height: 100))
    cg.setFillColor(color(0x1B1E26).cgColor)
    cg.fillEllipse(in: CGRect(x: center.x - 20, y: center.y - 20, width: 40, height: 40))

    // Brilho fino na borda de cima
    cg.restoreGState()
    cg.saveGState()
    cg.addPath(bodyPath)
    cg.setLineWidth(3)
    cg.setStrokeColor(color(0xFFFFFF, 0.12).cgColor)
    cg.strokePath()
    cg.restoreGState()
}

func png(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    draw(into: ctx.cgContext, pixels: CGFloat(pixels))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let iconset = fm.temporaryDirectory.appendingPathComponent("AppIcon-\(ProcessInfo.processInfo.processIdentifier).iconset")
try? fm.removeItem(at: iconset)
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: iconset) }

for base in [16, 32, 128, 256, 512] {
    try png(pixels: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try png(pixels: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}

let out = root.appendingPathComponent("Resources/AppIcon.icns")
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out.path]
try p.run()
p.waitUntilExit()
guard p.terminationStatus == 0 else { fatalError("iconutil falhou") }
if CommandLine.arguments.contains("--preview") {
    try png(pixels: 1024).write(to: URL(fileURLWithPath: CommandLine.arguments.last!))
}
print("OK: \(out.path)")
