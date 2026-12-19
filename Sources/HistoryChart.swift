import AppKit

/// Funções puras do gráfico do histórico (sem desenho): testáveis sem tela.
enum HistoryChart {
    /// Converte uma série em pontos de 0...1 (x = posição na janela de tempo, y = valor / topo da escala).
    /// - `window`: janela mostrada; pontos fora dela são descartados.
    /// - `yMax`: topo fixo da escala (100 para CPU); sem ele, usa o maior valor da série.
    /// - `columns`: com mais pontos que colunas, cada coluna fica com o maior valor (picos não somem).
    /// Série vazia devolve []; valores iguais (e > 0) ficam numa linha reta no topo; tudo zero fica no chão.
    static func normalize(_ points: [HistoryStore.Point], window: ClosedRange<Date>,
                          yMax: Double? = nil, columns: Int = 252) -> [CGPoint] {
        let span = window.upperBound.timeIntervalSince(window.lowerBound)
        guard span > 0, columns > 0 else { return [] }
        let inside = points.filter { window.contains($0.date) && $0.value.isFinite }
            .sorted { $0.date < $1.date }
        guard !inside.isEmpty else { return [] }
        var top = yMax ?? inside.map(\.value).max() ?? 0
        if !(top > 0) { top = 1 }
        let mapped = inside.map { p in
            CGPoint(x: min(max(p.date.timeIntervalSince(window.lowerBound) / span, 0), 1),
                    y: min(max(p.value / top, 0), 1))
        }
        guard mapped.count > columns else { return mapped }
        var best: [Int: CGPoint] = [:]
        for p in mapped {
            let c = min(Int(p.x * Double(columns)), columns - 1)
            if let old = best[c], old.y >= p.y { continue }
            best[c] = p
        }
        return best.keys.sorted().map { best[$0]! }
    }

    /// Quebra um texto em linhas de até `width` caracteres, em limites de palavra.
    static func wrap(_ text: String, width: Int) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in text.split(separator: " ", omittingEmptySubsequences: true) {
            if line.isEmpty { line = String(word) }
            else if line.count + 1 + word.count <= width { line += " " + word }
            else { lines.append(line); line = String(word) }
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }
}

/// Item de menu com o gráfico de uma métrica: título, valor atual e máximo, e a curva com área.
/// Só desenha quando o menu abre (o desenho é do AppKit); não guarda nada em segundo plano.
final class HistoryChartView: NSView {
    static let size = NSSize(width: 280, height: 56)

    let title: String
    let detail: String
    let points: [CGPoint]      // normalizados (0...1), do mais antigo ao mais novo

    init(title: String, detail: String, points: [CGPoint]) {
        self.title = title; self.detail = detail; self.points = points
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        // VoiceOver: o gráfico é uma imagem com resumo em frase (título, janela, agora e máximo).
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(L("%@, last 24 hours, now %@", title, detail))
    }

    required init?(coder: NSCoder) { fatalError("não usado") }

    override var isFlipped: Bool { true }

    override var intrinsicContentSize: NSSize { Self.size }

    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let inset: CGFloat = 14
            let accent = NSColor.controlAccentColor
            
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.labelColor]
            let detailAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.secondaryLabelColor]
            let t = NSAttributedString(string: title, attributes: titleAttrs)
            let d = NSAttributedString(string: detail, attributes: detailAttrs)
            let dw = min(d.size().width, bounds.width - 2 * inset - t.size().width - 8)
            d.draw(with: NSRect(x: bounds.width - inset - dw, y: 4, width: dw, height: 14),
                   options: [.truncatesLastVisibleLine, .usesLineFragmentOrigin])
            t.draw(at: NSPoint(x: inset, y: 4))

            let plot = NSRect(x: inset, y: 24, width: bounds.width - 2 * inset, height: 26)
            NSColor.separatorColor.setFill()
            NSRect(x: plot.minX, y: plot.maxY, width: plot.width, height: 0.5).fill()
            guard !points.isEmpty else { return }

            func map(_ p: CGPoint) -> NSPoint {
                NSPoint(x: plot.minX + p.x * plot.width, y: plot.maxY - p.y * plot.height)
            }
            if points.count == 1 {
                let c = map(points[0])
                accent.setFill()
                NSBezierPath(ovalIn: NSRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4)).fill()
                return
            }
            let line = NSBezierPath()
            line.move(to: map(points[0]))
            for p in points.dropFirst() { line.line(to: map(p)) }
            let area = line.copy() as! NSBezierPath
            area.line(to: NSPoint(x: map(points[points.count - 1]).x, y: plot.maxY))
            area.line(to: NSPoint(x: map(points[0]).x, y: plot.maxY))
            area.close()
            accent.withAlphaComponent(0.25).setFill()
            area.fill()
            accent.setStroke()
            line.lineWidth = 1.25
            line.lineJoinStyle = .round
            line.stroke()
        }
    }
}
