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
