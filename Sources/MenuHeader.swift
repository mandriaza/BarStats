import AppKit

/// Um bloco do cabeçalho do menu: anel pequeno (ou símbolo), número grande e legenda.
struct HeaderBlock {
    var title: String
    var value: String          // número grande; vazio usa `lines`
    var lines: [String] = []   // linhas menores no lugar do número (rede)
    var detail: String = ""
    var fraction: Double?      // 0...1 para o anel; nil desenha o símbolo
    var color: NSColor = .systemGreen
    var symbol: String = ""
    var quiet = false          // valor em cor secundária (zero em destaque parece erro)
}

/// Cabeçalho estilo widget no topo do menu (HIG H7): blocos lado a lado, sem fundo nem borda
/// (o menu do sistema já é a superfície), cor só no anel. Desenho próprio em `draw`, com cores
/// dinâmicas do sistema: segue claro, escuro e contraste aumentado sem nada extra.
final class MenuHeaderView: NSView {
    static let margin: CGFloat = 14
    static let gap: CGFloat = 10
    static let ring: CGFloat = 32
    static let height: CGFloat = 62

    var blocks: [HeaderBlock] = [] {
        didSet {
            setFrameSize(NSSize(width: max(frame.width, Self.width(for: blocks)), height: Self.height))
            needsDisplay = true
        }
    }

    /// Texto para o VoiceOver e para o `--dump-menu`.
    var summary: String = "" {
        didSet { setAccessibilityLabel(summary) }
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 400, height: Self.height))
        autoresizingMask = [.width]
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não usado") }

    override var isFlipped: Bool { true }

    private static func blockWidth(_ b: HeaderBlock) -> CGFloat { b.lines.isEmpty ? 92 : 112 }

    static func width(for blocks: [HeaderBlock]) -> CGFloat {
        guard !blocks.isEmpty else { return 400 }
        return margin * 2 + blocks.map(blockWidth).reduce(0, +) + gap * CGFloat(blocks.count - 1)
    }

    /// Cor do anel pela faixa, como o medidor da barra.
    static func color(forPercent p: Double) -> NSColor {
        p < 60 ? .systemGreen : (p < 85 ? .systemYellow : .systemRed)
    }

    override func draw(_ dirtyRect: NSRect) {
        var x = Self.margin
        for b in blocks {
            drawBlock(b, at: x)
            x += Self.blockWidth(b) + Self.gap
        }
    }

    private func drawBlock(_ b: HeaderBlock, at x: CGFloat) {
        let ringRect = NSRect(x: x, y: (bounds.height - Self.ring) / 2, width: Self.ring, height: Self.ring)
        if let fraction = b.fraction {
            drawRing(in: ringRect, fraction: fraction, color: b.color)
        }
        if !b.symbol.isEmpty, let image = NSImage(systemSymbolName: b.symbol, accessibilityDescription: nil) {
            let size: CGFloat = b.fraction == nil ? 18 : 13
            let config = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
                .applying(.init(hierarchicalColor: .secondaryLabelColor))
            if let img = image.withSymbolConfiguration(config) {
                let s = img.size
                img.draw(in: NSRect(x: ringRect.midX - s.width / 2, y: ringRect.midY - s.height / 2,
                                    width: s.width, height: s.height))
            }
        }

        // Coluna de texto, centrada na altura do bloco.
        let titleFont = NSFont.systemFont(ofSize: 10, weight: .medium)
        let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        let lineFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        let detailFont = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        var rows: [(String, NSFont, NSColor)] = [(b.title, titleFont, .secondaryLabelColor)]
        if b.lines.isEmpty {
            rows.append((b.value, valueFont, b.quiet ? .secondaryLabelColor : .labelColor))
        } else {
            for line in b.lines { rows.append((line, lineFont, b.quiet ? .secondaryLabelColor : .labelColor)) }
        }
        if !b.detail.isEmpty { rows.append((b.detail, detailFont, .tertiaryLabelColor)) }

        let textX = ringRect.maxX + 8
        let maxWidth = x + Self.blockWidth(b) - textX
        let heights = rows.map { ceil($0.1.ascender - $0.1.descender) }
        var y = (bounds.height - heights.reduce(0, +)) / 2
        for (row, h) in zip(rows, heights) {
            let para = NSMutableParagraphStyle()
            para.lineBreakMode = .byTruncatingTail
            let attrs: [NSAttributedString.Key: Any] = [.font: row.1, .foregroundColor: row.2, .paragraphStyle: para]
            (row.0 as NSString).draw(in: NSRect(x: textX, y: y, width: maxWidth, height: h), withAttributes: attrs)
            y += h
        }
    }

    private func drawRing(in rect: NSRect, fraction: Double, color: NSColor) {
        let line: CGFloat = 4
        let r = rect.insetBy(dx: line / 2, dy: line / 2)
        let track = NSBezierPath(ovalIn: r)
        track.lineWidth = line
        NSColor.quaternaryLabelColor.setStroke()
        track.stroke()

        let f = min(max(fraction, 0), 1)
        guard f > 0.005 else { return }
        // Começa no topo e anda no sentido horário (vista invertida: ângulos crescem para baixo).
        let arc = NSBezierPath()
        arc.appendArc(withCenter: NSPoint(x: r.midX, y: r.midY), radius: r.width / 2,
                      startAngle: -90, endAngle: -90 + 360 * f, clockwise: false)
        arc.lineWidth = line
        arc.lineCapStyle = .round
        color.setStroke()
        arc.stroke()
    }

    /// Desenha o cabeçalho em 2x sobre o fundo de janela, para conferir o desenho sem abrir o menu.
    static func renderRep(blocks: [HeaderBlock], dark: Bool) -> NSBitmapImageRep? {
        let view = MenuHeaderView()
        view.blocks = blocks
        view.setFrameSize(NSSize(width: width(for: blocks), height: height))
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        view.appearance = appearance
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width * 2),
                                         pixelsHigh: Int(view.bounds.height * 2), bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        rep.size = view.bounds.size
        appearance.performAsCurrentDrawingAppearance {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSColor.windowBackgroundColor.setFill()
            view.bounds.fill()
            NSGraphicsContext.restoreGraphicsState()
            view.cacheDisplay(in: view.bounds, to: rep)
        }
        return rep
    }

    /// Junta as imagens uma embaixo da outra num PNG.
    static func writeStacked(_ reps: [NSBitmapImageRep], to url: URL) -> Bool {
        guard let first = reps.first else { return false }
        let w = first.pixelsWide, h = reps.map(\.pixelsHigh).reduce(0, +)
        guard let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return false }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
        var y = h
        for rep in reps {
            y -= rep.pixelsHigh
            rep.draw(in: NSRect(x: 0, y: y, width: rep.pixelsWide, height: rep.pixelsHigh))
        }
        NSGraphicsContext.restoreGraphicsState()
        return (try? out.representation(using: .png, properties: [:])?.write(to: url)) != nil
    }
}
