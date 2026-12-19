import AppKit
import CoreLocation
import CoreWLAN
import Darwin
import Foundation
import IOKit

// Leituras da fase Telemetria total (T2, T3, T4, T6). Tudo só leitura e sem administrador; chamadas
// feitas sob demanda pelos painéis (nunca pelo ciclo da barra).

enum Sys {
    static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    static func sysctlInt(_ name: String) -> Int? {
        var v: Int64 = 0
        var size = MemoryLayout<Int64>.size
        guard sysctlbyname(name, &v, &size, nil, 0) == 0 else { return nil }
        return Int(v)
    }
}

// MARK: - Sistema

struct DisplayInfo: Sendable, Identifiable {
    let name: String
    let pixels: String
    let points: String
    let hertz: Int
    let scale: Int
    let isMain: Bool
    var id: String { name + pixels }
}

struct SystemFacts: Sendable {
    var model = ""
    var chip = ""
    var coresPerformance = 0
    var coresEfficiency = 0
    var ram: UInt64 = 0
    var os = ""
    var kernel = ""
    var boot: Date?
    var thermal = ""
    var thermalLevel = 0        // 0 normal, 1 moderado, 2 sério, 3 crítico
    var lowPower = false
    var swapUsed: UInt64 = 0
    var swapTotal: UInt64 = 0
    var compressed: UInt64 = 0
    var processes = 0
    var threads = 0
    var displays: [DisplayInfo] = []
}

enum SystemFactsReader {
    @MainActor static func read() -> SystemFacts {
        var f = SystemFacts()
        f.model = Sys.sysctlString("hw.model") ?? ""
        f.chip = Sys.sysctlString("machdep.cpu.brand_string") ?? ""
        f.coresPerformance = Sys.sysctlInt("hw.perflevel0.physicalcpu") ?? 0
        f.coresEfficiency = Sys.sysctlInt("hw.perflevel1.physicalcpu") ?? 0
        f.ram = UInt64(Sys.sysctlInt("hw.memsize") ?? 0)
        f.os = ProcessInfo.processInfo.operatingSystemVersionString
        f.kernel = Sys.sysctlString("kern.osrelease") ?? ""
        var tv = timeval()
        var size = MemoryLayout<timeval>.size
        if sysctlbyname("kern.boottime", &tv, &size, nil, 0) == 0 { f.boot = Date(timeIntervalSince1970: TimeInterval(tv.tv_sec)) }
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: f.thermal = L("Normal"); f.thermalLevel = 0
        case .fair: f.thermal = L("Moderate"); f.thermalLevel = 1
        case .serious: f.thermal = L("Serious"); f.thermalLevel = 2
        case .critical: f.thermal = L("Critical"); f.thermalLevel = 3
        @unknown default: f.thermal = L("Normal")
        }
        f.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        var swap = xsw_usage()
        var ssize = MemoryLayout<xsw_usage>.size
        if sysctlbyname("vm.swapusage", &swap, &ssize, nil, 0) == 0 { f.swapUsed = swap.xsu_used; f.swapTotal = swap.xsu_total }
        var vm = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
        }
        if ok == KERN_SUCCESS { f.compressed = UInt64(vm.compressor_page_count) * UInt64(sysconf(_SC_PAGESIZE)) }
        f.processes = Int(proc_listallpids(nil, 0))
        f.displays = NSScreen.screens.enumerated().map { i, s in
            let scale = Int(s.backingScaleFactor)
            let pw = Int(s.frame.width * s.backingScaleFactor), ph = Int(s.frame.height * s.backingScaleFactor)
            return DisplayInfo(name: s.localizedName, pixels: "\(pw) × \(ph)", points: "\(Int(s.frame.width)) × \(Int(s.frame.height))",
                               hertz: s.maximumFramesPerSecond, scale: scale, isMain: i == 0)
        }
        return f
    }
}

// MARK: - Volumes e SMART (T4)

struct VolumeInfo: Sendable, Identifiable {
    let name: String
    let path: String
    let format: String
    let total: UInt64
    let free: UInt64
    let isInternal: Bool
    let isRemovable: Bool
    var used: UInt64 { total > free ? total - free : 0 }
    var id: String { path }
}

enum VolumeReader {
    static func read() -> [VolumeInfo] {
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
                                      .volumeIsInternalKey, .volumeIsRemovableKey, .volumeIsBrowsableKey, .volumeLocalizedFormatDescriptionKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { u in
            guard let v = try? u.resourceValues(forKeys: Set(keys)), v.volumeIsBrowsable == true,
                  let total = v.volumeTotalCapacity, total > 0 else { return nil }
            return VolumeInfo(name: v.volumeName ?? u.lastPathComponent, path: u.path,
                              format: v.volumeLocalizedFormatDescription ?? "",
                              total: UInt64(total), free: UInt64(max(v.volumeAvailableCapacityForImportantUsage ?? 0, 0)),
                              isInternal: v.volumeIsInternal ?? false, isRemovable: v.volumeIsRemovable ?? false)
        }
    }
}

struct DiskHealth: Sendable {
    let device: String
    let smart: String      // "Verified", "Failing", "Not Supported"
    let solidState: Bool
    let protocolName: String
}

enum DiskHealthReader {
    /// `diskutil info -plist` do disco físico dos volumes internos (SMART verificado ou não). Rodar fora da thread principal.
    static func read() -> [DiskHealth] {
        let list = run(["list", "-plist", "physical"])
        guard let ids = (list?["WholeDisks"] as? [String]) else { return [] }
        return ids.compactMap { id in
            guard let d = run(["info", "-plist", id]), let smart = d["SMARTStatus"] as? String else { return nil }
            return DiskHealth(device: id, smart: smart, solidState: (d["SolidState"] as? Bool) ?? false,
                              protocolName: (d["BusProtocol"] as? String) ?? "")
        }
    }

    private static func run(_ args: [String]) -> [String: Any]? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }
}

// MARK: - Rede: interfaces e Wi-Fi (T2)

struct InterfaceInfo: Sendable, Identifiable {
    let name: String
    let kind: String       // "Wi-Fi", "Ethernet", "Loopback"…
    let address: String
    let isUp: Bool
    let bytesIn: UInt64
    let bytesOut: UInt64
    var id: String { name }
}

enum InterfaceReader {
    static func read() -> [InterfaceInfo] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [] }
        defer { freeifaddrs(head) }
        var map: [String: (addr: String, up: Bool, rx: UInt64, tx: UInt64)] = [:]
        var cur: UnsafeMutablePointer<ifaddrs>? = first
        while let p = cur {
            let name = String(cString: p.pointee.ifa_name)
            var e = map[name] ?? ("", (p.pointee.ifa_flags & UInt32(IFF_UP)) != 0 && (p.pointee.ifa_flags & UInt32(IFF_RUNNING)) != 0, 0, 0)
            if let a = p.pointee.ifa_addr {
                if a.pointee.sa_family == UInt8(AF_LINK), let d = p.pointee.ifa_data {
                    let data = d.assumingMemoryBound(to: if_data.self).pointee
                    e.rx = UInt64(data.ifi_ibytes); e.tx = UInt64(data.ifi_obytes)
                } else if a.pointee.sa_family == UInt8(AF_INET) {
                    var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    a.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { sin in
                        var x = sin.pointee.sin_addr
                        _ = inet_ntop(AF_INET, &x, &buf, socklen_t(buf.count))
                    }
                    e.addr = String(cString: buf)
                }
            }
            map[name] = e
            cur = p.pointee.ifa_next
        }
        let wifiName = CWWiFiClient.shared().interface()?.interfaceName
        return map.compactMap { name, e in
            guard name.hasPrefix("en") || name.hasPrefix("lo") || name.hasPrefix("utun") || name.hasPrefix("bridge") || name.hasPrefix("awdl") else { return nil }
            guard e.rx > 0 || e.tx > 0 || !e.addr.isEmpty else { return nil }
            let kind: String
            if name == wifiName { kind = "Wi-Fi" }
            else if name.hasPrefix("lo") { kind = L("Loopback") }
            else if name.hasPrefix("utun") { kind = "VPN / " + L("tunnel") }
            else if name.hasPrefix("bridge") { kind = L("Bridge") }
            else if name.hasPrefix("awdl") { kind = "AirDrop" }
            else { kind = "Ethernet" }
            return InterfaceInfo(name: name, kind: kind, address: e.addr, isUp: e.up, bytesIn: e.rx, bytesOut: e.tx)
        }.sorted { ($0.kind == "Wi-Fi" ? 0 : 1, $0.name) < ($1.kind == "Wi-Fi" ? 0 : 1, $1.name) }
    }
}

struct WiFiInfo: Sendable {
    let ssid: String?          // nil sem a permissão de localização
    let rssi: Int
    let noise: Int
    let txRate: Double         // Mb/s
    let channel: Int
    let band: String
    let width: String
    let security: String
    let phy: String
    var snr: Int { rssi - noise }
}

enum WiFiReader {
    static func read() -> WiFiInfo? {
        guard let i = CWWiFiClient.shared().interface(), i.powerOn(), i.rssiValue() != 0 else { return nil }
        let ch = i.wlanChannel()
        let band: String = switch ch?.channelBand { case .band2GHz: "2,4 GHz"; case .band5GHz: "5 GHz"; case .band6GHz: "6 GHz"; default: "" }
        let width: String = switch ch?.channelWidth { case .width20MHz: "20 MHz"; case .width40MHz: "40 MHz"; case .width80MHz: "80 MHz"; case .width160MHz: "160 MHz"; default: "" }
        let sec: String = switch i.security() {
        case .none: L("Open"); case .wpa2Personal, .wpa3Personal, .wpaPersonal: "WPA Personal"; case .wpa3Enterprise, .wpa2Enterprise, .wpaEnterprise: "WPA Enterprise"
        case .wpa3Transition: "WPA3 / WPA2"; default: L("Other") }
        let phy: String = switch i.activePHYMode() {
        case .mode11a: "802.11a"; case .mode11b: "802.11b"; case .mode11g: "802.11g"; case .mode11n: "Wi-Fi 4 (n)"
        case .mode11ac: "Wi-Fi 5 (ac)"; case .mode11ax: "Wi-Fi 6 (ax)"; default: "" }
        return WiFiInfo(ssid: i.ssid(), rssi: i.rssiValue(), noise: i.noiseMeasurement(), txRate: i.transmitRate(),
                        channel: ch?.channelNumber ?? 0, band: band, width: width, security: sec, phy: phy)
    }
}

/// Pede a permissão de Serviços de Localização só quando o usuário clica (o macOS só mostra o nome da rede com ela).
@MainActor
final class LocationAsker: NSObject, CLLocationManagerDelegate, ObservableObject {
    private let manager = CLLocationManager()
    @Published var status: CLAuthorizationStatus = .notDetermined

    override init() {
        super.init()
        manager.delegate = self
        status = manager.authorizationStatus
    }

    func ask() { manager.requestWhenInUseAuthorization() }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let s = m.authorizationStatus
        Task { @MainActor in self.status = s }
    }
}

// MARK: - Energia (T3)

struct PowerFacts: Sendable {
    var adapterWatts: Int?
    var adapterName: String?
    var batteryTemp: Double?      // °C
    var voltage: Double?          // V
    var amperage: Double?         // A (negativa descarregando)
    var designCapacity: Int?      // mAh
    var maxCapacity: Int?         // mAh
    var currentCapacity: Int?     // mAh
    var systemWatts: Double?      // potência líquida da bateria (V × A)
}

enum PowerReader {
    static func read() -> PowerFacts? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let d = props?.takeRetainedValue() as? [String: Any] else { return nil }
        var f = PowerFacts()
        let nested0 = d["BatteryData"] as? [String: Any] ?? [:]
        let adapter = d["AdapterDetails"] as? [String: Any]
        f.adapterWatts = (adapter?["Watts"] as? NSNumber)?.intValue
        f.adapterName = adapter?["Name"] as? String
        if let t = ((d["Temperature"] ?? d["VirtualTemperature"] ?? nested0["Temperature"]) as? NSNumber)?.doubleValue, t > 0 { f.batteryTemp = t / 100 }
        if let v = (d["Voltage"] as? NSNumber)?.doubleValue { f.voltage = v / 1000 }
        if let a = d["Amperage"] as? NSNumber { f.amperage = Double(Int64(truncatingIfNeeded: a.uint64Value)) / 1000 }
        let nested = d["BatteryData"] as? [String: Any] ?? [:]
        func num(_ k: String) -> Int? { ((d[k] ?? nested[k]) as? NSNumber)?.intValue }
        f.designCapacity = num("DesignCapacity")
        f.maxCapacity = num("AppleRawMaxCapacity") ?? num("NominalChargeCapacity")
        f.currentCapacity = num("AppleRawCurrentCapacity")
        if let v = f.voltage, let a = f.amperage { f.systemWatts = v * a }
        return f
    }
}

// MARK: - Itens de login e agentes (T1d)

struct StartupItem: Sendable, Identifiable {
    enum Kind: String, Sendable { case userAgent, globalAgent, daemon }
    let label: String
    let program: String
    let kind: Kind
    let runAtLoad: Bool
    let keepAlive: Bool
    let disabled: Bool
    let pid: Int?          // processo em execução agora (launchctl list)
    var id: String { kind.rawValue + label }
}

enum StartupReader {
    /// Agentes e daemons do launchd que o usuário consegue ler (os do sistema, em /System, ficam de fora).
    static func read() -> [StartupItem] {
        let home = NSHomeDirectory()
        let dirs: [(String, StartupItem.Kind)] = [(home + "/Library/LaunchAgents", .userAgent),
                                                   ("/Library/LaunchAgents", .globalAgent),
                                                   ("/Library/LaunchDaemons", .daemon)]
        let running = runningPIDs()
        var out: [StartupItem] = []
        for (dir, kind) in dirs {
            for file in (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [] where file.hasSuffix(".plist") {
                guard let data = FileManager.default.contents(atPath: dir + "/" + file),
                      let d = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any] else { continue }
                let label = (d["Label"] as? String) ?? String(file.dropLast(6))
                let program = (d["Program"] as? String) ?? (d["ProgramArguments"] as? [String])?.first ?? ""
                let keep: Bool = (d["KeepAlive"] as? Bool) ?? (d["KeepAlive"] is [String: Any])
                out.append(StartupItem(label: label, program: program, kind: kind, runAtLoad: (d["RunAtLoad"] as? Bool) ?? false,
                                       keepAlive: keep, disabled: (d["Disabled"] as? Bool) ?? false, pid: running[label]))
            }
        }
        return out.sorted { ($0.pid == nil ? 1 : 0, $0.label) < ($1.pid == nil ? 1 : 0, $1.label) }
    }

    private static func runningPIDs() -> [String: Int] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = ["list"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return [:] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        var map: [String: Int] = [:]
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n").dropFirst() {
            let c = line.split(separator: "\t")
            if c.count >= 3, let pid = Int(c[0]) { map[String(c[2])] = pid }
        }
        return map
    }
}

// MARK: - GPU por app (T1c)

struct AppGPU: Sendable, Identifiable {
    let name: String
    let bundlePath: String?
    let percent: Double        // % do tempo de GPU desde a leitura anterior
    var id: String { name + (bundlePath ?? "") }
}

/// Tempo de GPU acumulado por processo, lido dos clientes do acelerador no IORegistry (sem administrador).
/// A porcentagem é a diferença entre duas leituras; a primeira só serve de base.
final class GPUSampler: @unchecked Sendable {
    private var previous: [pid_t: UInt64] = [:]
    private var previousTime: UInt64 = 0

    func sample() -> [AppGPU] {
        var totals: [pid_t: UInt64] = [:]
        var creators: [pid_t: String] = [:]
        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iter) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iter) }
        while case let accel = IOIteratorNext(iter), accel != 0 {
            defer { IOObjectRelease(accel) }
            var kids: io_iterator_t = 0
            guard IORegistryEntryGetChildIterator(accel, kIOServicePlane, &kids) == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(kids) }
            while case let child = IOIteratorNext(kids), child != 0 {
                defer { IOObjectRelease(child) }
                var props: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(child, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                      let d = props?.takeRetainedValue() as? [String: Any],
                      let creator = d["IOUserClientCreator"] as? String, creator.hasPrefix("pid "),
                      let pid = pid_t(creator.dropFirst(4).prefix { $0.isNumber }) else { continue }
                let usage = d["AppUsage"] as? [[String: Any]] ?? []
                let ns = usage.reduce(UInt64(0)) { $0 + ((($1["accumulatedGPUTime"]) as? NSNumber)?.uint64Value ?? 0) }
                totals[pid, default: 0] += ns
                if let comma = creator.firstIndex(of: ",") { creators[pid] = creator[creator.index(after: comma)...].trimmingCharacters(in: .whitespaces) }
            }
        }
        let now = DispatchTime.now().uptimeNanoseconds
        let elapsed = previousTime > 0 ? Double(now - previousTime) : 0
        var groups: [String: (name: String, path: String?, ns: UInt64)] = [:]
        for (pid, ns) in totals {
            let delta = previous[pid].map { ns >= $0 ? ns - $0 : 0 } ?? 0
            var buffer = [CChar](repeating: 0, count: 4096)
            let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
            let path = length > 0 ? String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self) : nil
            let name: String, bundle: String?
            if let path, let r = path.range(of: ".app/") {
                bundle = String(path[..<r.lowerBound]) + ".app"
                name = ((bundle! as NSString).lastPathComponent as NSString).deletingPathExtension
            } else {
                var nb = [CChar](repeating: 0, count: 256)
                proc_name(pid, &nb, UInt32(nb.count))
                let raw = String(decoding: nb.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
                name = ProcessSampler.readableName(raw.isEmpty ? (creators[pid] ?? "pid \(pid)") : raw, path: path)
                bundle = nil
            }
            let key = bundle ?? "proc:" + name
            var g = groups[key] ?? (name, bundle, 0)
            g.ns += delta
            groups[key] = g
        }
        previous = totals
        previousTime = now
        guard elapsed > 0 else { return [] }
        return groups.values.map { AppGPU(name: $0.name, bundlePath: $0.path, percent: min(Double($0.ns) / elapsed * 100, 100 * 8)) }
            .sorted { $0.percent > $1.percent }
    }
}

// MARK: - Travamentos e diagnósticos (T6)

struct DiagnosticReport: Sendable, Identifiable {
    enum Kind: Sendable { case crash, hang, resource }
    let process: String
    let date: Date
    let kind: Kind
    let path: String
    var id: String { path }
}

enum DiagnosticsReader {
    /// Relatórios legíveis em ~/Library/Logs/DiagnosticReports e /Library/Logs/DiagnosticReports dos últimos `days` dias, do mais novo ao mais antigo.
    static func read(days: Int = 30, now: Date = Date()) -> [DiagnosticReport] {
        let cutoff = now.addingTimeInterval(-Double(days) * 86400)
        var out: [DiagnosticReport] = []
        for dir in [NSHomeDirectory() + "/Library/Logs/DiagnosticReports", "/Library/Logs/DiagnosticReports"] {
        for file in (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [] {
            let lower = file.lowercased()
            let kind: DiagnosticReport.Kind
            if lower.hasSuffix(".ips") || lower.hasSuffix(".crash") { kind = .crash }
            else if lower.hasSuffix(".spin") || lower.hasSuffix(".hang") { kind = .hang }
            else if lower.hasSuffix(".diag") { kind = .resource }
            else { continue }
            let path = dir + "/" + file
            let date = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date ?? .distantPast
            guard date >= cutoff else { continue }
            let name = file.components(separatedBy: "_").first ?? file
            out.append(DiagnosticReport(process: name.replacingOccurrences(of: ".ips", with: ""), date: date, kind: kind, path: path))
        }
        }
        return out.sorted { $0.date > $1.date }
    }
}
