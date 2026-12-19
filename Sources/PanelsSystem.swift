import CoreLocation
import SwiftUI

// Painel Sistema e cartões novos da fase Telemetria total (Wi-Fi, interfaces, volumes, energia).

/// Repete uma leitura em segundo plano enquanto o cartão está na tela.
private struct Polled<T: Sendable>: ViewModifier {
    let every: Double
    let read: @Sendable () async -> T
    @Binding var value: T

    func body(content: Content) -> some View {
        content.task {
            while !Task.isCancelled {
                value = await read()
                try? await Task.sleep(for: .seconds(every))
            }
        }
    }
}

private extension View {
    func polled<T: Sendable>(every: Double, into value: Binding<T>, _ read: @escaping @Sendable () async -> T) -> some View {
        modifier(Polled(every: every, read: read, value: value))
    }
}

private func uptimeText(_ boot: Date?) -> String {
    guard let boot else { return "–" }
    let s = Int(Date().timeIntervalSince(boot))
    let d = s / 86400, h = s % 86400 / 3600, m = s % 3600 / 60
    return d > 0 ? L("%dd %dh %dmin", d, h, m) : (h > 0 ? L("%dh %dmin", h, m) : L("%dmin", m))
}

// MARK: - Sistema

struct SystemPanel: View {
    @ObservedObject var model: LiveModel
    @State private var facts = SystemFacts()
    @State private var power: PowerFacts?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    CardTitle(text: L("This Mac"), symbol: "laptopcomputer", tint: Panel.system.tint)
                    LegendRow(color: Panel.system.tint, label: L("Model"), value: facts.model)
                    LegendRow(color: Panel.system.tint, label: L("Chip"), value: facts.chip)
                    LegendRow(color: Panel.system.tint, label: L("Cores"),
                              value: L("%d performance + %d efficiency", facts.coresPerformance, facts.coresEfficiency))
                    LegendRow(color: Panel.system.tint, label: L("Memory"), value: Fmt.size(facts.ram))
                    LegendRow(color: Panel.system.tint, label: "macOS", value: facts.os)
                    LegendRow(color: Panel.system.tint, label: L("Kernel"), value: "Darwin " + facts.kernel)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    CardTitle(text: L("State"), symbol: "waveform.path.ecg", tint: Panel.system.tint)
                    HStack(spacing: 32) {
                        BigStat(label: L("Thermal pressure"), value: facts.thermal, size: 22)
                        BigStat(label: L("On for"), value: uptimeText(facts.boot), size: 22)
                        BigStat(label: L("Processes"), value: "\(facts.processes)", size: 22)
                    }
                    if let b = facts.boot {
                        Text(L("Last restart") + ": " + b.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    if facts.lowPower {
                        Label(L("Low Power Mode is on"), systemImage: "bolt.badge.minus").font(.system(size: 12)).foregroundStyle(.orange)
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    CardTitle(text: L("Memory details"), symbol: "memorychip.fill", tint: Panel.memory.tint)
                    LegendRow(color: Panel.memory.tint, label: L("Compressed"), value: Fmt.size(facts.compressed))
                    LegendRow(color: Panel.memory.tint, label: L("Swap used"),
                              value: facts.swapTotal == 0 ? L("Not in use") : "\(Fmt.size(facts.swapUsed)) / \(Fmt.size(facts.swapTotal))")
                }
            }
            if !facts.displays.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        CardTitle(text: L("Displays"), symbol: "display", tint: Panel.system.tint)
                        ForEach(facts.displays) { d in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(d.name + (d.isMain ? " · " + L("main") : "")).font(.system(size: 13, weight: .medium))
                                Text("\(d.pixels) px · \(d.points) pt · \(d.scale)× · \(d.hertz) Hz")
                                    .font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .polled(every: 5, into: $facts) { await MainActor.run { SystemFactsReader.read() } }
    }
}

// MARK: - Rede: Wi-Fi e interfaces

struct WiFiCard: View {
    @State private var wifi: WiFiInfo?
    @StateObject private var location = LocationAsker()

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(text: "Wi-Fi", symbol: "wifi", tint: Panel.network.tint)
                if let w = wifi {
                    HStack(spacing: 32) {
                        BigStat(label: L("Network"), value: w.ssid ?? "–", size: 20)
                        BigStat(label: L("Signal"), value: "\(w.rssi) dBm", size: 20)
                        BigStat(label: L("Speed"), value: "\(Int(w.txRate)) Mb/s", size: 20)
                    }
                    MeterBar(fraction: min(max(Double(w.rssi + 100) / 60, 0), 1), tint: signalColor(w.rssi))
                    LegendRow(color: Panel.network.tint, label: L("Noise"), value: "\(w.noise) dBm  (SNR \(w.snr) dB)")
                    LegendRow(color: Panel.network.tint, label: L("Channel"),
                              value: [w.channel > 0 ? "\(w.channel)" : "", w.band, w.width].filter { !$0.isEmpty }.joined(separator: " · "))
                    LegendRow(color: Panel.network.tint, label: L("Standard"), value: w.phy)
                    LegendRow(color: Panel.network.tint, label: L("Security"), value: w.security)
                    if w.ssid == nil {
                        HStack {
                            Text(L("The network name needs the Location Services permission."))
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                            Spacer()
                            if location.status == .notDetermined {
                                Button(L("Allow")) { location.ask() }
                            } else {
                                Button(L("Open Settings")) {
                                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
                                }
                            }
                        }
                    }
                } else {
                    Text(L("Wi-Fi is off or not connected.")).font(.system(size: 13)).foregroundStyle(.secondary)
                }
            }
        }
        .polled(every: 3, into: $wifi) { WiFiReader.read() }
    }

    private func signalColor(_ rssi: Int) -> Color { rssi >= -60 ? .green : (rssi >= -72 ? .orange : .red) }
}

struct InterfacesCard: View {
    @State private var items: [InterfaceInfo] = []

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                CardTitle(text: L("Interfaces"), symbol: "point.3.connected.trianglepath.dotted", tint: Panel.network.tint)
                ForEach(items) { i in
                    HStack {
                        Circle().fill(i.isUp ? Color.green : Color.secondary.opacity(0.5)).frame(width: 7, height: 7)
                        Text(i.kind).font(.system(size: 13, weight: .medium))
                        Text(i.name).font(.system(size: 12)).foregroundStyle(.secondary)
                        Text(i.address).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary)
                        Spacer()
                        Text("↓ \(Fmt.size(i.bytesIn))  ↑ \(Fmt.size(i.bytesOut))").font(.system(size: 12).monospacedDigit())
                    }
                }
                Text(L("Totals since the Mac started.")).font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        }
        .polled(every: 5, into: $items) { InterfaceReader.read() }
    }
}

// MARK: - Disco: volumes e saúde

struct VolumesCard: View {
    @State private var volumes: [VolumeInfo] = []
    @State private var health: [DiskHealth] = []

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(text: L("Volumes"), symbol: "externaldrive.fill", tint: Panel.disk.tint)
                ForEach(volumes) { v in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(v.name).font(.system(size: 13, weight: .medium))
                            Text(v.format + (v.isInternal ? "" : " · " + L("external"))).font(.system(size: 11)).foregroundStyle(.secondary)
                            Spacer()
                            Text(L("%@ free of %@", Fmt.size(v.free), Fmt.size(v.total))).font(.system(size: 12).monospacedDigit())
                        }
                        MeterBar(fraction: v.total > 0 ? Double(v.used) / Double(v.total) : 0, tint: Panel.disk.tint, height: 5)
                    }
                }
                if !health.isEmpty {
                    Divider().opacity(0.5)
                    CardTitle(text: L("Disk health (SMART)"), symbol: "stethoscope", tint: Panel.disk.tint)
                    ForEach(health, id: \.device) { h in
                        HStack {
                            Text(h.device).font(.system(size: 13, weight: .medium))
                            Text([h.solidState ? "SSD" : "HDD", h.protocolName].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                            Spacer()
                            Text(h.smart == "Verified" ? L("Verified") : h.smart)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(h.smart == "Verified" ? Color.green : (h.smart == "Failing" ? .red : .secondary))
                        }
                    }
                }
            }
        }
        .polled(every: 10, into: $volumes) { VolumeReader.read() }
        .task { health = await Task.detached(priority: .utility) { DiskHealthReader.read() }.value }
    }
}

// MARK: - Bateria: energia

struct PowerCard: View {
    @State private var p: PowerFacts?

    var body: some View {
        if let p {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    CardTitle(text: L("Power details"), symbol: "bolt.fill", tint: Panel.battery.tint)
                    if let w = p.adapterWatts { LegendRow(color: Panel.battery.tint, label: L("Charger"), value: "\(w) W" + (p.adapterName.map { " · \($0)" } ?? "")) }
                    if let v = p.voltage { LegendRow(color: Panel.battery.tint, label: L("Voltage"), value: String(format: "%.2f V", v)) }
                    if let a = p.amperage { LegendRow(color: Panel.battery.tint, label: L("Current"), value: String(format: "%.2f A", a)) }
                    if let w = p.systemWatts { LegendRow(color: Panel.battery.tint, label: L("Battery flow"), value: String(format: "%+.1f W", w)) }
                    if let t = p.batteryTemp { LegendRow(color: Panel.battery.tint, label: L("Battery temperature"), value: Fmt.degrees(t)) }
                    if let d = p.designCapacity, let m = p.maxCapacity {
                        LegendRow(color: Panel.battery.tint, label: L("Capacity (design / current max)"), value: "\(d) / \(m) mAh")
                    }
                }
            }
            .polled(every: 3, into: .constant(p)) { PowerReader.read() }
        } else {
            Color.clear.frame(height: 0).polled(every: 3, into: $p) { PowerReader.read() }
        }
    }
}
