// Desenho compartilhado do ícone do BarStats (usado por make-icon.swift e make-banner.swift).
// Conceito: um medidor com ponteiro, nas cores da pressão da memória (verde, amarelo, vermelho).
// Este arquivo não roda sozinho; veja o comando no topo de cada script.
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Desenha o ícone numa tela de 1024 × 1024 unidades (quem chama aplica a escala).
func drawIcon(_ cg: CGContext) {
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

    drawGauge(cg)

    // Brilho fino na borda de cima
    cg.restoreGState()
    cg.saveGState()
    cg.addPath(bodyPath)
    cg.setLineWidth(3)
    cg.setStrokeColor(color(0xFFFFFF, 0.12).cgColor)
    cg.strokePath()
    cg.restoreGState()
}

/// Só o medidor (trilho, faixas, marcas, ponteiro e eixo), sem fundo: camada de frente do ícone em camadas.
func drawGauge(_ cg: CGContext) {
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
}
