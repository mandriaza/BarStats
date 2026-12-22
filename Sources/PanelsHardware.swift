import SwiftUI

// Visão geral e painéis de hardware da janela (J3, J4).

private let efficiencyColor = Color(red: 0.20, green: 0.75, blue: 0.62)
private let performanceColor = Color(red: 0.62, green: 0.45, blue: 0.95)

/// Lista curta dos apps que mais usam um recurso, usada dentro dos painéis de hardware.
struct TopAppsCard: View {
    enum Kind { case cpu, memory, disk, energy }
    let kind: Kind
    @ObservedObject var model: LiveModel
    let tint: Color
    var limit = 5

    private var title: String {
        switch kind {
        case .cpu: L("Top apps by CPU")
        case .memory: L("Top apps by memory")
        case .disk: L("Top apps by disk")
        case .energy: L("Top apps by energy use")
        }
    }

    private func metric(_ a: AppUsage) -> Double {
        switch kind {
        case .cpu: a.cpu
        case .memory: Double(a.memory)
        case .disk: a.disk
        case .energy: a.watts
        }
    }

    private func text(_ a: AppUsage) -> String {
        switch kind {
        case .cpu: "\(Int(a.cpu.rounded()))%"
        case .memory: Fmt.size(a.memory)
        case .disk: "↓ \(Fmt.speed(a.diskRead))  ↑ \(Fmt.speed(a.diskWrite))"
        case .energy: Fmt.watts(a.watts)
        }
    }

    private var minimum: Double {
        switch kind { case .cpu: 0.1; case .memory: 0; case .disk: 1_000; case .energy: 0.05 }
    }

    var body: some View {
        let needsDelta = kind != .memory
        let rows = model.apps.filter { metric($0) > minimum }.sorted { metric($0) > metric($1) }.prefix(limit)
        let top = rows.first.map(metric) ?? 1
        Card {
            VStack(alignment: .leading, spacing: 8) {
                CardTitle(text: title, symbol: "square.grid.2x2.fill", tint: tint)
                if needsDelta && !model.appsReady {
                    Text(L("Measuring…")).foregroundStyle(.secondary).font(.system(size: 13))
                } else if rows.isEmpty {
                    Text(L("Nothing relevant right now")).foregroundStyle(.secondary).font(.system(size: 13))
                } else {
                    ForEach(Array(rows), id: \.name) { a in
                        AppRow(name: a.name, bundlePath: a.bundlePath, value: text(a),
                               fraction: top > 0 ? metric(a) / top : 0, tint: tint)
                    }
                }
            }
        }
    }
}

// MARK: - Visão geral

struct OverviewPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        let s = model.snapshot
        let columns = [GridItem(.adaptive(minimum: 300), spacing: 16)]
        VStack(alignment: .leading, spacing: 16) {
            LazyVGrid(columns: columns, spacing: 16) {
                tile(.cpu) {
                    HStack(spacing: 16) {
                        Ring(value: s?.cpu ?? 0, tint: Panel.cpu.tint, size: 112)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(coresLine(s?.cores ?? [])).font(.system(size: 12)).foregroundStyle(.secondary)
                            spark(model.series.cpu, Panel.cpu.tint, max: 100)
                        }
                    }
                }
                tile(.gpu) {
                    HStack(spacing: 16) {
                        Ring(value: s?.gpu ?? 0, tint: Panel.gpu.tint, size: 112, centerText: s?.gpu == nil ? "–" : nil)
                        spark(model.series.gpu, Panel.gpu.tint, max: 100)
                    }
                }
                tile(.memory) {
                    HStack(spacing: 16) {
                        Ring(value: s?.pressure?.percent ?? 0, tint: Panel.memory.tint, size: 112, caption: L("pressure"))
                        VStack(alignment: .leading, spacing: 6) {
                            if let s {
                                Text("\(Fmt.gb(s.ramUsed)) GB \(L("of")) \(Fmt.gb(s.ramTotal)) GB")
                                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                                Text(levelName(s.pressure?.level)).font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                            spark(model.series.pressure, Panel.memory.tint, max: 100)
                        }
                    }
                }
                tile(.network) {
                    HStack(spacing: 16) {
                        let down = s?.netDown ?? 0, up = s?.netUp ?? 0
                        let idle = down + up < 1_000
                        let peak = max(1_000_000, model.series.down.max() ?? 0)
                        Ring(value: idle ? 0 : down / peak * 100, tint: Panel.network.tint, size: 112,
                             centerText: idle ? L("Idle") : "↓", caption: idle ? nil : Fmt.speed(down))
                        VStack(alignment: .leading, spacing: 4) {
                            BigStat(label: L("Upload"), value: up < 50 ? "–" : Fmt.speed(up), size: 18, muted: up < 50)
                            spark2(model.series.down, model.series.up, Panel.network.tint)
                        }
                    }
                }
                tile(.disk) { diskTile(s) }
                if let b = model.battery { tile(.battery) { batteryTile(b) } }
                if let t = model.temps, let chip = t.chip {
                    tile(.sensors) {
                        HStack(spacing: 16) {
                            BigStat(label: L("Chip"), value: Fmt.degrees(chip), size: 34)
                            VStack(alignment: .leading, spacing: 4) {
                                if let v = t.ssd { Text(L("SSD %@", Fmt.degrees(v))) }
                                if let v = t.battery { Text(L("battery %@", Fmt.degrees(v))) }
                                if let v = t.chipMax { Text(L("hottest %@", Fmt.degrees(v))) }
                            }
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func tile<C: View>(_ panel: Panel, @ViewBuilder _ content: () -> C) -> some View {
        Button { model.selection = panel } label: {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        CardTitle(text: panel.title, symbol: panel.symbol, tint: panel.tint)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                    }
                    content()
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(panel.title)
        .accessibilityHint(L("Opens the %@ panel", panel.title))
    }

    private func diskTile(_ s: SystemSnapshot?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let d = model.disk {
                let used = d.total - min(d.free, d.total)
                BigStat(label: L("Free"), value: "\(Fmt.gb(d.free)) GB", size: 26)
                MeterBar(fraction: Double(used) / Double(d.total), tint: Panel.disk.tint)
                Text(L("%@ GB used of %@ GB", Fmt.gb(used), Fmt.gb(d.total)))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Text("↓ \(Fmt.speed(s?.diskRead ?? 0))  ↑ \(Fmt.speed(s?.diskWrite ?? 0))")
                .font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private func batteryTile(_ b: BatteryInfo) -> some View {
        HStack(spacing: 16) {
            Ring(value: Double(b.percent), tint: Panel.battery.tint, size: 112, centerText: "\(b.percent)%", warns: false)
            VStack(alignment: .leading, spacing: 4) {
                Text(batteryState(b)).font(.system(size: 13, weight: .medium))
                if let h = b.health { Text(L("health %d%%", h)) }
                if let c = b.cycles { Text(L("%d cycles", c)) }
            }
            .font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }

    private func spark(_ values: [Double], _ color: Color, max: Double?) -> some View {
        LiveChart(lines: [ChartLine(id: "a", name: "", values: values, color: color)], yMax: max, height: 64,
                  format: { "\(Int($0.rounded()))%" })
            .chartYAxis(.hidden).chartXAxis(.hidden)
    }

    private func spark2(_ a: [Double], _ b: [Double], _ color: Color) -> some View {
        LiveChart(lines: [ChartLine(id: "d", name: "↓", values: a, color: color),
                          ChartLine(id: "u", name: "↑", values: b, color: color.opacity(0.5))],
                  height: 56, format: { Fmt.speed($0) })
            .chartYAxis(.hidden).chartXAxis(.hidden)
    }
}

func coresLine(_ cores: [CoreLoad]) -> String {
    let e = cores.filter { $0.isPerformance == false }.count, p = cores.filter { $0.isPerformance == true }.count
    if e + p == 0 { return cores.isEmpty ? "" : L("%d cores", cores.count) }
    return L("%d efficiency · %d performance cores", e, p)
}

func levelName(_ level: MemoryPressure.Level?) -> String {
    switch level {
    case .normal: L("Pressure: normal")
    case .warning: L("Pressure: warning")
    case .critical: L("Pressure: critical")
    case nil: ""
    }
}

func batteryState(_ b: BatteryInfo) -> String {
    if b.isCharging { return b.secondsRemaining.map { L("charging, %@ to full", Fmt.duration($0)) } ?? L("charging") }
    if b.onACPower { return L("plugged in") }
    return b.secondsRemaining.map { L("%@ remaining", Fmt.duration($0)) } ?? L("calculating time remaining")
}

// MARK: - CPU

struct CPUPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        let s = model.snapshot
        VStack(alignment: .leading, spacing: 16) {
            Card {
                HStack(alignment: .top, spacing: 24) {
                    Ring(value: s?.cpu ?? 0, tint: Panel.cpu.tint, size: 132)
                    VStack(alignment: .leading, spacing: 10) {
                        CardTitle(text: L("Load, last minutes"), symbol: "waveform.path.ecg", tint: Panel.cpu.tint)
                        LiveChart(lines: [ChartLine(id: "cpu", name: "CPU", values: model.series.cpu, color: Panel.cpu.tint)],
                                  yMax: 100, height: 130, format: { Fmt.percent($0) })
                    }
                }
            }
            if let cores = s?.cores, !cores.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        CardTitle(text: L("Cores"), symbol: "cpu", tint: Panel.cpu.tint)
                        Text(coresLine(cores)).font(.system(size: 12)).foregroundStyle(.secondary)
                        coreGroup(L("Efficiency"), cores.filter { $0.isPerformance == false }, efficiencyColor)
                        coreGroup(L("Performance"), cores.filter { $0.isPerformance == true }, performanceColor)
                        coreGroup(nil, cores.filter { $0.isPerformance == nil }, Panel.cpu.tint)
                    }
                }
            }
            TopAppsCard(kind: .cpu, model: model, tint: Panel.cpu.tint)
        }
    }

    @ViewBuilder
    private func coreGroup(_ title: String?, _ cores: [CoreLoad], _ color: Color) -> some View {
        if !cores.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                if let title { Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(color) }
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(cores.enumerated()), id: \.offset) { i, c in
                        VStack(spacing: 4) {
                            Text("\(Fmt.pct(c.percent))").font(.system(size: 11, weight: .medium).monospacedDigit())
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color.opacity(0.15))
                                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color)
                                    .frame(height: max(3, 64 * c.percent / 100))
                            }
                            .frame(width: 26, height: 64)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L("Core %d: %d%%", i + 1, Fmt.pct(c.percent)))
                    }
                }
            }
        }
    }
}

// MARK: - GPU

struct GPUPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        if let g = model.snapshot?.gpu {
          VStack(alignment: .leading, spacing: 16) {
            Card {
                HStack(alignment: .top, spacing: 24) {
                    Ring(value: g, tint: Panel.gpu.tint, size: 132)
                    VStack(alignment: .leading, spacing: 10) {
                        CardTitle(text: L("Load, last minutes"), symbol: "waveform.path.ecg", tint: Panel.gpu.tint)
                        LiveChart(lines: [ChartLine(id: "gpu", name: "GPU", values: model.series.gpu, color: Panel.gpu.tint)],
                                  yMax: 100, height: 130, format: { Fmt.percent($0) })
                    }
                }
            }
            GPUAppsCard()
          }
        } else {
            EmptyCard(symbol: "cube", text: L("This Mac does not report GPU load."))
        }
    }
}

// MARK: - Memória

struct MemoryPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        let s = model.snapshot
        VStack(alignment: .leading, spacing: 16) {
            Card {
                HStack(alignment: .top, spacing: 24) {
                    VStack(spacing: 8) {
                        Ring(value: s?.pressure?.percent ?? 0, tint: Panel.memory.tint, size: 132, caption: L("pressure"))
                        Label(levelName(s?.pressure?.level), systemImage: levelSymbol(s?.pressure?.level))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(levelColor(s?.pressure?.percent ?? 0, tint: .green))
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        if let s {
                            BigStat(label: L("In use"), value: "\(Fmt.gb(s.ramUsed)) GB \(L("of")) \(Fmt.gb(s.ramTotal)) GB")
                        }
                        LiveChart(lines: [ChartLine(id: "p", name: L("Pressure"), values: model.series.pressure,
                                                    color: Panel.memory.tint)],
                                  yMax: 100, height: 110, format: { Fmt.percent($0) })
                    }
                }
            }
            if let m = model.memory, let total = s?.ramTotal, total > 0 {
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        CardTitle(text: L("Composition"), symbol: "chart.pie.fill", tint: Panel.memory.tint)
                        let parts: [(String, UInt64, Color)] = [
                            (L("Apps"), m.app, Panel.memory.tint), (L("Wired"), m.wired, .red),
                            (L("Compressed"), m.compressed, .purple), (L("Cached files"), m.cached, .blue),
                            (L("Free"), m.free, .gray)]
                        SegmentedBar(parts: parts.map { .init(fraction: Double($0.1) / Double(total), color: $0.2) })
                        ForEach(parts, id: \.0) { LegendRow(color: $0.2, label: $0.0, value: Fmt.size($0.1)) }
                        if m.swapUsed > 0 { LegendRow(color: .secondary, label: L("Swap used"), value: Fmt.size(m.swapUsed)) }
                    }
                }
            }
            TopAppsCard(kind: .memory, model: model, tint: Panel.memory.tint)
        }
    }

    private func levelSymbol(_ l: MemoryPressure.Level?) -> String {
        switch l { case .warning: "exclamationmark.triangle.fill"; case .critical: "xmark.octagon.fill"; default: "checkmark.circle.fill" }
    }
}

// MARK: - Rede

struct NetworkPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        let s = model.snapshot
        VStack(alignment: .leading, spacing: 16) {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 32) {
                        let down = s?.netDown ?? 0, up = s?.netUp ?? 0, peak = model.series.down.max() ?? 0
                        BigStat(label: "↓ " + L("Download"), value: down < 50 ? "–" : Fmt.speed(down), size: 30, muted: down < 50)
                        BigStat(label: "↑ " + L("Upload"), value: up < 50 ? "–" : Fmt.speed(up), size: 30, muted: up < 50)
                        BigStat(label: L("Peak download"), value: peak < 50 ? "–" : Fmt.speed(peak), size: 18, muted: peak < 50)
                    }
                    LiveChart(lines: [ChartLine(id: "d", name: "↓", values: model.series.down, color: Panel.network.tint),
                                      ChartLine(id: "u", name: "↑", values: model.series.up, color: .orange)],
                              height: 150, format: { Fmt.speed($0) })
                }
            }
            if !model.addresses.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        CardTitle(text: L("Local addresses"), symbol: "number", tint: Panel.network.tint)
                        ForEach(model.addresses, id: \.interface) { a in
                            LegendRow(color: Panel.network.tint, label: a.name, value: a.ipv4 ?? a.ipv6 ?? "–")
                        }
                    }
                }
            }
            WiFiCard()
            PingCard()
            InterfacesCard()
            ConnectionsCard()
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    CardTitle(text: L("Top apps by network"), symbol: "square.grid.2x2.fill", tint: Panel.network.tint)
                    let rows = model.traffic.filter { $0.total >= 100 }.sorted { $0.total > $1.total }.prefix(8)
                    if rows.isEmpty {
                        Text(model.traffic.isEmpty ? L("Measuring…") : L("No app using the network"))
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(rows), id: \.name) { a in
                            AppRow(name: a.name, bundlePath: a.bundlePath, value: "↓ \(Fmt.speed(a.down))  ↑ \(Fmt.speed(a.up))",
                                   fraction: a.total / (rows.first?.total ?? 1), tint: Panel.network.tint)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Disco

struct DiskPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        let s = model.snapshot
        VStack(alignment: .leading, spacing: 16) {
            if let d = model.disk {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        CardTitle(text: L("Space"), symbol: "internaldrive.fill", tint: Panel.disk.tint)
                        let used = d.total - min(d.free, d.total)
                        HStack(alignment: .firstTextBaseline) {
                            BigStat(label: L("Free"), value: "\(Fmt.gb(d.free)) GB", size: 30)
                            Spacer()
                            Text(L("%@ GB used of %@ GB", Fmt.gb(used), Fmt.gb(d.total)))
                                .font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                        SegmentedBar(parts: [.init(fraction: Double(used) / Double(d.total), color: Panel.disk.tint)])
                        Text(L("“Free” counts what macOS can reclaim, the same number Finder shows."))
                            .font(.system(size: 11)).foregroundStyle(.tertiary)
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 32) {
                        let read = s?.diskRead ?? 0, write = s?.diskWrite ?? 0
                        BigStat(label: L("Read"), value: read < 50 ? "–" : Fmt.speed(read), size: 26, muted: read < 50)
                        BigStat(label: L("Write"), value: write < 50 ? "–" : Fmt.speed(write), size: 26, muted: write < 50)
                    }
                    LiveChart(lines: [ChartLine(id: "r", name: L("Read"), values: model.series.diskRead, color: Panel.disk.tint),
                                      ChartLine(id: "w", name: L("Write"), values: model.series.diskWrite, color: .orange)],
                              height: 130, format: { Fmt.speed($0) })
                }
            }
            VolumesCard()
            TopAppsCard(kind: .disk, model: model, tint: Panel.disk.tint)
        }
    }
}

// MARK: - Bateria

struct BatteryPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        if let b = model.battery {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    HStack(spacing: 28) {
                        Ring(value: Double(b.percent), tint: Panel.battery.tint, size: 132, centerText: "\(b.percent)%", warns: false)
                        VStack(alignment: .leading, spacing: 12) {
                            Text(batteryState(b)).font(.system(size: 17, weight: .semibold))
                            if let w = b.watts, b.isCharging || !b.onACPower {
                                BigStat(label: b.isCharging ? L("Charging power") : L("Power draw"), value: Fmt.watts(w), size: 22)
                            }
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        CardTitle(text: L("Health"), symbol: "heart.fill", tint: Panel.battery.tint)
                        HStack(spacing: 32) {
                            if let h = b.health { BigStat(label: L("Maximum capacity"), value: "\(h)%", size: 26) }
                            if let c = b.cycles { BigStat(label: L("Charge cycles"), value: "\(c)", size: 26) }
                        }
                        if let h = b.health { MeterBar(fraction: Double(h) / 100, tint: Panel.battery.tint) }
                    }
                }
                PowerCard()
                TopAppsCard(kind: .energy, model: model, tint: Panel.battery.tint)
            }
        } else {
            EmptyCard(symbol: "battery.0", text: L("This Mac has no battery."))
        }
    }
}

// MARK: - Temperaturas

struct SensorsPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        if let t = model.temps, t.chip != nil || t.ssd != nil || t.battery != nil {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 14) {
                        CardTitle(text: L("Now"), symbol: "thermometer.medium", tint: Panel.sensors.tint)
                        if let v = t.chip { row(L("Chip"), v, sub: t.chipMax.map { L("hottest %@", Fmt.degrees($0)) }) }
                        if let v = t.ssd { row("SSD", v, sub: nil) }
                        if let v = t.battery { row(L("Battery"), v, sub: nil) }
                    }
                }
                if model.series.chipTemp.count > 1 {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            CardTitle(text: L("Chip, last minutes"), symbol: "waveform.path.ecg", tint: Panel.sensors.tint)
                            LiveChart(lines: [ChartLine(id: "t", name: L("Chip"), values: model.series.chipTemp, color: Panel.sensors.tint)],
                                      yMax: 110, height: 120, format: { Fmt.degrees($0) })
                        }
                    }
                }
                Text(L("Read-only. macOS starts slowing the chip down near 100 °C."))
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        } else {
            EmptyCard(symbol: "thermometer.slash", text: L("This Mac does not expose temperature sensors."))
        }
    }

    private func row(_ name: String, _ value: Double, sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).font(.system(size: 13, weight: .medium))
                if let sub { Text(sub).font(.system(size: 12)).foregroundStyle(.secondary) }
                Spacer()
                Text(Fmt.degrees(value)).font(.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit())
            }
            MeterBar(fraction: value / 110, tint: levelColor(value / 110 * 100 + 10, tint: Panel.sensors.tint))
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Bluetooth

struct BluetoothPanel: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        if model.bluetooth.isEmpty {
            EmptyCard(symbol: "wave.3.right", text: L("No connected device reports its battery."))
        } else {
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(model.bluetooth, id: \.name) { d in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: d.isCharging == true ? "bolt.fill" : "dot.radiowaves.left.and.right")
                                    .foregroundStyle(Panel.bluetooth.tint)
                                Text(d.name).font(.system(size: 13, weight: .medium))
                                Spacer()
                                Text(BluetoothReader.formatPercent(d.percent))
                                    .font(.system(size: 17, weight: .semibold, design: .rounded).monospacedDigit())
                            }
                            MeterBar(fraction: Double(d.percent) / 100, tint: d.percent < 20 ? .red : Panel.bluetooth.tint)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}
