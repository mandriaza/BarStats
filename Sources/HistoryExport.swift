import AppKit
import UniformTypeIdentifiers

/// Exporta o histórico gravado (T5) em CSV ou JSON, para planilhas e scripts. Só leitura do que já existe.
enum HistoryExport {
    static let header = "time,cpu_percent,cpu_peak_percent,gpu_percent,ram_used_bytes,memory_pressure_percent,net_down_bytes_s,net_up_bytes_s,disk_read_bytes_s,disk_write_bytes_s,chip_temp_c,battery_percent,battery_watts,top_app"

    static func csv(_ records: [HistoryRecord]) -> String {
        let iso = ISO8601DateFormatter()
        func n(_ v: Double?) -> String { v.map { String(format: "%g", $0) } ?? "" }
        func q(_ s: String?) -> String { "\"" + (s ?? "").replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var out = header + "\n"
        for r in records {
            out += [iso.string(from: r.date), n(r.cpu), n(r.cpuPeak), n(r.gpu), n(r.ram), n(r.pres), n(r.down), n(r.up),
                    n(r.dr), n(r.dw), n(r.temp), n(r.bat), n(r.bw), q(r.app)].joined(separator: ",") + "\n"
        }
        return out
    }

    static func json(_ records: [HistoryRecord]) -> Data? {
        let iso = ISO8601DateFormatter()
        let rows: [[String: Any]] = records.map { r in
            var d: [String: Any] = ["time": iso.string(from: r.date), "cpu_percent": r.cpu, "cpu_peak_percent": r.cpuPeak,
                                    "ram_used_bytes": r.ram, "memory_pressure_percent": r.pres, "net_down_bytes_s": r.down,
                                    "net_up_bytes_s": r.up, "disk_read_bytes_s": r.dr, "disk_write_bytes_s": r.dw]
            if let g = r.gpu { d["gpu_percent"] = g }
            if let t = r.temp { d["chip_temp_c"] = t }
            if let b = r.bat { d["battery_percent"] = b }
            if let w = r.bw { d["battery_watts"] = w }
            if let a = r.app { d["top_app"] = a }
            return d
        }
        return try? JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
    }

    /// Abre o painel de salvar e grava no formato escolhido; devolve o caminho gravado.
    @MainActor
    static func save(_ records: [HistoryRecord], asJSON: Bool) -> String? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [asJSON ? .json : .commaSeparatedText]
        panel.nameFieldStringValue = "BarStats-" + ISO8601DateFormatter().string(from: Date()).prefix(10) + (asJSON ? ".json" : ".csv")
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        let data = asJSON ? json(records) : csv(records).data(using: .utf8)
        guard let data, (try? data.write(to: url, options: .atomic)) != nil else { return nil }
        return url.path
    }
}
