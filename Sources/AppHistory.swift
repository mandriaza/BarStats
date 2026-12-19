import Foundation
import SwiftUI

/// Histórico por app (T1b): a cada minuto soma, por hora, o tempo de CPU, a energia, o disco e a maior
/// memória de cada app que trabalhou. Local, 30 dias, ligado ao mesmo botão "Guardar histórico".
struct AppHour: Codable, Sendable, Equatable {
    var t: Int                 // início da hora (s desde 1970)
    var apps: [String: Entry]  // chave = nome do app
    struct Entry: Codable, Sendable, Equatable {
        var path: String?
        var cpu: Double        // segundos de CPU (de um núcleo)
        var joules: Double
        var disk: Double       // bytes lidos + gravados
        var mem: UInt64        // maior footprint visto
    }
}

struct AppTotal: Sendable, Identifiable {
    let name: String
    let path: String?
    var cpuSeconds: Double
    var joules: Double
    var disk: Double
    var maxMemory: UInt64
    var id: String { name }
    var wattHours: Double { joules / 3600 }
}

@MainActor
final class AppHistoryStore {
    static let retention: TimeInterval = 30 * 86400
    static let perHour = 20
    static let maxFileBytes = 4 * 1_048_576
    static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BarStats/apps-history.json")
    }

    private(set) var hours: [AppHour] = []
    private let sampler = ProcessSampler()
    private var lastSample: Date?
    private var lastSave = Date()
    private var dirty = false
    let fileURL: URL?

    init(fileURL: URL? = AppHistoryStore.defaultURL) {
        self.fileURL = fileURL
        if let url = fileURL,
           let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int, size <= Self.maxFileBytes,
           let data = try? Data(contentsOf: url), let h = try? JSONDecoder().decode([AppHour].self, from: data) {
            let limit = Int(Date().timeIntervalSince1970) + 3600
            hours = h.filter { $0.t >= 0 && $0.t <= limit }.sorted { $0.t < $1.t }
        }
    }

    /// Chame a cada ciclo da barra; só mede de fato a cada 60 s (a primeira leitura só serve de base).
    func tick(now: Date = Date()) {
        if let last = lastSample, now.timeIntervalSince(last) < 59 { save(now: now); return }
        let elapsed = lastSample.map { now.timeIntervalSince($0) } ?? 0
        let apps = sampler.sample()
        lastSample = now
        guard elapsed > 0, elapsed < 300 else { return }
        checkAppAlert(apps)
        record(apps, elapsed: elapsed, now: now)
        save(now: now)
    }

    // MARK: Alerta por app (CPU alta por 5 minutos seguidos), desligado por padrão

    static let alertKey = "alertaAppCPU"   // % de um núcleo; 0 = desligado
    static let alertMinutes = 5
    private var streak: [String: Int] = [:]

    /// Devolve os apps que acabaram de completar a sequência (testável sem notificação).
    @discardableResult
    func evaluateAlert(_ apps: [AppUsage], threshold: Double) -> [AppUsage] {
        guard threshold > 0 else { streak = [:]; return [] }
        var next: [String: Int] = [:]
        var fired: [AppUsage] = []
        for a in apps where a.cpu >= threshold {
            let n = (streak[a.name] ?? 0) + 1
            next[a.name] = n
            if n == Self.alertMinutes { fired.append(a) }
        }
        streak = next
        return fired
    }

    private func checkAppAlert(_ apps: [AppUsage]) {
        let threshold = Double(UserDefaults.standard.integer(forKey: Self.alertKey))
        let own = Bundle.main.bundlePath
        for a in evaluateAlert(apps, threshold: threshold) where a.bundlePath != own {
            Task { @MainActor in
                await Notifier.send(title: L("%@ is using a lot of CPU", a.name),
                                    body: L("%@ has used %d%% of a core for %d minutes.", a.name, Int(a.cpu.rounded()), Self.alertMinutes))
            }
        }
    }

    func record(_ apps: [AppUsage], elapsed: Double, now: Date) {
        let hour = Int(now.timeIntervalSince1970) / 3600 * 3600
        var bucket = hours.last?.t == hour ? hours.removeLast() : AppHour(t: hour, apps: [:])
        for a in apps where a.cpu >= 0.5 || a.watts >= 0.02 || a.disk >= 10_000 {
            let key = String(a.name.prefix(60))
            var e = bucket.apps[key] ?? AppHour.Entry(path: a.bundlePath, cpu: 0, joules: 0, disk: 0, mem: 0)
            e.cpu += a.cpu / 100 * elapsed
            e.joules += a.watts * elapsed
            e.disk += a.disk * elapsed
            e.mem = max(e.mem, a.memory)
            bucket.apps[key] = e
        }
        if bucket.apps.count > Self.perHour * 3 { // poda: fica com os que mais gastaram energia + CPU
            let keep = bucket.apps.sorted { $0.value.joules + $0.value.cpu > $1.value.joules + $1.value.cpu }.prefix(Self.perHour * 2)
            bucket.apps = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
        hours.append(bucket)
        let cutoff = Int(now.timeIntervalSince1970 - Self.retention)
        hours.removeAll { $0.t < cutoff }
        dirty = true
    }

    /// Soma por app no período (`last` segundos para trás), do maior para o menor pelo critério.
    func totals(last: TimeInterval, now: Date = Date()) -> [AppTotal] {
        let from = Int(now.timeIntervalSince1970 - last)
        var map: [String: AppTotal] = [:]
        for h in hours where h.t + 3600 > from {
            for (name, e) in h.apps {
                var t = map[name] ?? AppTotal(name: name, path: e.path, cpuSeconds: 0, joules: 0, disk: 0, maxMemory: 0)
                t.cpuSeconds += e.cpu; t.joules += e.joules; t.disk += e.disk; t.maxMemory = max(t.maxMemory, e.mem)
                map[name] = t
            }
        }
        return Array(map.values)
    }

    private func save(now: Date) {
        guard dirty, now.timeIntervalSince(lastSave) >= 600, let url = fileURL else { return }
        flush(to: url, now: now)
    }

    func flush(to url: URL? = nil, now: Date = Date()) {
        guard let url = url ?? fileURL, let data = try? JSONEncoder().encode(hours) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if (try? data.write(to: url, options: .atomic)) != nil {
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            lastSave = now; dirty = false
        }
    }

    func clear() {
        hours = []
        dirty = false
        if let url = fileURL { try? FileManager.default.removeItem(at: url) }
    }
}

struct AppHistoryCard: View {
    enum Period: Double, CaseIterable, Identifiable {
        case day = 86_400, week = 604_800, month = 2_592_000
        var id: Double { rawValue }
        var title: String { switch self { case .day: L("24 hours"); case .week: L("7 days"); case .month: L("30 days") } }
    }
    enum Order: String, CaseIterable, Identifiable {
        case energy, cpu, disk
        var id: String { rawValue }
        var title: String { switch self { case .energy: L("Energy"); case .cpu: "CPU"; case .disk: L("Disk") } }
    }

    let store: AppHistoryStore?
    @StateObject private var periodBox = Box(Period.day)
    @StateObject private var orderBox = Box(Order.energy)

    private func value(_ t: AppTotal) -> Double {
        switch orderBox.value { case .energy: t.joules; case .cpu: t.cpuSeconds; case .disk: t.disk }
    }

    private func text(_ t: AppTotal) -> String {
        switch orderBox.value {
        case .energy: String(format: "%.2f Wh", t.wattHours)
        case .cpu: t.cpuSeconds >= 3600 ? String(format: "%.1f h", t.cpuSeconds / 3600) : String(format: "%.0f min", t.cpuSeconds / 60)
        case .disk: Fmt.size(UInt64(t.disk))
        }
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    CardTitle(text: L("Apps over time"), symbol: "square.grid.2x2.fill", tint: Panel.history.tint)
                    Spacer()
                    Picker("", selection: $orderBox.value) { ForEach(Order.allCases) { Text($0.title).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 200)
                    Picker("", selection: $periodBox.value) { ForEach(Period.allCases) { Text($0.title).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 220)
                }
                let rows = (store?.totals(last: periodBox.value.rawValue) ?? []).filter { value($0) > 0 }
                    .sorted { value($0) > value($1) }.prefix(15)
                if rows.isEmpty {
                    Text(store == nil ? L("History is turned off") : L("Collecting… one sample per minute, results appear within a few minutes."))
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                } else {
                    let top = value(rows.first!)
                    ForEach(Array(rows)) { t in
                        AppRow(name: t.name, bundlePath: t.path, value: text(t), fraction: top > 0 ? value(t) / top : 0,
                               tint: Panel.history.tint, actions: false)
                    }
                }
            }
        }
    }
}
