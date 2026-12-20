import AppIntents
import Foundation

// Atalhos (app Atalhos e Spotlight): "Medir o Mac" devolve CPU, GPU, memória, rede e disco numa frase.
// Roda no próprio app, só leitura, nada sai do Mac.

struct MeasureMacIntent: AppIntent {
    static let title: LocalizedStringResource = "Measure the Mac"
    static let description = IntentDescription("Returns the current CPU, GPU, memory, network and disk numbers.")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let sampler = MetricsSampler()
        _ = sampler.sample()
        try? await Task.sleep(for: .seconds(1))
        let s = sampler.sample()
        let text: String = {
            func gb(_ b: UInt64) -> String { String(format: "%.1f GB", Double(b) / 1_073_741_824) }
            func speed(_ v: Double) -> String { v >= 1_048_576 ? String(format: "%.1f MB/s", v / 1_048_576) : String(format: "%.0f KB/s", v / 1024) }
            var parts = [String(format: "CPU %.0f%%", s.cpu)]
            if let g = s.gpu { parts.append(String(format: "GPU %.0f%%", g)) }
            parts.append("RAM \(gb(s.ramUsed)) / \(gb(s.ramTotal))")
            if let p = s.pressure { parts.append(String(format: "pressure %.0f%%", p.percent)) }
            parts.append("↓ \(speed(s.netDown)) ↑ \(speed(s.netUp))")
            parts.append("disk R \(speed(s.diskRead)) W \(speed(s.diskWrite))")
            return parts.joined(separator: " · ")
        }()
        return .result(value: text)
    }
}

struct BarStatsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: MeasureMacIntent(), phrases: ["Measure the Mac with \(.applicationName)",
                                                          "How is my Mac in \(.applicationName)"],
                    shortTitle: "Measure the Mac", systemImageName: "gauge.with.dots.needle.67percent")
    }
}
