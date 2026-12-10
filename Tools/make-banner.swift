// Gera docs/banner.png (1280×640): banner do README e "social preview" do GitHub.
// Reaproveita o desenho do ícone de Tools/IconArt.swift, por isso os dois arquivos são concatenados:
//
//   cat Tools/IconArt.swift Tools/make-banner.swift | swift - [saida.png]
//
// Sem argumento, grava em docs/banner.png.
import AppKit

let W: CGFloat = 1280, H: CGFloat = 640
let slogan = "CPU, GPU, memória e rede sempre à vista."
let features: [(String, UInt32)] = [("CPU e GPU", 0x34C759), ("Pressão da memória", 0xFFCC00),
                                    ("Rede", 0x0A84FF), ("Medidor com ponteiro", 0xFF3B30),
                                    ("Apps que mais consomem", 0x8A93A8)]

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func gradient(_ stops: [(UInt32, CGFloat, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: stops.map { color($0.0, $0.1).cgColor } as CFArray,
               locations: stops.map { $0.2 })!
}

func text(_ s: String, size: CGFloat, weight: NSFont.Weight, hex: UInt32, alpha: CGFloat = 1,
          kern: CGFloat = 0, mono: Bool = false) -> NSAttributedString {
    let font = mono ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
                    : NSFont.systemFont(ofSize: size, weight: weight)
    return NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color(hex, alpha),
                                                      .kern: kern])
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// Fundo: gradiente diagonal escuro com brilhos nas cores do medidor.
cg.drawLinearGradient(gradient([(0x2A2F3C, 1, 0), (0x1B1E26, 1, 0.5), (0x111318, 1, 1)]),
                      start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])
cg.drawRadialGradient(gradient([(0x34C759, 0.20, 0), (0x34C759, 0, 1)]),
                      startCenter: CGPoint(x: 280, y: 300), startRadius: 0,
                      endCenter: CGPoint(x: 280, y: 300), endRadius: 440, options: [])
cg.drawRadialGradient(gradient([(0xFF3B30, 0.10, 0), (0xFF3B30, 0, 1)]),
                      startCenter: CGPoint(x: 1180, y: 60), startRadius: 0,
                      endCenter: CGPoint(x: 1180, y: 60), endRadius: 460, options: [])
cg.drawRadialGradient(gradient([(0xFFCC00, 0.07, 0), (0xFFCC00, 0, 1)]),
                      startCenter: CGPoint(x: 900, y: 640), startRadius: 0,
                      endCenter: CGPoint(x: 900, y: 640), endRadius: 380, options: [])

// Textura: grade de pontos que some em direção à direita.
for gx in stride(from: CGFloat(20), to: W, by: 32) {
    for gy in stride(from: CGFloat(20), to: H, by: 32) {
        let a = 0.10 * (1 - gx / W) + 0.02
        cg.setFillColor(color(0xFFFFFF, a).cgColor)
        cg.fillEllipse(in: CGRect(x: gx - 1.2, y: gy - 1.2, width: 2.4, height: 2.4))
    }
}

// Ícone à esquerda.
let iconSize: CGFloat = 420
cg.saveGState()
cg.translateBy(x: 70, y: (H - iconSize) / 2)
cg.scaleBy(x: iconSize / 1024, y: iconSize / 1024)
drawIcon(cg)
cg.restoreGState()

// Textos à direita.
let tx: CGFloat = 530
let caption = text("PARA A BARRA DE MENUS DO macOS", size: 18, weight: .bold, hex: 0x34C759, kern: 3)
caption.draw(at: CGPoint(x: tx, y: 486))
let title = NSMutableAttributedString(attributedString: text("Bar", size: 128, weight: .heavy, hex: 0xFFFFFF, kern: -2))
title.append(text("Stats", size: 128, weight: .heavy, hex: 0x34C759, kern: -2))
title.draw(at: CGPoint(x: tx - 6, y: 326))
let sub = text(slogan, size: 33, weight: .medium, hex: 0xC4CBD8)
sub.draw(at: CGPoint(x: tx, y: 274))

// Pílulas com os recursos, em duas linhas.
var px = tx, py: CGFloat = 186
for (i, f) in features.enumerated() {
    if i == 3 { px = tx; py -= 60 }
    let label = text(f.0, size: 21, weight: .semibold, hex: 0xE6EAF0)
    let sz = label.size()
    let pill = CGRect(x: px, y: py, width: sz.width + 62, height: 44)
    let path = CGPath(roundedRect: pill, cornerWidth: 22, cornerHeight: 22, transform: nil)
    cg.addPath(path)
    cg.setFillColor(color(0x242833, 0.92).cgColor)
    cg.fillPath()
    cg.addPath(path)
    cg.setStrokeColor(color(f.1, 0.45).cgColor)
    cg.setLineWidth(1.5)
    cg.strokePath()
    cg.setFillColor(color(f.1).cgColor)
    cg.fillEllipse(in: CGRect(x: px + 20, y: py + 16, width: 12, height: 12))
    label.draw(at: CGPoint(x: px + 43, y: py + (44 - sz.height) / 2))
    px += pill.width + 12
}

NSGraphicsContext.restoreGraphicsState()

let outPath = CommandLine.arguments.dropFirst().first { !$0.hasPrefix("-") } ?? "docs/banner.png"
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: outPath))
print("OK: \(outPath)")
