import Foundation
import IOKit
import IOKit.ps

/// Fotografia das métricas do sistema num instante.
struct SystemSnapshot {
    let cpu: Double          // uso total de CPU 0...100, média de todos os núcleos
    let gpu: Double?         // utilização da GPU 0...100; nil se não der para ler
    let ramUsed: UInt64      // bytes, "Memória Usada" do Monitor de Atividade (app + wired + comprimida)
    let ramTotal: UInt64     // bytes, memória física
    let pressure: MemoryPressure? // nil se não der para ler
    let netDown: Double      // bytes/s recebidos (Wi-Fi/Ethernet) desde a amostra anterior
    let netUp: Double        // bytes/s enviados
    let diskRead: Double     // bytes/s lidos de todos os discos (a soma que o macOS conta)
    let diskWrite: Double    // bytes/s gravados
    let cores: [CoreLoad]    // uso de cada núcleo, na ordem do sistema (mesma leitura de `cpu`)
}

/// Uso de um núcleo de CPU.
struct CoreLoad: Sendable {
    let percent: Double        // 0...100
    let isPerformance: Bool?   // true = desempenho, false = eficiência; nil se não der para saber
}

/// Pressão da memória: percentual (100 − kern.memorystatus_level) e nível oficial
/// (kern.memorystatus_vm_pressure_level), o mesmo das cores do Monitor de Atividade.
struct MemoryPressure {
    enum Level {
        case normal, warning, critical
    }
    let percent: Double      // 0...100
    let level: Level
}

/// Lê CPU, GPU e RAM. Não é Sendable: use sempre na mesma thread (a main).
final class MetricsSampler {
    private let host: mach_port_t = mach_host_self()
    private let pageSize: UInt64
    /// Ticks acumulados (ocupado, total) de todos os núcleos na amostra anterior.
    private var previousTicks: [(busy: UInt64, total: UInt64)] = []
    /// Tipo de cada núcleo (índice = ordem do host_processor_info); vazio se desconhecido.
    private lazy var coreKinds: [Bool] = Self.performanceLayout()
    /// Contadores (32 bits, dão a volta) por interface e instante da amostra anterior.
    private var previousNet: [String: (rx: UInt32, tx: UInt32)] = [:]
    private var previousNetDate = Date()
    /// Bytes acumulados (lidos, gravados) de todos os discos e instante da amostra anterior.
    private var previousDisk: (read: UInt64, write: UInt64) = (0, 0)
    private var previousDiskDate = Date()

    init() {
        var size: vm_size_t = 0
        pageSize = host_page_size(host, &size) == KERN_SUCCESS && size > 0 ? UInt64(size) : 16_384
        // Primeira referência: ticks desde o boot. Assim a primeira chamada a
        // sample() já mede o intervalo desde o init (ou a média desde o boot).
        previousTicks = cpuTicks() ?? []
        _ = netCounters() // baseline da rede
        previousNetDate = Date()
        previousDisk = diskCounters()
        previousDiskDate = Date()
    }

    deinit {
        mach_port_deallocate(mach_task_self_, host)
    }

    func sample() -> SystemSnapshot {
        let net = networkRate()
        let disk = diskRate()
        let cpu = cpuUsage()
        return SystemSnapshot(cpu: cpu.total,
                       gpu: gpuUsage(),
                       ramUsed: ramUsed(),
                       ramTotal: ProcessInfo.processInfo.physicalMemory,
                       pressure: memoryPressure(),
                       netDown: net.down,
                       netUp: net.up,
                       diskRead: disk.read,
                       diskWrite: disk.write,
                       cores: cpu.cores)
    }

    // MARK: - Disco

    /// Total de bytes lidos e gravados desde o boot, somando os controladores de armazenamento
    /// (IOBlockStorageDriver): o mesmo que o Monitor de Atividade mostra na aba Disco.
    private func diskCounters() -> (read: UInt64, write: UInt64) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"),
                                           &iterator) == KERN_SUCCESS else { return (0, 0) }
        defer { IOObjectRelease(iterator) }
        var read: UInt64 = 0, write: UInt64 = 0
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString,
                                                              kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any] else { continue }
            read += (stats["Bytes (Read)"] as? NSNumber)?.uint64Value ?? 0
            write += (stats["Bytes (Write)"] as? NSNumber)?.uint64Value ?? 0
        }
        return (read, write)
    }

    private func diskRate() -> (read: Double, write: Double) {
        let now = Date()
        let current = diskCounters()
        defer { previousDisk = current; previousDiskDate = now }
        let elapsed = now.timeIntervalSince(previousDiskDate)
        guard elapsed > 0.1 else { return (0, 0) }
        // Um disco que sai (ejetado) faz o total cair: nesse caso a leitura vale 0.
        let read = current.read >= previousDisk.read ? current.read - previousDisk.read : 0
        let write = current.write >= previousDisk.write ? current.write - previousDisk.write : 0
        return (Double(read) / elapsed, Double(write) / elapsed)
    }

    // MARK: - Rede

    /// Bytes recebidos/enviados por interface física (en0, en1...), sem loopback, VPN nem bridges,
    /// para não contar o mesmo tráfego duas vezes.
    private func netCounters() -> [String: (rx: UInt32, tx: UInt32)] {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return [:] }
        defer { freeifaddrs(list) }
        var result: [String: (rx: UInt32, tx: UInt32)] = [:]
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ifa = cursor {
            defer { cursor = ifa.pointee.ifa_next }
            guard let addr = ifa.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
                  let data = ifa.pointee.ifa_data else { continue }
            let name = String(cString: ifa.pointee.ifa_name)
            guard name.hasPrefix("en"), ifa.pointee.ifa_flags & UInt32(IFF_UP) != 0 else { continue }
            let stats = data.assumingMemoryBound(to: if_data.self).pointee
            result[name] = (stats.ifi_ibytes, stats.ifi_obytes)
        }
        return result
    }

    /// Velocidade média (bytes/s) entre esta chamada e a anterior.
    private func networkRate() -> (down: Double, up: Double) {
        let now = Date()
        let current = netCounters()
        defer { previousNet = current; previousNetDate = now }
        let elapsed = now.timeIntervalSince(previousNetDate)
        guard elapsed > 0.1 else { return (0, 0) }
        var rx: UInt64 = 0, tx: UInt64 = 0
        for (name, value) in current {
            // Interface nova (acabou de ligar): sem referência, ignora esta leitura.
            guard let old = previousNet[name] else { continue }
            // Subtração com volta de 32 bits, para o contador que dá a volta em 4 GB.
            rx += UInt64(value.rx &- old.rx)
            tx += UInt64(value.tx &- old.tx)
        }
        return (Double(rx) / elapsed, Double(tx) / elapsed)
    }

    // MARK: - CPU

    /// Ticks de cada núcleo: (user + system + nice, total incluindo idle), na ordem do sistema.
    private func cpuTicks() -> [(busy: UInt64, total: UInt64)]? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer {
            // O kernel aloca o array na nossa task; precisamos devolvê-lo.
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }

        var result: [(busy: UInt64, total: UInt64)] = []
        let stride = Int(CPU_STATE_MAX)
        for cpu in 0..<Int(cpuCount) {
            let base = cpu * stride
            // Os contadores são UInt32 que podem dar a volta; reinterpretamos o bit pattern.
            let user = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            let sys  = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            result.append((user + sys + nice, user + sys + nice + idle))
        }
        return result
    }

    /// Percentual de uma diferença de ticks, com o tratamento de overflow dos contadores.
    private static func percent(now: (busy: UInt64, total: UInt64), before: (busy: UInt64, total: UInt64)) -> Double {
        // Se algum contador voltou a zero (overflow), usa os valores absolutos.
        let busy = now.busy >= before.busy ? now.busy - before.busy : now.busy
        let total = now.total > before.total ? now.total - before.total : now.total
        guard total > 0 else { return 0 }
        return min(100, max(0, Double(busy) / Double(total) * 100))
    }

    /// Percentual de CPU (total e por núcleo) entre esta chamada e a anterior.
    private func cpuUsage() -> (total: Double, cores: [CoreLoad]) {
        guard let now = cpuTicks() else { return (0, []) }
        defer { previousTicks = now }
        let sum = now.reduce((busy: UInt64(0), total: UInt64(0))) { ($0.busy + $1.busy, $0.total + $1.total) }
        let before = previousTicks.reduce((busy: UInt64(0), total: UInt64(0))) { ($0.busy + $1.busy, $0.total + $1.total) }
        let total = Self.percent(now: sum, before: before)
        let cores = now.enumerated().map { index, ticks in
            CoreLoad(percent: index < previousTicks.count ? Self.percent(now: ticks, before: previousTicks[index]) : 0,
                     isPerformance: coreKinds.count == now.count ? coreKinds[index] : nil)
        }
        return (total, cores)
    }

    /// Tipo de cada núcleo (true = desempenho) na ordem do host_processor_info. Suposição, conferida
    /// no M4 (ioreg cluster-type): em Apple Silicon os núcleos de eficiência (hw.perflevel1) vêm
    /// primeiro e os de desempenho (hw.perflevel0) depois. Só vale com exatamente 2 níveis e a soma
    /// batendo com hw.logicalcpu; senão devolve [] (desconhecido, ex.: Mac Intel).
    private static func performanceLayout() -> [Bool] {
        func int(_ name: String) -> Int? {
            var value: Int32 = 0
            var size = MemoryLayout<Int32>.size
            return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
        }
        guard int("hw.nperflevels") == 2,
              let perf = int("hw.perflevel0.logicalcpu"), let eff = int("hw.perflevel1.logicalcpu"),
              perf > 0, eff > 0, perf + eff == int("hw.logicalcpu") else { return [] }
        return Array(repeating: false, count: eff) + Array(repeating: true, count: perf)
    }

    // MARK: - RAM

    /// Memória Usada ≈ (internas − purgeáveis) + wired + comprimida.
    private func ramUsed() -> UInt64 {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let app = UInt64(stats.internal_page_count) - min(UInt64(stats.internal_page_count), UInt64(stats.purgeable_count))
        let pages = app + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        return pages * pageSize
    }

    // MARK: - Pressão da memória

    private func memoryPressure() -> MemoryPressure? {
        guard let available = sysctlInt32("kern.memorystatus_level"),
              let rawLevel = sysctlInt32("kern.memorystatus_vm_pressure_level")
        else { return nil }
        let level: MemoryPressure.Level
        switch rawLevel {
        case 4: level = .critical   // DISPATCH_MEMORYPRESSURE_CRITICAL
        case 2: level = .warning    // DISPATCH_MEMORYPRESSURE_WARN
        default: level = .normal    // 1 = DISPATCH_MEMORYPRESSURE_NORMAL
        }
        return MemoryPressure(percent: min(100, max(0, 100 - Double(available))), level: level)
    }

    private func sysctlInt32(_ name: String) -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }

    // MARK: - GPU

    /// Lê "Device Utilization %" de PerformanceStatistics nos IOAccelerator (sem sudo).
    /// Se houver mais de uma GPU, devolve a maior utilização.
    private func gpuUsage() -> Double? {
        var iterator: io_iterator_t = 0
        // IOServiceGetMatchingServices consome a referência do dicionário de matching.
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(iterator) }

        var best: Double?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let prop = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString,
                                                             kCFAllocatorDefault, 0)?.takeRetainedValue(),
                  let perf = prop as? [String: Any],
                  let value = (perf["Device Utilization %"] as? NSNumber)?.doubleValue
            else { continue }
            best = max(best ?? 0, min(100, max(0, value)))
        }
        return best
    }
}

// MARK: - Bateria

/// Estado da bateria interna. Em Mac sem bateria, `BatteryReader.read()` devolve nil.
struct BatteryInfo {
    let percent: Int
    let isCharging: Bool
    let onACPower: Bool
    let secondsRemaining: Int?  // até esvaziar (na bateria) ou encher (carregando); nil se o macOS ainda não sabe
    let health: Int?            // capacidade máxima atual em % da original (o "Capacidade máxima" dos Ajustes)
    let cycles: Int?
    let watts: Double?          // potência entrando (carregando) ou saindo (na bateria), sempre positiva
}

enum BatteryReader {
    /// Leitura barata (alguns décimos de ms): chame só quando precisar mostrar.
    static func read() -> BatteryInfo? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        var found: [String: Any]?
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            found = d
            break
        }
        guard let d = found, let current = d[kIOPSCurrentCapacityKey] as? Int,
              let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { return nil }

        let onAC = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
        let charging = (d[kIOPSIsChargingKey] as? Bool) ?? false
        let estimate = IOPSGetTimeRemainingEstimate()
        let remaining = estimate > 0 ? Int(estimate) : nil
        let registry = smartBattery()

        var health: Int?
        if let design = registry["DesignCapacity"], design > 0,
           let nominal = registry["NominalChargeCapacity"] ?? registry["AppleRawMaxCapacity"] {
            health = Int((Double(nominal) / Double(design) * 100).rounded())
        }
        var watts: Double?
        if let mA = registry["Amperage"], let mV = registry["Voltage"], mA != 0 {
            watts = abs(Double(mA) * Double(mV)) / 1_000_000
        }
        return BatteryInfo(percent: Int((Double(current) / Double(max) * 100).rounded()),
                           isCharging: charging, onACPower: onAC, secondsRemaining: remaining,
                           health: health, cycles: registry["CycleCount"], watts: watts)
    }

    /// Campos numéricos do AppleSmartBattery (ciclos, capacidades, corrente e tensão).
    private static func smartBattery() -> [String: Int] {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return [:] }
        defer { IOObjectRelease(service) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any] else { return [:] }
        var out: [String: Int] = [:]
        // As capacidades ficam em "BatteryData" (em alguns modelos também no nível de cima).
        let nested = dict["BatteryData"] as? [String: Any] ?? [:]
        for key in ["CycleCount", "DesignCapacity", "NominalChargeCapacity", "AppleRawMaxCapacity"] {
            if let n = (dict[key] ?? nested[key]) as? NSNumber { out[key] = n.intValue }
        }
        // Corrente vem com sinal (negativa descarregando), às vezes como inteiro de 64 bits sem sinal.
        if let n = dict["Amperage"] as? NSNumber { out["Amperage"] = Int(Int64(truncatingIfNeeded: n.uint64Value)) }
        if let n = dict["Voltage"] as? NSNumber { out["Voltage"] = n.intValue }
        return out
    }
}

// MARK: - Composição da memória (painel Memória da janela)

/// Como a memória física está dividida, no vocabulário do Monitor de Atividade. Leitura barata, só com a janela aberta.
struct MemoryComposition: Sendable {
    let app: UInt64          // memória de apps (internas menos purgáveis)
    let wired: UInt64        // fixa (wired)
    let compressed: UInt64   // comprimida
    let cached: UInt64       // arquivos em cache (externas + purgáveis): o macOS libera quando precisa
    let free: UInt64
    let swapUsed: UInt64     // bytes em arquivos de troca

    static func read() -> MemoryComposition? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let page = UInt64(sysconf(_SC_PAGESIZE))
        let internalPages = UInt64(stats.internal_page_count), purgeable = UInt64(stats.purgeable_count)
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        let swapOK = sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0
        return MemoryComposition(
            app: (internalPages > purgeable ? internalPages - purgeable : 0) * page,
            wired: UInt64(stats.wire_count) * page,
            compressed: UInt64(stats.compressor_page_count) * page,
            cached: (UInt64(stats.external_page_count) + purgeable) * page,
            free: UInt64(stats.free_count) * page,
            swapUsed: swapOK ? swap.xsu_used : 0)
    }
}
