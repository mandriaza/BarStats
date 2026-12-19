import Foundation

// Histórico de métricas (núcleo, sem interface): amostras, anel em camadas, persistência em JSON
// e frases de resumo. Use sempre na mesma thread (a principal), como o MetricsSampler.

/// Métrica que dá para consultar numa série.
enum Metric: String, CaseIterable, Sendable {
    case cpu, gpu, ramUsed, pressure, netDown, netUp, diskRead, diskWrite, chipTemp, battery, batteryPower
}

/// Uma leitura instantânea, como o app a produz a cada ciclo.
struct HistorySample: Codable, Sendable, Equatable {
    var date: Date
    var cpu: Double            // % 0...100
    var gpu: Double?           // %
    var ramUsed: UInt64        // bytes
    var pressure: Double       // % de pressão da memória
    var netDown: Double        // B/s
    var netUp: Double          // B/s
    var diskRead: Double       // B/s
    var diskWrite: Double      // B/s
    var chipTemp: Double?      // °C
    var battery: Double?       // % de carga (nil sem bateria)
    var batteryPower: Double?  // W: positivo carregando, negativo descarregando
    var topApp: String?        // app com mais CPU no instante

    init(date: Date, cpu: Double, gpu: Double? = nil, ramUsed: UInt64, pressure: Double,
         netDown: Double, netUp: Double, diskRead: Double, diskWrite: Double,
         chipTemp: Double? = nil, topApp: String? = nil, battery: Double? = nil, batteryPower: Double? = nil) {
        self.date = date; self.cpu = cpu; self.gpu = gpu; self.ramUsed = ramUsed
        self.pressure = pressure; self.netDown = netDown; self.netUp = netUp
        self.diskRead = diskRead; self.diskWrite = diskWrite
        self.chipTemp = chipTemp; self.topApp = topApp
        self.battery = battery; self.batteryPower = batteryPower
    }

    /// Monta a amostra a partir da fotografia do sistema.
    init(snapshot s: SystemSnapshot, date: Date = Date(), chipTemp: Double? = nil, topApp: String? = nil,
         battery: Double? = nil, batteryPower: Double? = nil) {
        self.init(date: date, cpu: s.cpu, gpu: s.gpu, ramUsed: s.ramUsed, pressure: s.pressure?.percent ?? 0,
                  netDown: s.netDown, netUp: s.netUp, diskRead: s.diskRead, diskWrite: s.diskWrite,
                  chipTemp: chipTemp, topApp: topApp, battery: battery, batteryPower: batteryPower)
    }
}

/// Registro guardado no anel: uma amostra (n = 1) ou a média de `n` amostras de um intervalo.
/// Chaves curtas no JSON para o arquivo ficar pequeno.
struct HistoryRecord: Codable, Sendable, Equatable {
    var t: Int                 // segundos desde 1970 (início do intervalo)
    var n: Int                 // quantas amostras a média representa
    var cpu: Double
    var cpuPeak: Double        // maior CPU entre as amostras do intervalo
    var gpu: Double?
    var ram: Double
    var pres: Double
    var down: Double
    var up: Double
    var dr: Double
    var dw: Double
    var temp: Double?
    var bat: Double?           // % de carga
    var bw: Double?            // W (positivo carregando)
    var app: String?           // app da amostra com maior CPU do intervalo
    /// Nomes de app maiores que isto são cortados (mantém o arquivo abaixo de 1 MB mesmo no pior caso).
    static let maxAppName = 30
    /// Resolução da camada de onde veio (não vai para o arquivo).
    var step: TimeInterval = 10

    enum CodingKeys: String, CodingKey {
        case t, n, cpu, cpuPeak = "cp", gpu, ram, pres, down, up, dr, dw, temp, bat, bw, app
    }

    var date: Date { Date(timeIntervalSince1970: TimeInterval(t)) }

    init(_ s: HistorySample) {
        func r1(_ v: Double) -> Double { v.isFinite ? (v * 10).rounded() / 10 : 0 }
        func r0(_ v: Double) -> Double { v.isFinite ? v.rounded() : 0 }
        t = Int(s.date.timeIntervalSince1970); n = 1
        cpu = r1(s.cpu); cpuPeak = cpu
        gpu = s.gpu.map(r1); ram = Double(s.ramUsed); pres = r1(s.pressure)
        down = r0(s.netDown); up = r0(s.netUp); dr = r0(s.diskRead); dw = r0(s.diskWrite)
        temp = s.chipTemp.map(r1); bat = s.battery.map(r0); bw = s.batteryPower.map(r1); app = s.topApp.map { String($0.prefix(HistoryRecord.maxAppName)) }
    }

    func value(_ m: Metric) -> Double? {
        switch m {
        case .cpu: return cpu
        case .gpu: return gpu
        case .ramUsed: return ram
        case .pressure: return pres
        case .netDown: return down
        case .netUp: return up
        case .diskRead: return dr
        case .diskWrite: return dw
        case .chipTemp: return temp
        case .battery: return bat
        case .batteryPower: return bw
        }
    }

    /// Valores finitos? (defesa contra arquivo adulterado)
    fileprivate var isSane: Bool {
        [cpu, cpuPeak, ram, pres, down, up, dr, dw].allSatisfy { $0.isFinite }
            && (gpu?.isFinite ?? true) && (temp?.isFinite ?? true) && (bat?.isFinite ?? true) && (bw?.isFinite ?? true) && n >= 1
            && t >= 0 && t <= 4_102_444_800 // 2100: evita estouro de aritmética com arquivo adulterado
    }

    /// Média ponderada por `n`; opcionais ignoram nil; pico de CPU é o máximo; o app é o da maior CPU.
    /// Observação: para campos opcionais o peso é `n` do registro, mesmo que parte das amostras
    /// dele fosse nil (erro pequeno, só em registros que já misturam nil e valor).
    static func merged(_ a: HistoryRecord, _ b: HistoryRecord, at t: Int, step: TimeInterval) -> HistoryRecord {
        let wa = Double(a.n), wb = Double(b.n), w = wa + wb
        func avg(_ x: Double, _ y: Double) -> Double { ((x * wa + y * wb) / w * 10).rounded() / 10 }
        func avgInt(_ x: Double, _ y: Double) -> Double { ((x * wa + y * wb) / w).rounded() }
        func opt(_ x: Double?, _ y: Double?) -> Double? {
            switch (x, y) {
            case (nil, nil): return nil
            case let (x?, nil): return x
            case let (nil, y?): return y
            case let (x?, y?): return avg(x, y)
            }
        }
        var r = a
        r.t = t; r.n = a.n + b.n; r.step = step
        r.cpu = avg(a.cpu, b.cpu); r.cpuPeak = max(a.cpuPeak, b.cpuPeak)
        r.gpu = opt(a.gpu, b.gpu); r.pres = avg(a.pres, b.pres); r.temp = opt(a.temp, b.temp); r.bat = opt(a.bat, b.bat); r.bw = opt(a.bw, b.bw)
        r.ram = avgInt(a.ram, b.ram)
        r.down = avgInt(a.down, b.down); r.up = avgInt(a.up, b.up)
        r.dr = avgInt(a.dr, b.dr); r.dw = avgInt(a.dw, b.dw)
        r.app = b.cpuPeak > a.cpuPeak ? b.app ?? a.app : a.app ?? b.app
        return r
    }
}

/// Anel em memória com resolução em camadas e persistência em JSON.
///   fina:  1 amostra a cada 10 s, últimas 6 h
///   média: média de 1 min, até 48 h
///   grossa: média de 10 min, até 30 dias
/// A redução roda em lotes (com folga) para não custar a cada amostra.
final class HistoryStore {
    struct Point: Equatable {
        let date: Date
        let value: Double
        let peak: Double?          // pico de CPU no intervalo (só na série de CPU)
        let app: String?
        let step: TimeInterval     // resolução da camada, em segundos
    }

    static let currentVersion = 1
    static let fineSpan: TimeInterval = 6 * 3600
    static let midSpan: TimeInterval = 48 * 3600
    static let coarseSpan: TimeInterval = 30 * 24 * 3600
    static let fineStep = 10, midStep = 60, coarseStep = 600
    /// Folga antes de reduzir: a camada fina pode passar um pouco de 6 h, e assim por diante.
    static let slack: TimeInterval = 600
    static let saveInterval: TimeInterval = 5 * 60
    /// Arquivo maior que isto é ignorado sem ler (o esperado fica abaixo de 1 MB).
    static let maxFileBytes = 4 * 1_048_576

    static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BarStats/history.json")
    }

    private(set) var fine: [HistoryRecord] = []
    private(set) var mid: [HistoryRecord] = []
    private(set) var coarse: [HistoryRecord] = []
    let fileURL: URL?
    private var lastSave: Date?
    private var dirty = false

    /// `fileURL` nil = só memória. Lê o arquivo (se existir) na criação.
    init(fileURL: URL? = HistoryStore.defaultURL, now: Date = Date()) {
        self.fileURL = fileURL
        load(now: now)
    }

    var count: Int { fine.count + mid.count + coarse.count }

    // MARK: - Entrada

    /// Acrescenta uma amostra. Amostras com instante igual ou anterior à última são ignoradas.
    func append(_ sample: HistorySample) {
        var r = HistoryRecord(sample)
        if let last = fine.last ?? mid.last ?? coarse.last, r.t <= last.t { return }
        r.step = TimeInterval(Self.fineStep)
        fine.append(r)
        dirty = true
        compact(now: r.t)
    }

    func clear() {
        fine = []; mid = []; coarse = []
        dirty = false
        if let url = fileURL { try? FileManager.default.removeItem(at: url) }
    }

    // MARK: - Redução

    /// Reduz o que envelheceu: fina → média (1 min) → grossa (10 min) e descarta o que passou de 30 dias.
    func compact(now: Int) {
        let nowD = TimeInterval(now)
        let fineCut = Int(nowD - Self.fineSpan)
        if let f = fine.first, TimeInterval(f.t) < nowD - Self.fineSpan - Self.slack {
            let k = fine.firstIndex { $0.t >= fineCut } ?? fine.count
            Self.absorb(fine[0..<k], into: &mid, step: Self.midStep)
            fine.removeFirst(k)
        }
        let midCut = Int(nowD - Self.midSpan)
        if let f = mid.first, TimeInterval(f.t) < nowD - Self.midSpan - Self.slack {
            let k = mid.firstIndex { $0.t >= midCut } ?? mid.count
            Self.absorb(mid[0..<k], into: &coarse, step: Self.coarseStep)
            mid.removeFirst(k)
        }
        let coarseCut = Int(nowD - Self.coarseSpan)
        if let f = coarse.first, TimeInterval(f.t) < nowD - Self.coarseSpan - Self.slack {
            coarse.removeFirst(coarse.firstIndex { $0.t >= coarseCut } ?? coarse.count)
        }
    }

    private static func absorb(_ items: ArraySlice<HistoryRecord>, into target: inout [HistoryRecord], step: Int) {
        for var r in items {
            let bucket = r.t - ((r.t % step) + step) % step
            if let last = target.last, last.t == bucket {
                target[target.count - 1] = .merged(last, r, at: bucket, step: TimeInterval(step))
            } else {
                r.t = bucket; r.step = TimeInterval(step)
                target.append(r)
            }
        }
    }

    // MARK: - Consulta

    /// Registros dos últimos `last` segundos (já na resolução de cada camada), em ordem de tempo.
    func records(last: TimeInterval, now: Date = Date()) -> [HistoryRecord] {
        let from = Int(now.timeIntervalSince1970 - last)
        func tail(_ a: [HistoryRecord]) -> ArraySlice<HistoryRecord> {
            // busca binária do primeiro com t + step > from (intervalo ainda toca a janela)
            var lo = 0, hi = a.count
            while lo < hi {
                let m = (lo + hi) / 2
                if a[m].t + Int(a[m].step) > from { hi = m } else { lo = m + 1 }
            }
            return a[lo...]
        }
        return Array(tail(coarse)) + Array(tail(mid)) + Array(tail(fine))
    }

    /// Série de uma métrica; pontos sem valor (GPU/temperatura ausentes) ficam de fora.
    func series(for metric: Metric, last: TimeInterval, now: Date = Date()) -> [Point] {
        records(last: last, now: now).compactMap { r in
            guard let v = r.value(metric) else { return nil }
            return Point(date: r.date, value: v, peak: metric == .cpu ? r.cpuPeak : nil, app: r.app, step: r.step)
        }
    }

    // MARK: - Persistência

    private struct FileModel: Codable {
        var version: Int
        var fine: [HistoryRecord]
        var mid: [HistoryRecord]
        var coarse: [HistoryRecord]
    }

    /// Dados JSON do estado atual (compacto).
    func encoded() -> Data? {
        try? JSONEncoder().encode(FileModel(version: Self.currentVersion, fine: fine, mid: mid, coarse: coarse))
    }

    /// Grava de forma atômica (arquivo temporário + troca). Retorna false se falhou.
    @discardableResult
    func save(now: Date = Date()) -> Bool {
        guard let url = fileURL, count > 0, let data = encoded() else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            // O arquivo guarda nomes de apps (comportamento de uso): só o usuário lê.
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            lastSave = now; dirty = false
            return true
        } catch { return false }
    }

    /// Grava só se há mudança e passaram 5 min desde a última gravação. Chame a cada ciclo.
    @discardableResult
    func saveIfDue(now: Date = Date()) -> Bool {
        guard dirty else { return false }
        if let last = lastSave, now.timeIntervalSince(last) < Self.saveInterval { return false }
        return save(now: now)
    }

    /// Leitura tolerante: ausente, corrompido, grande demais ou de outra versão = histórico vazio.
    private func load(now: Date) {
        lastSave = now // não regrava logo depois de abrir
        guard let url = fileURL,
              let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int,
              size <= Self.maxFileBytes,
              let data = try? Data(contentsOf: url),
              let model = try? JSONDecoder().decode(FileModel.self, from: data),
              model.version == Self.currentVersion else { return }
        func clean(_ a: [HistoryRecord], step: Int, cap: Int) -> [HistoryRecord] {
            // Descarta também datas no futuro (relógio errado): senão as amostras novas seriam ignoradas.
            let limit = Int(now.timeIntervalSince1970) + 300
            var out = a.filter { $0.isSane && $0.t <= limit }
            for i in out.indices { out[i].step = TimeInterval(step) }
            out.sort { $0.t < $1.t }
            return Array(out.suffix(cap))
        }
        fine = clean(model.fine, step: Self.fineStep, cap: 2 * 3600 * 6 / Self.fineStep)
        mid = clean(model.mid, step: Self.midStep, cap: 48 * 60 + 120)
        coarse = clean(model.coarse, step: Self.coarseStep, cap: 30 * 24 * 6 + 24)
        compact(now: Int(now.timeIntervalSince1970))
    }
}

// MARK: - Resumo em frases

/// Procura o que vale contar num período e escreve em linguagem simples.
enum HistoryInsights {
    enum Finding: Equatable {
        case highCPU(from: Date, to: Date, app: String?)
        case criticalPressure(minutes: Int)
        case chipPeak(celsius: Int, at: Date)
    }

    struct Thresholds {
        var cpu = 80.0
        var cpuMinDuration: TimeInterval = 5 * 60
        var pressure = 80.0          // % a partir do qual a pressão conta como crítica
        var pressureMinMinutes = 2
        var chip = 80.0              // °C
    }

    /// Achados, na ordem: CPU, memória, chip.
    static func findings(in records: [HistoryRecord], thresholds t: Thresholds = Thresholds()) -> [Finding] {
        var result: [Finding] = []
        // Maior janela contínua com CPU média >= limite (intervalo entre registros até 3 passos).
        var best: (start: Int, end: Int, apps: [String: Int])?
        var cur: (start: Int, end: Int, apps: [String: Int])?
        func close() {
            if let c = cur, best == nil || c.end - c.start > best!.end - best!.start { best = c }
            cur = nil
        }
        for r in records {
            let end = r.t + Int(r.step)
            if r.cpu >= t.cpu {
                if let c = cur, Double(r.t - c.end) <= 2 * r.step {
                    cur!.end = end
                } else {
                    close(); cur = (r.t, end, [:])
                }
                if let a = r.app { cur!.apps[a, default: 0] += r.n }
            } else if cur != nil, Double(r.t - cur!.end) > 2 * r.step {
                close()
            }
        }
        close()
        if let b = best, TimeInterval(b.end - b.start) >= t.cpuMinDuration {
            let app = b.apps.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
            result.append(.highCPU(from: Date(timeIntervalSince1970: TimeInterval(b.start)),
                                   to: Date(timeIntervalSince1970: TimeInterval(b.end)), app: app))
        }
        let critical = records.filter { $0.pres >= t.pressure }.reduce(0.0) { $0 + $1.step }
        if Int(critical / 60) >= t.pressureMinMinutes { result.append(.criticalPressure(minutes: Int(critical / 60))) }
        if let hot = records.filter({ ($0.temp ?? 0) >= t.chip }).max(by: { ($0.temp ?? 0) < ($1.temp ?? 0) }),
           let temp = hot.temp {
            result.append(.chipPeak(celsius: Int(temp.rounded()), at: hot.date))
        }
        return result
    }

    /// Hora na localidade do usuário; inclui o dia da semana quando não é o mesmo dia de `reference`.
    static func clock(_ date: Date, reference: Date, locale: Locale = .autoupdatingCurrent,
                      calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.calendar = calendar
        f.setLocalizedDateFormatFromTemplate(calendar.isDate(date, inSameDayAs: reference) ? "jm" : "Ejm")
        return f.string(from: date)
    }

    static func text(for finding: Finding, now: Date, locale: Locale = .autoupdatingCurrent) -> String {
        switch finding {
        case let .highCPU(from, to, app):
            let a = clock(from, reference: now, locale: locale), b = clock(to, reference: now, locale: locale)
            if let app {
                return String(format: L("CPU stayed above 80%% from %@ to %@, mostly because of %@."),
                              locale: locale, a, b, app)
            }
            return String(format: L("CPU stayed above 80%% from %@ to %@."), locale: locale, a, b)
        case let .criticalPressure(minutes):
            return String(format: L("Memory pressure was critical for %d min."), locale: locale, Int32(minutes))
        case let .chipPeak(celsius, at):
            return String(format: L("The chip peaked at %d °C at %@."), locale: locale,
                          Int32(celsius), clock(at, reference: now, locale: locale))
        }
    }

    static var neutral: String { L("Nothing unusual in this period.") }

    /// Frases do período (nunca vazio: sem achados, devolve a frase neutra).
    static func lines(for store: HistoryStore, last: TimeInterval, now: Date = Date(),
                      locale: Locale = .autoupdatingCurrent, thresholds: Thresholds = Thresholds()) -> [String] {
        let found = findings(in: store.records(last: last, now: now), thresholds: thresholds)
        return found.isEmpty ? [neutral] : found.map { text(for: $0, now: now, locale: locale) }
    }
}
