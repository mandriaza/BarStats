import Foundation

/// Decide quando avisar sobre pressão crítica: avisa ao entrar em crítica, repete no máximo
/// a cada `repeatInterval` enquanto continuar crítica e recomeça depois que voltar ao normal.
/// O nível "aviso" não reinicia a regra, para a pressão oscilando não gerar avisos repetidos.
struct AlertPolicy {
    var repeatInterval: TimeInterval = 10 * 60
    private var lastAlert: Date?

    mutating func reset() {
        lastAlert = nil
    }

    mutating func shouldNotify(level: MemoryPressure.Level, at now: Date) -> Bool {
        switch level {
        case .normal:
            lastAlert = nil
            return false
        case .warning:
            return false
        case .critical:
            if let last = lastAlert, now.timeIntervalSince(last) < repeatInterval { return false }
            lastAlert = now
            return true
        }
    }
}

/// Avisa quando um valor (por exemplo, o uso de CPU) fica no limite ou acima dele de forma contínua
/// por `duration`. Quedas curtas (até `tolerance`) não zeram a contagem, porque a CPU oscila.
/// Depois de avisar, repete no máximo a cada `repeatInterval` enquanto continuar alto.
struct SustainedAlertPolicy {
    var threshold: Double
    var duration: TimeInterval
    var repeatInterval: TimeInterval = 30 * 60
    var tolerance: TimeInterval = 30
    /// Intervalo sem leituras (Mac dormindo, por exemplo) que quebra a continuidade.
    var maxGap: TimeInterval = 60
    private var since: Date?
    private var belowSince: Date?
    private var lastSample: Date?
    private var lastAlert: Date?

    init(threshold: Double, duration: TimeInterval) {
        self.threshold = threshold
        self.duration = duration
    }

    mutating func reset() {
        since = nil
        belowSince = nil
        lastAlert = nil
    }

    mutating func shouldNotify(value: Double, at now: Date) -> Bool {
        defer { lastSample = now }
        if let last = lastSample, now.timeIntervalSince(last) > maxGap {
            since = nil
            belowSince = nil
        }
        if value < threshold {
            if belowSince == nil { belowSince = now }
            if let below = belowSince, now.timeIntervalSince(below) > tolerance { reset() }
            return false
        }
        belowSince = nil
        if since == nil { since = now }
        guard let start = since, now.timeIntervalSince(start) >= duration else { return false }
        if let last = lastAlert, now.timeIntervalSince(last) < repeatInterval { return false }
        lastAlert = now
        return true
    }
}

/// Avisa quando o espaço livre cai abaixo do limite, no máximo a cada `repeatInterval`,
/// e recomeça quando o espaço volta ao normal.
struct LowSpaceAlertPolicy {
    var limitBytes: UInt64
    var repeatInterval: TimeInterval = 6 * 60 * 60
    private var lastAlert: Date?

    init(limitBytes: UInt64) {
        self.limitBytes = limitBytes
    }

    mutating func reset() {
        lastAlert = nil
    }

    mutating func shouldNotify(freeBytes: UInt64, at now: Date) -> Bool {
        guard freeBytes < limitBytes else {
            lastAlert = nil
            return false
        }
        if let last = lastAlert, now.timeIntervalSince(last) < repeatInterval { return false }
        lastAlert = now
        return true
    }
}
