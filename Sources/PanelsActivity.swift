import Charts
import SwiftUI

// Painéis Apps (J5) e Histórico (J6).

// MARK: - Apps

struct AppsPanel: View {
    enum Sort: String, CaseIterable, Identifiable {
        case cpu, memory, network, disk, energy
        var id: String { rawValue }
        var title: String {
            switch self {
            case .cpu: "CPU"
            case .memory: L("Memory")
            case .network: L("Network")
            case .disk: L("Disk")
            case .energy: L("Energy")
            }
        }
    }

    @ObservedObject var model: LiveModel
    @StateObject private var sortBox = Box(Sort.cpu)
    @StateObject private var queryBox = Box("")
    @State private var detail: AppDetailTarget?
    private var sort: Sort { sortBox.value }
    private var query: String { queryBox.value }

    private struct Item: Identifiable {
        let id: String
        let name: String
        let path: String?
        let value: Double
        let text: String
    }

    private var items: [Item] {
        var out: [Item]
        switch sort {
        case .cpu:
            out = model.apps.map { Item(id: $0.name + ($0.bundlePath ?? ""), name: $0.name, path: $0.bundlePath, value: $0.cpu,
                                        text: "\(Int($0.cpu.rounded()))%") }
        case .memory:
            out = model.apps.map { Item(id: $0.name + ($0.bundlePath ?? ""), name: $0.name, path: $0.bundlePath,
                                        value: Double($0.memory), text: Fmt.size($0.memory)) }
        case .disk:
            out = model.apps.map { Item(id: $0.name + ($0.bundlePath ?? ""), name: $0.name, path: $0.bundlePath, value: $0.disk,
                                        text: "↓ \(Fmt.speed($0.diskRead))  ↑ \(Fmt.speed($0.diskWrite))") }
        case .energy:
            out = model.apps.map { Item(id: $0.name + ($0.bundlePath ?? ""), name: $0.name, path: $0.bundlePath, value: $0.watts,
                                        text: Fmt.watts($0.watts)) }
        case .network:
            out = model.traffic.map { Item(id: $0.name + ($0.bundlePath ?? ""), name: $0.name, path: $0.bundlePath, value: $0.total,
                                           text: "↓ \(Fmt.speed($0.down))  ↑ \(Fmt.speed($0.up))") }
        }
        let floor: Double = [.cpu: 0.1, .memory: 0, .disk: 1_000, .energy: 0.05, .network: 100][sort] ?? 0
        out = out.filter { $0.value > floor }
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty { out = out.filter { $0.name.localizedCaseInsensitiveContains(q) } }
        return out.sorted { $0.value > $1.value }
    }

    var body: some View {
        content.sheet(item: $detail) { AppDetailView(target: $0, model: model) }
    }

    @ViewBuilder private var content: some View {
        let rows = Array(items.prefix(200))
        let top = rows.first?.value ?? 1
        let measuring = sort != .memory && (sort == .network ? model.traffic.isEmpty : !model.appsReady)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Picker("", selection: $sortBox.value) {
                    ForEach(Sort.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 420)
                .accessibilityLabel(L("Sort apps by"))
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(L("Search apps"), text: $queryBox.value).textFieldStyle(.plain).frame(width: 160)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Theme.card, in: Capsule())
                .overlay(Capsule().strokeBorder(.primary.opacity(0.08)))
            }
            Card {
                VStack(alignment: .leading, spacing: 2) {
                    if measuring {
                        Text(L("Measuring…")).foregroundStyle(.secondary).font(.system(size: 13))
                    } else if rows.isEmpty {
                        Text(query.isEmpty ? L("Nothing relevant right now") : L("No app matches your search"))
                            .foregroundStyle(.secondary).font(.system(size: 13))
                    } else {
                        ForEach(rows) { r in
                            AppRow(name: r.name, bundlePath: r.path, value: r.text,
                                   fraction: top > 0 ? r.value / top : 0, tint: Panel.apps.tint)
                                .contentShape(Rectangle())
                                .onTapGesture { detail = AppDetailTarget(name: r.name, path: r.path) }
                            if r.id != rows.last?.id { Divider().opacity(0.5) }
                        }
                    }
                }
            }
            Text(L("Click an app to see its details."))
                .font(.system(size: 11)).foregroundStyle(.tertiary)
            Text(L("Quit and Force Quit never apply to BarStats, Finder, Dock or the login window."))
                .font(.system(size: 11)).foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Histórico

struct HistoryPanel: View {
    enum Period: Double, CaseIterable, Identifiable {
        case hour = 3600, six = 21_600, day = 86_400, week = 604_800, month = 2_592_000
        var id: Double { rawValue }
        var title: String {
            switch self {
            case .hour: L("1 hour")
            case .six: L("6 hours")
            case .day: L("24 hours")
            case .week: L("7 days")
            case .month: L("30 days")
            }
        }
    }

    @ObservedObject var model: LiveModel
    @StateObject private var periodBox = Box(Period.day)
    private var period: Period { periodBox.value }

    var body: some View {
        if let store = model.history() {
            let _ = model.historyRevision
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Picker("", selection: $periodBox.value) {
                        ForEach(Period.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 420)
                    .accessibilityLabel(L("Period"))
                    Spacer()
                    Menu {
                        Button(L("Export as CSV…")) { _ = HistoryExport.save(store.records(last: period.rawValue), asJSON: false) }
                        Button(L("Export as JSON…")) { _ = HistoryExport.save(store.records(last: period.rawValue), asJSON: true) }
                    } label: { Label(L("Export"), systemImage: "square.and.arrow.up") }
                    .menuStyle(.borderlessButton).fixedSize()
                }

                AppHistoryCard(store: model.appHistory())
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        CardTitle(text: L("What stood out"), symbol: "sparkles", tint: Panel.history.tint)
                        ForEach(HistoryInsights.lines(for: store, last: period.rawValue), id: \.self) {
                            Text($0).font(.system(size: 13))
                        }
                    }
                }
                let cols = [GridItem(.adaptive(minimum: 380), spacing: 16)]
                LazyVGrid(columns: cols, spacing: 16) {
                    HistoryCard(title: "CPU", store: store, period: period.rawValue, tint: Panel.cpu.tint,
                                metrics: [(.cpu, "CPU")], yMax: 100, format: { Fmt.percent($0) })
                    HistoryCard(title: "GPU", store: store, period: period.rawValue, tint: Panel.gpu.tint,
                                metrics: [(.gpu, "GPU")], yMax: 100, format: { Fmt.percent($0) })
                    HistoryCard(title: L("Memory pressure"), store: store, period: period.rawValue, tint: Panel.memory.tint,
                                metrics: [(.pressure, L("Pressure"))], yMax: 100, format: { Fmt.percent($0) })
                    HistoryCard(title: L("Network"), store: store, period: period.rawValue, tint: Panel.network.tint,
                                metrics: [(.netDown, "↓"), (.netUp, "↑")], yMax: nil, format: { Fmt.speed($0) })
                    HistoryCard(title: L("Disk"), store: store, period: period.rawValue, tint: Panel.disk.tint,
                                metrics: [(.diskRead, L("Read")), (.diskWrite, L("Write"))], yMax: nil, format: { Fmt.speed($0) })
                    HistoryCard(title: L("Chip temperature"), store: store, period: period.rawValue, tint: Panel.sensors.tint,
                                metrics: [(.chipTemp, L("Chip"))], yMax: 110, format: { Fmt.degrees($0) })
                    if !store.series(for: .battery, last: period.rawValue).isEmpty {
                        HistoryCard(title: L("Battery charge"), store: store, period: period.rawValue, tint: Panel.battery.tint,
                                    metrics: [(.battery, L("Charge"))], yMax: 100, format: { Fmt.percent($0) })
                        HistoryCard(title: L("Battery power (+ charging, − using)"), store: store, period: period.rawValue, tint: Panel.battery.tint,
                                    metrics: [(.batteryPower, L("Power"))], yMax: nil, format: { String(format: "%+.1f W", $0) })
                    }
                }
                Text(L("Stored only on this Mac. You can turn it off or clear it in Settings."))
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        } else {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath").font(.system(size: 20)).foregroundStyle(.secondary)
                        Text(L("History is turned off.")).foregroundStyle(.secondary).font(.system(size: 13))
                    }
                    Button(L("Turn on in Settings")) { model.selection = .settings }
                }
            }
        }
    }
}

/// Cartão de histórico: gráfico com linha de dica ao passar o mouse, média e pico do período.
struct HistoryCard: View {
    let title: String
    let store: HistoryStore
    let period: TimeInterval
    let tint: Color
    let metrics: [(Metric, String)]
    let yMax: Double?
    let format: (Double) -> String
    @StateObject private var hoverBox = Box<Date?>(nil)

    private struct Series: Identifiable {
        let id: String
        let name: String
        let color: Color
        let points: [HistoryStore.Point]
    }

    var body: some View {
        let series: [Series] = metrics.enumerated().map { i, m in
            Series(id: m.0.rawValue, name: m.1, color: i == 0 ? tint : .orange,
                   points: store.series(for: m.0, last: period))
        }
        let first = series.first?.points ?? []
        let values = first.map(\.value)
        let now = Date()
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(text: title, symbol: nil)
                if values.count < 2 {
                    Text(L("Not enough data yet.")).font(.system(size: 13)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
                } else {
                    HStack(spacing: 24) {
                        BigStat(label: L("Average"), value: format(values.reduce(0, +) / Double(values.count)), size: 18)
                        BigStat(label: L("Peak"), value: format(values.max() ?? 0), size: 18)
                    }
                    Chart {
                        ForEach(series) { s in
                            ForEach(s.points, id: \.date) { p in
                                AreaMark(x: .value("t", p.date), y: .value(s.name, p.value), series: .value("s", s.id))
                                    .foregroundStyle(LinearGradient(colors: [s.color.opacity(0.25), s.color.opacity(0.02)],
                                                                    startPoint: .top, endPoint: .bottom))
                                    .interpolationMethod(.monotone)
                                LineMark(x: .value("t", p.date), y: .value(s.name, p.value), series: .value("s", s.id))
                                    .foregroundStyle(s.color).lineStyle(StrokeStyle(lineWidth: 1.8, lineJoin: .round))
                                    .interpolationMethod(.monotone)
                            }
                        }
                        if let hover = hoverBox.value {
                            RuleMark(x: .value("t", hover)).foregroundStyle(.secondary.opacity(0.5))
                                .annotation(position: .top, spacing: 4,
                                            overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                    tooltip(series, at: hover)
                                }
                        }
                    }
                    .chartYScale(domain: 0...(yMax ?? max((series.flatMap { $0.points.map(\.value) }.max() ?? 1) * 1.2, 1)))
                    .chartXScale(domain: now.addingTimeInterval(-period)...now)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in
                            AxisGridLine().foregroundStyle(.primary.opacity(0.07))
                            AxisValueLabel { if let d = v.as(Double.self) { Text(format(d)) } }
                        }
                    }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            Rectangle().fill(.clear).contentShape(Rectangle())
                                .onContinuousHover { phase in
                                    switch phase {
                                    case .active(let p):
                                        let x = p.x - geo[proxy.plotAreaFrame].minX
                                        hoverBox.value = proxy.value(atX: x, as: Date.self)
                                    case .ended: hoverBox.value = nil
                                    }
                                }
                        }
                    }
                    .frame(height: 130)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L("%@, average %@, peak %@", title, format(values.reduce(0, +) / Double(values.count)),
                                          format(values.max() ?? 0)))
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(_ series: [Series], at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(date.formatted(date: period > 86_400 ? .abbreviated : .omitted, time: .shortened))
                .font(.system(size: 10)).foregroundStyle(.secondary)
            ForEach(series) { s in
                if let p = s.points.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }) {
                    HStack(spacing: 6) {
                        Circle().fill(s.color).frame(width: 7, height: 7)
                        Text("\(s.name) \(format(p.value))").font(.system(size: 11, weight: .medium).monospacedDigit())
                    }
                    if let app = p.app, s.id == Metric.cpu.rawValue {
                        Text(app).font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
