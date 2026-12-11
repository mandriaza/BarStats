import Foundation

/// Modo de linha de comando `BarStats --json [--apps]`: imprime as métricas de uma leitura em JSON
/// (chaves ordenadas, valores ausentes como null) e sai, sem janela nem item na barra de menus.
struct CLIReport: Encodable {
    struct Core: Encodable {
        let percent: Double
        let performance: Bool?
        enum CodingKeys: String, CodingKey { case percent, performance }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(percent, forKey: .percent)
            try c.encode(performance, forKey: .performance)
        }
    }
    struct Pressure: Encodable {
        let percent: Double
        let level: String
    }
    struct Rate: Encodable {
        let down: Double
        let up: Double
    }
    struct Disk: Encodable {
        let read: Double
        let write: Double
        let freeBytes: Int64?
        let totalBytes: Int64?
        enum CodingKeys: String, CodingKey { case read, write, freeBytes, totalBytes }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(read, forKey: .read)
            try c.encode(write, forKey: .write)
            try c.encode(freeBytes, forKey: .freeBytes)
            try c.encode(totalBytes, forKey: .totalBytes)
        }
    }
    struct Ram: Encodable {
        let usedBytes: UInt64
        let totalBytes: UInt64
    }
    struct Battery: Encodable {
        let percent: Int
        let charging: Bool
        let onACPower: Bool
        let secondsRemaining: Int?
        let health: Int?
        let cycles: Int?
        let watts: Double?
        enum CodingKeys: String, CodingKey { case percent, charging, onACPower, secondsRemaining, health, cycles, watts }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(percent, forKey: .percent)
            try c.encode(charging, forKey: .charging)
            try c.encode(onACPower, forKey: .onACPower)
            try c.encode(secondsRemaining, forKey: .secondsRemaining)
            try c.encode(health, forKey: .health)
            try c.encode(cycles, forKey: .cycles)
            try c.encode(watts, forKey: .watts)
        }
    }
    struct Temps: Encodable {
        let chip: Double?
        let chipMax: Double?
        let ssd: Double?
        let battery: Double?
        enum CodingKeys: String, CodingKey { case chip, chipMax, ssd, battery }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(chip, forKey: .chip)
            try c.encode(chipMax, forKey: .chipMax)
            try c.encode(ssd, forKey: .ssd)
            try c.encode(battery, forKey: .battery)
        }
    }
    struct Apps: Encodable {
        struct Cpu: Encodable { let name: String; let percent: Double }
        struct Memory: Encodable { let name: String; let bytes: UInt64 }
        struct Network: Encodable { let name: String; let down: Double; let up: Double }
        struct DiskIO: Encodable { let name: String; let read: Double; let write: Double }
        struct Energy: Encodable { let name: String; let watts: Double }
        let cpu: [Cpu]
        let memory: [Memory]
        let network: [Network]
        let disk: [DiskIO]
        let energy: [Energy]
    }

    let version: String?
    let cpu: Double
    let cores: [Core]
    let gpu: Double?
    let ram: Ram
    let pressure: Pressure?
    let network: Rate
    let disk: Disk
    let battery: Battery?
    let temperatures: Temps?
    let apps: Apps?

    enum CodingKeys: String, CodingKey {
        case version, cpu, cores, gpu, ram, pressure, network, disk, battery, temperatures, apps
    }
    /// As chaves opcionais saem sempre (null), para o formato ser estável.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(cpu, forKey: .cpu)
        try c.encode(cores, forKey: .cores)
        try c.encode(gpu, forKey: .gpu)
        try c.encode(ram, forKey: .ram)
        try c.encode(pressure, forKey: .pressure)
        try c.encode(network, forKey: .network)
        try c.encode(disk, forKey: .disk)
        try c.encode(battery, forKey: .battery)
        try c.encode(temperatures, forKey: .temperatures)
        try c.encode(apps, forKey: .apps)
    }
}

enum CLI {
    private static func r(_ v: Double) -> Double { (v * 100).rounded() / 100 }

    /// Duas leituras com 1 s de intervalo (CPU, rede, disco e apps medem a diferença); imprime o JSON.
    @MainActor
    static func printJSON(includeApps: Bool) {
        let sampler = MetricsSampler()
        let processes = ProcessSampler()
        let sensors = SensorReader()
        if includeApps {
            _ = processes.sample()
            _ = processes.traffic(from: Nettop.read())
        }
        Thread.sleep(forTimeInterval: 1)
        let s = sampler.sample()

        var apps: CLIReport.Apps?
        if includeApps {
            let usage = processes.sample()
            let traffic = processes.traffic(from: Nettop.read()) ?? []
            func top<T>(_ items: [T], by key: (T) -> Double) -> [T] {
                Array(items.filter { key($0) > 0 }.sorted { key($0) > key($1) }.prefix(10))
            }
            apps = CLIReport.Apps(
                cpu: top(usage) { $0.cpu }.map { .init(name: $0.name, percent: r($0.cpu)) },
                memory: top(usage) { Double($0.memory) }.map { .init(name: $0.name, bytes: $0.memory) },
                network: top(traffic) { $0.total }.map { .init(name: $0.name, down: r($0.down), up: r($0.up)) },
                disk: top(usage) { $0.disk }.map { .init(name: $0.name, read: r($0.diskRead), write: r($0.diskWrite)) },
                energy: top(usage) { $0.watts }.map { .init(name: $0.name, watts: r($0.watts)) })
        }

        let values = try? URL(fileURLWithPath: "/").resourceValues(
            forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        let battery = BatteryReader.read().map {
            CLIReport.Battery(percent: $0.percent, charging: $0.isCharging, onACPower: $0.onACPower,
                              secondsRemaining: $0.secondsRemaining, health: $0.health, cycles: $0.cycles,
                              watts: $0.watts.map(r))
        }
        let temps = sensors.read().map {
            CLIReport.Temps(chip: $0.chip.map(r), chipMax: $0.chipMax.map(r), ssd: $0.ssd.map(r), battery: $0.battery.map(r))
        }
        let report = CLIReport(
            version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
            cpu: r(s.cpu),
            cores: s.cores.map { .init(percent: r($0.percent), performance: $0.isPerformance) },
            gpu: s.gpu.map(r),
            ram: .init(usedBytes: s.ramUsed, totalBytes: s.ramTotal),
            pressure: s.pressure.map {
                .init(percent: r($0.percent), level: ["normal", "warning", "critical"][
                    [.normal, .warning, .critical].firstIndex(of: $0.level) ?? 0])
            },
            network: .init(down: r(s.netDown), up: r(s.netUp)),
            disk: .init(read: r(s.diskRead), write: r(s.diskWrite),
                        freeBytes: values?.volumeAvailableCapacityForImportantUsage,
                        totalBytes: values?.volumeTotalCapacity.map(Int64.init)),
            battery: battery, temperatures: temps, apps: apps)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        if let data = try? encoder.encode(report), let text = String(data: data, encoding: .utf8) {
            print(text)
        }
    }
}
