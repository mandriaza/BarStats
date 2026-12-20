import SwiftUI

struct AppDetailTarget: Identifiable {
    let name: String
    let path: String?
    var id: String { AppSeries.key(name, path) }
}

/// Detalhe de um app (T1): gráficos ao vivo de CPU, memória, disco, energia e rede, e o que o app
/// tem aberto agora (processos, threads, arquivos, portas e conexões). A leitura dos processos
/// roda só enquanto esta folha está aberta, a cada 3 s.
struct AppDetailView: View {
    let target: AppDetailTarget
    @ObservedObject var model: LiveModel
    @Environment(\.dismiss) private var dismiss
    @State private var inspection = AppInspection()
    @State private var loaded = false

    private var series: AppSeries { model.appSeries[target.id] ?? AppSeries() }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: AppIcons.icon(for: target.path)).resizable().frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(target.name).font(.system(size: 18, weight: .semibold))
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button(L("Done")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    charts
                    processesCard
                    socketsCard
                }
                .padding(20)
            }
        }
        .frame(width: 720, height: 640)
        .onExitCommand { dismiss() }
        .task(id: target.id) {
            while !Task.isCancelled {
                let t = target
                let got = await Task.detached(priority: .utility) {
                    ProcessInspector.inspect(name: t.name, bundlePath: t.path)
                }.value
                inspection = got
                loaded = true
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private var subtitle: String {
        guard loaded else { return L("Reading…") }
        var parts = [String(format: L("%d processes"), inspection.processes.count),
                     String(format: L("%d threads"), inspection.threads),
                     String(format: L("%d open files"), inspection.openFiles)]
        if let s = inspection.started {
            parts.append(L("running since") + " " + s.formatted(date: .abbreviated, time: .shortened))
        }
        return parts.joined(separator: " · ")
    }

    private var charts: some View {
        let s = series
        return VStack(spacing: 12) {
            chartCard("CPU", s.cpu, Panel.cpu.tint, { "\(Int($0.rounded()))%" })
            chartCard(L("Memory"), s.memory, Panel.memory.tint, { Fmt.size(UInt64(max($0, 0))) })
            chartCard(L("Disk"), s.disk, Panel.disk.tint, { Fmt.speed($0) })
            chartCard(L("Energy"), s.energy, Panel.battery.tint, { Fmt.watts($0) })
            if !s.down.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        CardTitle(text: L("Network"))
                        LiveChart(lines: [ChartLine(id: "d", name: "↓", values: s.down, color: Panel.network.tint),
                                          ChartLine(id: "u", name: "↑", values: s.up, color: Panel.network.tint.opacity(0.5))],
                                  height: 90, format: { Fmt.speed($0) })
                    }
                }
            }
        }
    }

    private func chartCard(_ title: String, _ values: [Double], _ color: Color, _ format: @escaping (Double) -> String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    CardTitle(text: title)
                    Spacer()
                    Text(values.last.map(format) ?? "—").font(.system(size: 13, weight: .semibold).monospacedDigit())
                }
                LiveChart(lines: [ChartLine(id: title, name: "", values: values, color: color)], height: 90, format: format)
            }
        }
    }

    private var processesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                CardTitle(text: L("Processes"))
                if inspection.processes.isEmpty {
                    Text(loaded ? L("No readable process") : L("Reading…")).foregroundStyle(.secondary).font(.system(size: 12))
                }
                ForEach(inspection.processes.prefix(60)) { p in
                    HStack {
                        Text("\(p.pid)").monospacedDigit().foregroundStyle(.secondary).frame(width: 60, alignment: .leading)
                        Text(p.name).lineLimit(1)
                        Spacer()
                        Text(String(format: L("parent %d"), p.parent)).foregroundStyle(.secondary).monospacedDigit()
                        Text(String(format: L("%d thr"), p.threads)).monospacedDigit().frame(width: 70, alignment: .trailing)
                        Text(String(format: L("%d files"), p.openFiles)).monospacedDigit().frame(width: 80, alignment: .trailing)
                    }
                    .font(.system(size: 12))
                }
                if inspection.processes.count > 60 {
                    Text(String(format: L("and %d more"), inspection.processes.count - 60))
                        .font(.system(size: 11)).foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var socketsCard: some View {
        let list = inspection.sockets.sorted { ($0.state == "Established" ? 0 : 1, $0.local) < ($1.state == "Established" ? 0 : 1, $1.local) }
        return Card {
            VStack(alignment: .leading, spacing: 6) {
                CardTitle(text: L("Ports and connections"))
                if list.isEmpty {
                    Text(loaded ? L("No open ports or connections") : L("Reading…")).foregroundStyle(.secondary).font(.system(size: 12))
                }
                ForEach(list.prefix(80)) { sk in
                    HStack {
                        Text(sk.proto).frame(width: 40, alignment: .leading).foregroundStyle(.secondary)
                        Text(sk.local).lineLimit(1).monospacedDigit()
                        if !sk.remote.isEmpty { Text("→ " + sk.remote).lineLimit(1).monospacedDigit() }
                        Spacer()
                        Text(sk.state).foregroundStyle(sk.state == "Established" ? Color.green : .secondary)
                    }
                    .font(.system(size: 12))
                }
                if list.count > 80 {
                    Text(String(format: L("and %d more"), list.count - 80)).font(.system(size: 11)).foregroundStyle(.tertiary)
                }
            }
        }
    }
}
