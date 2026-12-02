import Foundation
import IOKit

/// Fotografia das métricas do sistema num instante.
struct SystemSnapshot {
    let cpu: Double          // uso total de CPU 0...100, média de todos os núcleos
    let gpu: Double?         // utilização da GPU 0...100; nil se não der para ler
    let ramUsed: UInt64      // bytes, "Memória Usada" do Monitor de Atividade (app + wired + comprimida)
    let ramTotal: UInt64     // bytes, memória física
    let pressure: MemoryPressure? // nil se não der para ler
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
    private var previousTicks: (busy: UInt64, total: UInt64)

    init() {
        var size: vm_size_t = 0
        pageSize = host_page_size(host, &size) == KERN_SUCCESS && size > 0 ? UInt64(size) : 16_384
        // Primeira referência: ticks desde o boot. Assim a primeira chamada a
        // sample() já mede o intervalo desde o init (ou a média desde o boot).
        previousTicks = (0, 0)
        previousTicks = cpuTicks() ?? (0, 0)
    }

    deinit {
        mach_port_deallocate(mach_task_self_, host)
    }

    func sample() -> SystemSnapshot {
        SystemSnapshot(cpu: cpuUsage(),
                       gpu: gpuUsage(),
                       ramUsed: ramUsed(),
                       ramTotal: ProcessInfo.processInfo.physicalMemory,
                       pressure: memoryPressure())
    }

    // MARK: - CPU

    /// Soma os ticks de todos os núcleos: (user + system + nice, total incluindo idle).
    private func cpuTicks() -> (busy: UInt64, total: UInt64)? {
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

        var busy: UInt64 = 0, total: UInt64 = 0
        let stride = Int(CPU_STATE_MAX)
        for cpu in 0..<Int(cpuCount) {
            let base = cpu * stride
            // Os contadores são UInt32 que podem dar a volta; reinterpretamos o bit pattern.
            let user = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            let sys  = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            busy += user + sys + nice
            total += user + sys + nice + idle
        }
        return (busy, total)
    }

    /// Percentual de CPU entre esta chamada e a anterior.
    private func cpuUsage() -> Double {
        guard let now = cpuTicks() else { return 0 }
        defer { previousTicks = now }
        // Se algum contador voltou a zero (overflow), usa os valores absolutos.
        let busy = now.busy >= previousTicks.busy ? now.busy - previousTicks.busy : now.busy
        let total = now.total > previousTicks.total ? now.total - previousTicks.total : now.total
        guard total > 0 else { return 0 }
        return min(100, max(0, Double(busy) / Double(total) * 100))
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
