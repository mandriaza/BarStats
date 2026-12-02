import AppKit

/// Mini medidor com ponteiro para a barra de menus, no desenho do ícone do app.
/// A imagem é vetorial (desenhada na hora), então fica nítida em qualquer tela.
enum GaugeImage {
    /// Proporção largura/altura do medidor. O arco passa pelas laterais (0° e 180°), então a
    /// largura é o diâmetro mais o traço: 2 × 0,533 + 0,2 ≈ 1,27 vezes a altura.
    static let aspect: CGFloat = 1.28

    /// - Parameters:
    ///   - percent: 0...100; `nil` desenha só o trilho, sem ponteiro.
    ///   - colored: faixas verde/amarelo/vermelho; senão o arco usa a cor do texto da barra.
    ///   - tint: no modo monocromático, pinta o arco com esta cor (ex.: nível da pressão).
    static func make(percent: Double?, colored: Bool, tint: NSColor?, height: CGFloat) -> NSImage {
        let size = NSSize(width: (height * aspect).rounded(), height: height)
        return NSImage(size: size, flipped: false) { rect in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }

            func rad(_ deg: CGFloat) -> CGFloat { deg * .pi / 180 }

            let lineWidth = rect.height * 0.2
            // Altura do arco = 1,5 raios (de -30° a 210°) + a espessura do traço.
            let radius = (rect.height - lineWidth) / 1.5
            let center = CGPoint(x: rect.midX, y: lineWidth / 2 + radius * 0.5)

            func arc(from: CGFloat, to: CGFloat, color: NSColor) {
                cg.setStrokeColor(color.cgColor)
                cg.addArc(center: center, radius: radius, startAngle: rad(from), endAngle: rad(to),
                          clockwise: true)
                cg.strokePath()
            }

            cg.setLineWidth(lineWidth)
            cg.setLineCap(.butt)
            if colored {
                arc(from: 210, to: 130, color: .systemGreen)
                arc(from: 130, to: 50, color: .systemYellow)
                arc(from: 50, to: -30, color: .systemRed)
            } else {
                arc(from: 210, to: -30, color: (tint ?? .labelColor).withAlphaComponent(tint == nil ? 0.45 : 0.8))
            }

            guard let percent else { return true }

            // Ponteiro: 0% em 210°, 100% em -30°.
            let p = min(max(percent, 0), 100)
            let angle = rad(210 - 240 * CGFloat(p) / 100)
            let tip = CGPoint(x: center.x + cos(angle) * (radius - lineWidth * 0.2),
                              y: center.y + sin(angle) * (radius - lineWidth * 0.2))
            cg.setStrokeColor(NSColor.labelColor.cgColor)
            cg.setLineWidth(lineWidth * 0.55)
            cg.setLineCap(.round)
            cg.move(to: center)
            cg.addLine(to: tip)
            cg.strokePath()

            let hub = lineWidth * 0.9
            cg.setFillColor(NSColor.labelColor.cgColor)
            cg.fillEllipse(in: CGRect(x: center.x - hub / 2, y: center.y - hub / 2, width: hub, height: hub))
            return true
        }
    }
}
