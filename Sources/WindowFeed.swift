import Foundation

/// Formatação de números para a janela (mesmas regras do menu).
enum Fmt {
    static var locale: Locale { .autoupdatingCurrent }

    static func pct(_ v: Double) -> Int { Int(min(max(v, 0), 100).rounded()) }
    static func percent(_ v: Double) -> String { "\(pct(v))%" }

    static func gb(_ bytes: UInt64) -> String {
        String(format: "%.1f", locale: locale, Double(bytes) / 1_073_741_824)
    }

    /// "12,4 GB" ou "820 MB".
    static func size(_ bytes: UInt64) -> String {
        bytes >= 1_073_741_824 ? "\(gb(bytes)) GB" : "\(bytes / 1_048_576) MB"
    }

    /// Velocidade com unidade: "340 KB/s", "1,2 MB/s".
    static func speed(_ bytesPerSecond: Double) -> String {
        let v = max(0, bytesPerSecond)
        switch v {
        case ..<1_000: return "\(Int(v)) B/s"
        case ..<999_500: return "\(Int((v / 1_000).rounded())) KB/s"
        case ..<9_950_000: return String(format: "%.1f MB/s", locale: locale, v / 1_000_000)
        case ..<999_500_000: return "\(Int((v / 1_000_000).rounded())) MB/s"
        default: return String(format: "%.1f GB/s", locale: locale, v / 1_000_000_000)
        }
    }

    static func watts(_ w: Double) -> String {
        String(format: w < 10 ? "%.1f W" : "%.0f W", locale: locale, w)
    }

    static func duration(_ seconds: Int) -> String {
        let minutes = max(1, seconds / 60)
        return minutes >= 60 ? L("%d h %02d min", minutes / 60, minutes % 60) : L("%d min", minutes)
    }

    static func degrees(_ v: Double) -> String { L("%d °C", Int(v.rounded())) }

    static func freeSpace() -> (free: UInt64, total: UInt64)? {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
        guard let v = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
              let free = v.volumeAvailableCapacityForImportantUsage, free > 0,
              let total = v.volumeTotalCapacity, total > 0 else { return nil }
        return (UInt64(free), UInt64(total))
    }
}

/// Leituras próprias da janela: vivem só com ela aberta e não mexem nas da barra (que seguem o intervalo do usuário).
@MainActor
final class WindowFeeder {
    private let model: LiveModel
    private let sampler = MetricsSampler()
    private let procs = ProcessSampler()
    private let sensors = SensorReader()
    private var timer: Timer?
    private var lastSlow = Date.distantPast
    private var lastTemp = Date.distantPast
    private var lastApps = Date.distantPast
    private var lastTraffic = Date.distantPast
    private var netReading = false
    private var temps: Temperatures?
    /// Só nas capturas do README: apps de demonstração no lugar dos reais (nada pessoal em imagem pública).
    var demoApps = false

    init(model: LiveModel) { self.model = model }

    func start() {
        stop()
        feed()
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.feed() }
        }
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func feed() {
        let now = Date()
        let s = sampler.sample()
        if now.timeIntervalSince(lastTemp) >= 10 || temps == nil {
            lastTemp = now
            temps = sensors.read()
        }
        var h: [Panel: String] = [.cpu: Fmt.percent(s.cpu)]
        h[.gpu] = s.gpu.map { Fmt.percent($0) } ?? "–"
        h[.memory] = s.pressure.map { Fmt.percent($0.percent) } ?? "\(Fmt.gb(s.ramUsed)) GB"
        h[.network] = s.netDown + s.netUp < 1_000 ? L("Idle") : "↓ \(Fmt.speed(s.netDown))  ↑ \(Fmt.speed(s.netUp))"
        let disk = Fmt.freeSpace()
        if let disk { h[.disk] = L("%@ GB free", Fmt.gb(disk.free)) }
        if let chip = temps?.chip { h[.sensors] = Fmt.degrees(chip) }
        let battery = BatteryReader.read()
        if let battery { h[.battery] = "\(battery.percent)%" }
        if now.timeIntervalSince(lastSlow) >= 10 {
            lastSlow = now
            let devices = BluetoothReader.read()
            model.setSlow(bluetooth: devices, addresses: AddressReader.read())
            if !devices.isEmpty { h[.bluetooth] = L("%d connected", devices.count) }
        } else if !model.bluetooth.isEmpty {
            h[.bluetooth] = L("%d connected", model.bluetooth.count)
        }
        model.setExtras(battery: battery, temps: temps, disk: disk,
                        memory: model.selection == .memory ? MemoryComposition.read() : nil)
        model.update(s, headlines: h)
        sampleApps(now)
    }

    /// Apps só são lidos quando o painel mostrado precisa deles; depois de um tempo parado, a primeira
    /// leitura volta a ser só base (a CPU é a diferença entre duas leituras).
    private func sampleApps(_ now: Date) {
        guard model.wantsApps else { return }
        if demoApps {
            model.setApps(Self.demoUsage, ready: true)
            model.setTraffic(Self.demoTraffic)
            return
        }
        let gap = now.timeIntervalSince(lastApps)
        lastApps = now
        model.setApps(procs.sample(), ready: gap < 8)
        guard model.wantsTraffic, !netReading else { return }
        if now.timeIntervalSince(lastTraffic) > 8 { procs.resetTraffic() }
        lastTraffic = now
        netReading = true
        Task.detached {
            let rows = Nettop.read()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.netReading = false
                if let t = self.procs.traffic(from: rows) { self.model.setTraffic(t) }
            }
        }
    }

    private static func appPath(_ name: String) -> String? {
        ["/Applications/\(name).app", "/System/Applications/\(name).app",
         "/System/Cryptexes/App/System/Applications/\(name).app"].first { FileManager.default.fileExists(atPath: $0) }
    }

    private static var demoUsage: [AppUsage] {
        func app(_ n: String, mem: Double, cpu: Double, dr: Double, dw: Double, w: Double) -> AppUsage {
            AppUsage(name: n, bundlePath: appPath(n), memory: UInt64(mem * 1_073_741_824), cpu: cpu,
                     diskRead: dr, diskWrite: dw, watts: w)
        }
        return [app("Safari", mem: 2.4, cpu: 38, dr: 120_000, dw: 40_000, w: 2.1),
                app("Messages", mem: 3.1, cpu: 24, dr: 900_000, dw: 2_400_000, w: 1.6),
                app("Mail", mem: 0.6, cpu: 9, dr: 20_000, dw: 80_000, w: 0.4),
                app("Photos", mem: 1.2, cpu: 6, dr: 3_000_000, dw: 200_000, w: 0.7),
                app("Music", mem: 0.5, cpu: 4, dr: 50_000, dw: 10_000, w: 0.3),
                app("Notes", mem: 0.3, cpu: 1.5, dr: 5_000, dw: 12_000, w: 0.1),
                app("Calendar", mem: 0.25, cpu: 0.6, dr: 2_000, dw: 3_000, w: 0.05)]
    }

    private static var demoTraffic: [AppTraffic] {
        [AppTraffic(name: "Safari", bundlePath: appPath("Safari"), down: 1_450_000, up: 90_000),
         AppTraffic(name: "Mail", bundlePath: appPath("Mail"), down: 220_000, up: 18_000),
         AppTraffic(name: "Music", bundlePath: appPath("Music"), down: 160_000, up: 4_000),
         AppTraffic(name: "Photos", bundlePath: appPath("Photos"), down: 30_000, up: 410_000)]
    }
}
