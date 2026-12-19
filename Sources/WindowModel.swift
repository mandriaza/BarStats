import SwiftUI

/// Painéis da janela do BarStats, na ordem da barra lateral.
enum Panel: String, CaseIterable, Identifiable {
    case overview, cpu, gpu, memory, network, disk, battery, sensors, bluetooth, system, apps, history, settings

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
        case .bluetooth: "Bluetooth"
        case .system: L("System")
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
        case .bluetooth: L("Connected devices and their battery")
        case .system: L("This Mac, state and displays")
        case .apps: L("Apps using the most resources")
        case .history: L("Last 30 days")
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
        case .bluetooth: "wave.3.right"
        case .system: "laptopcomputer"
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
        case .bluetooth: Color(red: 0.22, green: 0.52, blue: 0.96)
        case .system: Color(red: 0.55, green: 0.60, blue: 0.70)
        case .apps: Color(red: 0.93, green: 0.36, blue: 0.55)
        case .history: Color(red: 0.20, green: 0.68, blue: 0.80)
        case .settings: Color(red: 0.50, green: 0.54, blue: 0.62)
        }
    }

    /// Grupos da barra lateral (Ajustes fica no rodapé).
    static let groups: [(title: String, panels: [Panel])] = [
        ("", [.overview]),
        (L("Hardware"), [.cpu, .gpu, .memory, .network, .disk, .battery, .sensors, .bluetooth, .system]),
        (L("Activity"), [.apps, .history]),
    ]
}

/// Séries ao vivo (últimos minutos) que alimentam os gráficos dos painéis. Só crescem com a janela aberta.
struct LiveSeries {
    static let capacity = 150
    var cpu: [Double] = []
    var gpu: [Double] = []
    var pressure: [Double] = []
    var ram: [Double] = []
    var down: [Double] = []
    var up: [Double] = []
    var diskRead: [Double] = []
    var diskWrite: [Double] = []
    var chipTemp: [Double] = []

    mutating func append(_ s: SystemSnapshot, chip: Double?) {
        func push(_ a: inout [Double], _ v: Double) {
            a.append(v)
            if a.count > Self.capacity { a.removeFirst(a.count - Self.capacity) }
        }
        push(&cpu, s.cpu)
        if let g = s.gpu { push(&gpu, g) }
        push(&pressure, s.pressure?.percent ?? 0)
        push(&ram, Double(s.ramUsed))
        push(&down, s.netDown)
        push(&up, s.netUp)
        push(&diskRead, s.diskRead)
        push(&diskWrite, s.diskWrite)
        if let chip { push(&chipTemp, chip) }
    }
}

/// Séries ao vivo de um app (últimos minutos), para o detalhe do app.
struct AppSeries {
    var cpu: [Double] = []
    var memory: [Double] = []
    var disk: [Double] = []
    var energy: [Double] = []
    var down: [Double] = []
    var up: [Double] = []
    var lastSeen = 0

    static func key(_ name: String, _ path: String?) -> String { name + (path ?? "") }

    static func push(_ a: inout [Double], _ v: Double) {
        a.append(v)
        if a.count > LiveSeries.capacity { a.removeFirst(a.count - LiveSeries.capacity) }
    }
}

/// Ações da janela que dependem do app (ajustes com efeito na barra, limpar histórico…).
@MainActor
final class SettingsBridge: ObservableObject {
    enum Event {
        case bar, interval, temperature, history, appsPerList
    }

    let settings: Settings
    /// Chamado depois de gravar uma opção; o app refaz a barra, o timer etc.
    var onEvent: (Event) -> Void = { _ in }
    var setCPUAlert: (Int) -> Void = { _ in }
    var setDiskAlert: (Int) -> Void = { _ in }   // índice em diskAlertOptions + 1; 0 = desligado
    var setTempAlert: (Int) -> Void = { _ in }
    var setCriticalAlert: (Bool) -> Void = { _ in }
    var sendTest: () -> Void = {}
    var clearHistory: () -> Void = {}

    init(settings: Settings) { self.settings = settings }

    func refresh() { objectWillChange.send() }

    /// Binding para uma opção do `Settings`: grava, avisa o app e atualiza a tela.
    func binding<T>(_ path: ReferenceWritableKeyPath<Settings, T>, _ event: Event? = nil) -> Binding<T> {
        Binding(get: { self.settings[keyPath: path] },
                set: { value in
                    self.settings[keyPath: path] = value
                    if let event { self.onEvent(event) }
                    self.objectWillChange.send()
                })
    }
}

/// Estado ao vivo da janela. Só recebe leituras com a janela aberta: fechada, não custa nada.
@MainActor
final class LiveModel: ObservableObject {
    @Published var selection: Panel? = .overview
    /// Valor curto de cada painel para o cabeçalho ("23%", "↓ 1,2 MB/s  ↑ 86 KB/s").
    @Published private(set) var headlines: [Panel: String] = [:]
    @Published private(set) var snapshot: SystemSnapshot?
    @Published private(set) var series = LiveSeries()
    @Published private(set) var battery: BatteryInfo?
    @Published private(set) var temps: Temperatures?
    @Published private(set) var bluetooth: [BluetoothDevice] = []
    @Published private(set) var addresses: [LocalAddress] = []
    @Published private(set) var memory: MemoryComposition?
    @Published private(set) var disk: (free: UInt64, total: UInt64)?
    @Published private(set) var apps: [AppUsage] = []
    @Published private(set) var traffic: [AppTraffic] = []
    /// Falso na primeira leitura de apps (a CPU é a diferença entre duas leituras).
    @Published private(set) var appsReady = false
    @Published private(set) var appSeries: [String: AppSeries] = [:]
    private var appTick = 0
    @Published var historyRevision = 0

    /// Histórico gravado (nil com o histórico desligado); a janela só lê.
    var history: (@MainActor () -> HistoryStore?) = { nil }
    var appHistory: (@MainActor () -> AppHistoryStore?) = { nil }
    let bridge: SettingsBridge
    /// O que o painel atual precisa medir além do básico.
    var wantsApps: Bool { [.apps, .cpu, .memory, .disk, .battery, .network, .overview].contains(selection ?? .overview) }
    var wantsTraffic: Bool { [.apps, .network].contains(selection ?? .overview) }

    init(settings: Settings) { bridge = SettingsBridge(settings: settings) }

    func update(_ snapshot: SystemSnapshot, headlines: [Panel: String]) {
        self.snapshot = snapshot
        series.append(snapshot, chip: temps?.chip)
        if headlines != self.headlines { self.headlines = headlines }
    }

    func setExtras(battery: BatteryInfo?, temps: Temperatures?, disk: (free: UInt64, total: UInt64)?,
                   memory: MemoryComposition?) {
        self.battery = battery
        self.temps = temps
        self.disk = disk
        self.memory = memory
    }

    func setSlow(bluetooth: [BluetoothDevice], addresses: [LocalAddress]) {
        self.bluetooth = bluetooth
        self.addresses = addresses
    }

    func setApps(_ apps: [AppUsage], ready: Bool) {
        self.apps = apps
        appsReady = ready
        appTick += 1
        var all = appSeries
        for a in apps {
            var x = all[AppSeries.key(a.name, a.bundlePath)] ?? AppSeries()
            AppSeries.push(&x.cpu, a.cpu); AppSeries.push(&x.memory, Double(a.memory))
            AppSeries.push(&x.disk, a.disk); AppSeries.push(&x.energy, a.watts)
            x.lastSeen = appTick
            all[AppSeries.key(a.name, a.bundlePath)] = x
        }
        all = all.filter { appTick - $0.value.lastSeen < 60 } // apps que sumiram saem depois de ~2 min
        appSeries = all
    }

    func setTraffic(_ traffic: [AppTraffic]) {
        self.traffic = traffic
        for t in traffic {
            let k = AppSeries.key(t.name, t.bundlePath)
            guard var x = appSeries[k] else { continue }
            AppSeries.push(&x.down, t.down); AppSeries.push(&x.up, t.up)
            appSeries[k] = x
        }
    }
}
