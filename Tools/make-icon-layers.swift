// Gera Resources/AppIcon.icon (formato do Icon Composer, macOS 26+): fundo e medidor em camadas,
// para o sistema montar as versões clara, escura e tingida. O .icns de Tools/make-icon.swift segue
// como ícone para macOS antigos. O Assets.car sai de `actool` no build.sh.
//
//   cat Tools/IconArt.swift Tools/make-icon-layers.swift | swift -
import AppKit

func layer(_ draw: (CGContext) -> Void) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    draw(ctx.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/AppIcon.icon")
let assets = dir.appendingPathComponent("Assets")
try? FileManager.default.removeItem(at: dir)
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)

// Fundo: quadrado inteiro (o sistema aplica a máscara arredondada).
try layer { cg in
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let g = CGGradient(colorsSpace: space, colors: [color(0x323746).cgColor, color(0x13151B).cgColor] as CFArray,
                       locations: [0, 1])!
    cg.drawLinearGradient(g, start: CGPoint(x: 512, y: 1024), end: CGPoint(x: 512, y: 0), options: [])
}.write(to: assets.appendingPathComponent("fundo.png"))

// Frente: o medidor, centralizado e menor para caber na máscara.
try layer { cg in
    cg.translateBy(x: 512, y: 512); cg.scaleBy(x: 1.05, y: 1.05); cg.translateBy(x: -512, y: -512 + 0)
    drawGauge(cg)
}.write(to: assets.appendingPathComponent("medidor.png"))

let json = """
{
  "fill" : "automatic",
  "groups" : [
    { "layers" : [
        { "image-name" : "medidor.png", "name" : "medidor", "glass" : true },
        { "image-name" : "fundo.png", "name" : "fundo" }
      ],
      "shadow" : { "kind" : "neutral", "opacity" : 0.5 },
      "translucency" : { "enabled" : false, "value" : 0.5 } }
  ],
  "supported-platforms" : { "squares" : "shared" }
}
"""
try json.write(to: dir.appendingPathComponent("icon.json"), atomically: true, encoding: .utf8)
print("OK: \(dir.path)")
