import AppKit

// Teste sem tela do gráfico do histórico: função pura de normalização + desenho fora da tela em PNG.
// Uso: Tools/test-chart.sh [pasta-dos-PNG]   (compila junto Sources/History.swift e HistoryChart.swift)
@main
struct ChartTest {
    nonisolated(unsafe) static var failed = false
    static func check(_ ok: Bool, _ text: String) {
        print((ok ? "ok: " : "FALHOU: ") + text)
        if !ok { failed = true }
    }

    static func pt(_ t: Double, _ v: Double, base: Date) -> HistoryStore.Point {
        .init(date: base.addingTimeInterval(t), value: v, peak: nil, app: nil, step: 10)
    }

    @MainActor
    static func main() {
        let now = Date(), day: TimeInterval = 24 * 3600
        let win = now.addingTimeInterval(-day)...now
        let base = win.lowerBound

        // Normalização
        check(HistoryChart.normalize([], window: win).isEmpty, "série vazia → nenhum ponto")
        let one = HistoryChart.normalize([pt(day / 2, 30, base: base)], window: win, yMax: 100)
        check(one.count == 1 && abs(one[0].x - 0.5) < 1e-9 && abs(one[0].y - 0.3) < 1e-9, "1 ponto → x 0,5 e y 0,3")
        let flat = HistoryChart.normalize((0..<5).map { pt(Double($0) * 1000, 7, base: base) }, window: win)
        check(flat.count == 5 && flat.allSatisfy { $0.y == 1 }, "valores iguais → linha reta no topo")
        let zeros = HistoryChart.normalize((0..<5).map { pt(Double($0) * 1000, 0, base: base) }, window: win)
        check(zeros.allSatisfy { $0.y == 0 && $0.y.isFinite }, "tudo zero → no chão, sem NaN")
        let outside = HistoryChart.normalize([pt(-10, 5, base: base), pt(day + 10, 5, base: base), pt(10, 5, base: base)], window: win)
        check(outside.count == 1, "pontos fora da janela são descartados")
        let capped = HistoryChart.normalize([pt(1, 250, base: base)], window: win, yMax: 100)
        check(capped[0].y == 1, "valor acima do topo fixo é limitado a 1")
        let dense = (0..<3000).map { pt(Double($0) * day / 3000, $0 == 1234 ? 100 : 10, base: base) }
        let reduced = HistoryChart.normalize(dense, window: win, columns: 100)
        check(reduced.count <= 100 && reduced.contains { $0.y == 1 }, "muitos pontos → no máximo 'colunas', pico preservado")
        check(zip(reduced, reduced.dropFirst()).allSatisfy { $0.x <= $1.x }, "pontos em ordem de tempo")
        check(HistoryChart.wrap("um dois três quatro cinco", width: 10) == ["um dois", "três", "quatro", "cinco"], "quebra de linha por palavra")
        check(HistoryChart.wrap("", width: 10).isEmpty, "quebra de texto vazio")

        // Desenho fora da tela, em claro e escuro
        let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : NSTemporaryDirectory()
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        _ = NSApplication.shared
        let wave = (0..<600).map { i -> HistoryStore.Point in
            let v = 30 + 25 * sin(Double(i) / 40) + (i % 97 == 0 ? 40 : 0)
            return pt(Double(i) * day / 600, v, base: base)
        }
        let cases: [(String, String, [CGPoint])] = [
            ("CPU", "21% (max 92%)", HistoryChart.normalize(wave, window: win, yMax: 100)),
            ("Network (download)", "128 KB/s (max 8.2 MB/s)", HistoryChart.normalize(wave, window: win)),
            ("Chip temperature", "51 °C (max 84 °C)", HistoryChart.normalize([pt(day - 5, 51, base: base)], window: win)),
            ("Disk (write)", "0 B/s (max 0 B/s)", HistoryChart.normalize((0..<20).map { pt(Double($0) * 4000, 0, base: base) }, window: win)),
        ]
        for (name, appearance) in [("claro", NSAppearance.Name.aqua), ("escuro", .darkAqua)] {
            let stack = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 56 * CGFloat(cases.count)))
            stack.wantsLayer = true
            let bg = NSAppearance(named: appearance)!
            stack.appearance = bg
            var y: CGFloat = 0
            for c in cases.reversed() {
                let v = HistoryChartView(title: c.0, detail: c.1, points: c.2)
                v.frame.origin = NSPoint(x: 0, y: y)
                stack.addSubview(v)
                y += 56
            }
            guard let rep = stack.bitmapImageRepForCachingDisplay(in: stack.bounds) else { check(false, "bitmap \(name)"); continue }
            // fundo parecido com o do menu, para enxergar o contraste
            bg.performAsCurrentDrawingAppearance {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                (name == "claro" ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.18, alpha: 1)).setFill()
                stack.bounds.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            stack.cacheDisplay(in: stack.bounds, to: rep)
            let png = rep.representation(using: .png, properties: [:])
            let path = (dir as NSString).appendingPathComponent("grafico-\(name).png")
            check(png != nil && (try? png!.write(to: URL(fileURLWithPath: path))) != nil, "PNG \(name) salvo")
            print("  → \(path)")
        }
        exit(failed ? 1 : 0)
    }
}
