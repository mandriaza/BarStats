import Darwin
import Foundation

/// Uso de um app (todos os seus processos somados).
struct AppUsage: Sendable {
    let name: String
    let bundlePath: String?  // caminho do .app, para o ícone; nil em processos sem app
    let memory: UInt64       // bytes (footprint, o mesmo da coluna "Memória" do Monitor de Atividade)
    let cpu: Double          // % de um núcleo desde a leitura anterior (pode passar de 100)
    let diskRead: Double     // bytes/s lidos desde a leitura anterior
    let diskWrite: Double    // bytes/s gravados
    var disk: Double { diskRead + diskWrite }
    let watts: Double        // potência da CPU do app (energia/tempo desde a leitura anterior)
}

/// Velocidade de rede de um app (todos os seus processos somados), em bytes por segundo.
struct AppTraffic: Sendable {
    let name: String
    let bundlePath: String?
    let down: Double
    let up: Double
    var total: Double { down + up }
}

/// Bytes recebidos e enviados por processo, lidos do `nettop` que vem com o macOS. O sistema não
/// dá esse dado por processo de outra forma pública; o `nettop` não precisa de administrador.
enum Nettop {
    struct Row: Sendable {
        let pid: pid_t
        let name: String
        let bytesIn: UInt64
        let bytesOut: UInt64
    }

    /// Uma leitura (cerca de 15 ms). Bloqueia: chame fora da thread principal.
    static func read() -> [Row] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
        process.arguments = ["-P", "-L", "1", "-x", "-n", "-J", "bytes_in,bytes_out"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return [] }
        return parse(String(decoding: data, as: UTF8.self))
    }

    /// Linhas no formato `nome.pid,bytes_in,bytes_out,`; o nome pode ter pontos e vem cortado.
    static func parse(_ text: String) -> [Row] {
        text.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
            guard fields.count >= 3, let dot = fields[0].lastIndex(of: "."),
                  let pid = pid_t(fields[0][fields[0].index(after: dot)...]),
                  let bytesIn = UInt64(fields[1]), let bytesOut = UInt64(fields[2]) else { return nil }
            return Row(pid: pid, name: String(fields[0][..<dot]), bytesIn: bytesIn, bytesOut: bytesOut)
        }
    }
}

/// Lista os processos e agrupa por app. Não é Sendable: use sempre na mesma thread.
final class ProcessSampler {
    private struct Reading {
        let key: String
        let name: String
        let bundlePath: String?
        let footprint: UInt64
        let cpuNanos: UInt64
        let diskRead: UInt64    // bytes lidos do disco desde que o processo começou
        let diskWrite: UInt64
        let energyNJ: UInt64    // energia da CPU em nanojoules desde que o processo começou
    }

    private var previous: [pid_t: UInt64] = [:] // tempo de CPU (ns) de cada pid na leitura anterior
    private var previousDisk: [pid_t: (read: UInt64, write: UInt64)] = [:] // bytes de disco de cada pid
    private var previousEnergy: [pid_t: UInt64] = [:] // energia (nJ) de cada pid na leitura anterior
    private var previousTime: UInt64 = 0         // relógio (ns) da leitura anterior
    private let timebase: mach_timebase_info_data_t = {
        var t = mach_timebase_info_data_t()
        mach_timebase_info(&t)
        return t
    }()
    private var names: [String: (name: String, path: String?)] = [:] // cache chave -> nome exibido

    /// Lê todos os processos que o macOS deixa ler e devolve os apps ordenados pelo uso.
    /// `cpu` só tem valor útil a partir da segunda chamada; na primeira vem 0.
    func sample() -> [AppUsage] {
        let now = DispatchTime.now().uptimeNanoseconds
        let elapsed = previousTime > 0 ? Double(now - previousTime) : 0

        var groups: [String: (name: String, path: String?, memory: UInt64, cpuDelta: UInt64,
                              readDelta: UInt64, writeDelta: UInt64, energyDelta: UInt64)] = [:]
        var current: [pid_t: UInt64] = [:]
        var currentDisk: [pid_t: (read: UInt64, write: UInt64)] = [:]
        var currentEnergy: [pid_t: UInt64] = [:]

        for pid in allPIDs() where pid > 0 {
            guard let reading = read(pid) else { continue }
            current[pid] = reading.cpuNanos
            let delta = previous[pid].map { reading.cpuNanos >= $0 ? reading.cpuNanos - $0 : 0 } ?? 0
            currentDisk[pid] = (reading.diskRead, reading.diskWrite)
            let before = previousDisk[pid]
            let readDelta = before.map { reading.diskRead >= $0.read ? reading.diskRead - $0.read : 0 } ?? 0
            let writeDelta = before.map { reading.diskWrite >= $0.write ? reading.diskWrite - $0.write : 0 } ?? 0
            currentEnergy[pid] = reading.energyNJ
            let energyDelta = previousEnergy[pid].map { reading.energyNJ >= $0 ? reading.energyNJ - $0 : 0 } ?? 0
            var group = groups[reading.key] ?? (reading.name, reading.bundlePath, 0, 0, 0, 0, 0)
            group.memory += reading.footprint
            group.cpuDelta += delta
            group.readDelta += readDelta
            group.writeDelta += writeDelta
            group.energyDelta += energyDelta
            groups[reading.key] = group
        }

        previous = current
        previousDisk = currentDisk
        previousEnergy = currentEnergy
        previousTime = now
        return groups.values.map {
            AppUsage(name: $0.name, bundlePath: $0.path, memory: $0.memory,
                     cpu: elapsed > 0 ? Double($0.cpuDelta) / elapsed * 100 : 0,
                     diskRead: elapsed > 0 ? Double($0.readDelta) / elapsed * 1e9 : 0,
                     diskWrite: elapsed > 0 ? Double($0.writeDelta) / elapsed * 1e9 : 0,
                     watts: elapsed > 0 ? Double($0.energyDelta) / elapsed : 0) // nJ por ns = W
        }
    }

    private static func string(from buffer: [CChar]) -> String {
        String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    // MARK: - Leitura de um processo

    private func allPIDs() -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let bytes = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard bytes > 0 else { return [] }
        return Array(pids.prefix(Int(bytes) / MemoryLayout<pid_t>.stride))
    }

    // MARK: - Rede por app

    private var previousNet: [pid_t: (down: UInt64, up: UInt64)] = [:] // bytes de cada pid na leitura anterior
    private var previousNetTime: UInt64 = 0

    /// Esquece a leitura de rede anterior: a próxima chamada de `traffic` só serve de base.
    func resetTraffic() {
        previousNet = [:]
        previousNetTime = 0
    }

    /// Velocidade de rede por app, em bytes/s, desde a leitura anterior. Devolve nil na primeira
    /// leitura (ou depois de `resetTraffic`), quando ainda não há com o que comparar.
    func traffic(from rows: [Nettop.Row]) -> [AppTraffic]? {
        let now = DispatchTime.now().uptimeNanoseconds
        let elapsed = previousNetTime > 0 ? Double(now - previousNetTime) / 1e9 : 0

        var groups: [String: (name: String, path: String?, down: UInt64, up: UInt64)] = [:]
        var current: [pid_t: (down: UInt64, up: UInt64)] = [:]
        for row in rows {
            current[row.pid] = (row.bytesIn, row.bytesOut)
            guard let before = previousNet[row.pid] else { continue } // processo novo: entra na próxima
            let down = row.bytesIn >= before.down ? row.bytesIn - before.down : 0
            let up = row.bytesOut >= before.up ? row.bytesOut - before.up : 0
            guard down + up > 0 else { continue }
            var buffer = [CChar](repeating: 0, count: 4096)
            let length = proc_pidpath(row.pid, &buffer, UInt32(buffer.count))
            let path = length > 0 ? Self.string(from: buffer) : nil
            var (key, name, bundle) = identity(path: path, pid: row.pid)
            if path == nil { (key, name) = ("proc:" + row.name, row.name) } // já encerrou: nome do nettop
            var group = groups[key] ?? (name, bundle, 0, 0)
            group.down += down
            group.up += up
            groups[key] = group
        }

        let ready = elapsed > 0
        previousNet = current
        previousNetTime = now
        guard ready else { return nil }
        return groups.values.map {
            AppTraffic(name: $0.name, bundlePath: $0.path,
                       down: Double($0.down) / elapsed, up: Double($0.up) / elapsed)
        }
    }

    private func read(_ pid: pid_t) -> Reading? {
        var info = rusage_info_v6()
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V6, $0)
            }
        }
        guard status == 0 else { return nil } // processo de outro usuário ou do sistema: sem acesso

        var buffer = [CChar](repeating: 0, count: 4096)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        let path = length > 0 ? Self.string(from: buffer) : nil
        let (key, name, bundle) = identity(path: path, pid: pid)

        let ticks = info.ri_user_time + info.ri_system_time
        let nanos = ticks * UInt64(timebase.numer) / UInt64(timebase.denom)
        return Reading(key: key, name: name, bundlePath: bundle, footprint: info.ri_phys_footprint, cpuNanos: nanos,
                       diskRead: info.ri_diskio_bytesread, diskWrite: info.ri_diskio_byteswritten,
                       energyNJ: info.ri_energy_nj)
    }

    /// Chave de agrupamento e nome: o `.app` mais externo (junta os processos auxiliares do
    /// Chrome, Slack etc. no app); sem app, o nome do próprio processo.
    private func identity(path: String?, pid: pid_t) -> (key: String, name: String, bundle: String?) {
        if let path, let range = path.range(of: ".app/") ?? (path.hasSuffix(".app") ? path.range(of: ".app") : nil) {
            let bundlePath = String(path[..<range.lowerBound]) + ".app"
            if let cached = names[bundlePath] { return (bundlePath, cached.name, bundlePath) }
            let name = FileManager.default.displayName(atPath: bundlePath)
                .replacingOccurrences(of: ".app", with: "")
            names[bundlePath] = (name, bundlePath)
            return (bundlePath, name, bundlePath)
        }
        var nameBuffer = [CChar](repeating: 0, count: 256)
        proc_name(pid, &nameBuffer, UInt32(nameBuffer.count))
        let name = Self.string(from: nameBuffer)
        let raw = name.isEmpty ? (path.map { ($0 as NSString).lastPathComponent } ?? "pid \(pid)") : name
        let shown = Self.readableName(raw, path: path)
        return ("proc:" + shown, shown, nil)
    }

    /// Nome legível para processo sem app: "2.1.353" (binário com nome de versão) vira o nome da
    /// pasta dona ("claude"); "com.apple.appkit.xpc.openAndSavePanelService" vira "openAndSavePanelService";
    /// serviço dentro de um framework ganha o dono entre parênteses ("MTLCompilerService (Metal)").
    static func readableName(_ name: String, path: String?) -> String {
        var result = name
        let generic: Set<String> = ["versions", "version", "bin", "sbin", "macos", "contents", "current",
                                    "libexec", "helpers", "resources", "a", "b", "c"]
        if !result.contains(where: \.isLetter), let path {
            let parts = path.split(separator: "/").map(String.init).dropLast()
            if let owner = parts.last(where: { $0.contains(where: \.isLetter) && !generic.contains($0.lowercased()) }) {
                result = owner
            }
        }
        let pieces = result.split(separator: ".")
        if pieces.count >= 3, !result.contains(" "), let last = pieces.last, last.contains(where: \.isLetter) {
            result = String(last)
        }
        if let path, let range = path.range(of: ".framework/"),
           path.contains(".xpc/") || path.contains("/XPCServices/") {
            let framework = (String(path[..<range.lowerBound]) as NSString).lastPathComponent
            if !framework.isEmpty, framework != result { result += " (\(framework))" }
        }
        return result
    }
}
