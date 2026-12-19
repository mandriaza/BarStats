import SwiftUI

/// Painéis da janela do BarStats, na ordem da barra lateral.
enum Panel: String, CaseIterable, Identifiable {
    case overview, cpu, gpu, memory, network, disk, battery, sensors, apps, history, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: L("Overview")
        case .cpu: "CPU"
        case .gpu: "GPU"
        case .memory: L("Memory")
        case .network: L("Network")
        case .disk: L("Disk")
        case .battery: L("Battery")
        case .sensors: L("Temperatures")
        case .apps: L("Apps")
        case .history: L("History")
        case .settings: L("Settings")
        }
    }

    var subtitle: String {
        switch self {
        case .overview: L("Everything at a glance")
        case .cpu: L("Processor load, per core")
        case .gpu: L("Graphics processor load")
        case .memory: L("Memory pressure and usage")
        case .network: L("Download and upload speed")
        case .disk: L("Activity and free space")
        case .battery: L("Charge, health and cycles")
        case .sensors: L("Chip, SSD and battery")
        case .apps: L("Apps using the most resources")
        case .history: L("Last 7 days")
        case .settings: L("BarStats options")
        }
    }

    /// Símbolo cheio, branco sobre o quadrado colorido.
    var symbol: String {
        switch self {
        case .overview: "gauge.with.dots.needle.67percent"
        case .cpu: "cpu.fill"
        case .gpu: "cube.fill"
        case .memory: "memorychip.fill"
        case .network: "network"
        case .disk: "internaldrive.fill"
        case .battery: "battery.100percent"
        case .sensors: "thermometer.medium"
        case .apps: "square.grid.2x2.fill"
        case .history: "chart.xyaxis.line"
        case .settings: "gearshape.fill"
        }
    }

    /// Cor própria do painel: ícone e brilho do fundo.
    var tint: Color {
        switch self {
        case .overview: Color(red: 0.30, green: 0.58, blue: 0.98)
        case .cpu: Color(red: 0.20, green: 0.75, blue: 0.62)
        case .gpu: Color(red: 0.62, green: 0.45, blue: 0.95)
        case .memory: Color(red: 0.96, green: 0.62, blue: 0.27)
        case .network: Color(red: 0.25, green: 0.70, blue: 0.95)
        case .disk: Color(red: 0.45, green: 0.50, blue: 0.98)
        case .battery: Color(red: 0.30, green: 0.78, blue: 0.40)
        case .sensors: Color(red: 0.95, green: 0.40, blue: 0.35)
        case .apps: Color(red: 0.93, green: 0.36, blue: 0.55)
        case .history: Color(red: 0.20, green: 0.68, blue: 0.80)
        case .settings: Color(red: 0.50, green: 0.54, blue: 0.62)
        }
    }

    /// Grupos da barra lateral (Ajustes fica no rodapé).
    static let groups: [(title: String, panels: [Panel])] = [
        ("", [.overview]),
        (L("Hardware"), [.cpu, .gpu, .memory, .network, .disk, .battery, .sensors]),
        (L("Activity"), [.apps, .history]),
    ]
}

/// Estado ao vivo da janela. Só recebe leituras com a janela aberta: fechada, não custa nada.
@MainActor
final class LiveModel: ObservableObject {
    @Published var selection: Panel? = .overview
    /// Valor curto de cada painel para o cabeçalho ("23%", "↓ 1,2 MB/s  ↑ 86 KB/s").
    @Published private(set) var headlines: [Panel: String] = [:]
    @Published private(set) var snapshot: SystemSnapshot?

    func update(_ snapshot: SystemSnapshot, headlines: [Panel: String]) {
        self.snapshot = snapshot
        if headlines != self.headlines { self.headlines = headlines }
    }
}
