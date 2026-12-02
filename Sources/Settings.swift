import Foundation

/// Espaço entre os indicadores na barra de menus.
enum Spacing: String, CaseIterable {
    case compact
    case normal

    var separator: String {
        switch self {
        case .compact: " "
        case .normal: "  "
        }
    }
}

/// Opções do app, guardadas no UserDefaults. Os valores padrão reproduzem a barra da versão 1.1.
@MainActor
final class Settings {
    private enum Key {
        static let showCPU = "mostrarCPU"
        static let showGPU = "mostrarGPU"
        static let showPressure = "mostrarPressao"
        static let colorPressure = "colorirPressao"
        static let spacing = "espacamento"
        static let interval = "intervalo"
        static let alertCritical = "avisarPressaoCritica"
    }

    /// Intervalos de atualização oferecidos, em segundos.
    static let intervals: [Double] = [1, 2, 5, 10]
    static let defaultInterval: Double = 2

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.showCPU: true,
            Key.showGPU: true,
            Key.showPressure: true,
            Key.colorPressure: true,
            Key.spacing: Spacing.normal.rawValue,
            Key.interval: Settings.defaultInterval,
            Key.alertCritical: false,
        ])
    }

    var showCPU: Bool {
        get { defaults.bool(forKey: Key.showCPU) }
        set { defaults.set(newValue, forKey: Key.showCPU) }
    }

    var showGPU: Bool {
        get { defaults.bool(forKey: Key.showGPU) }
        set { defaults.set(newValue, forKey: Key.showGPU) }
    }

    var showPressure: Bool {
        get { defaults.bool(forKey: Key.showPressure) }
        set { defaults.set(newValue, forKey: Key.showPressure) }
    }

    var colorPressure: Bool {
        get { defaults.bool(forKey: Key.colorPressure) }
        set { defaults.set(newValue, forKey: Key.colorPressure) }
    }

    var spacing: Spacing {
        get { Spacing(rawValue: defaults.string(forKey: Key.spacing) ?? "") ?? .normal }
        set { defaults.set(newValue.rawValue, forKey: Key.spacing) }
    }

    /// Intervalo entre leituras, em segundos; valores fora da lista voltam ao padrão.
    var interval: Double {
        get {
            let v = defaults.double(forKey: Key.interval)
            return Settings.intervals.contains(v) ? v : Settings.defaultInterval
        }
        set { defaults.set(newValue, forKey: Key.interval) }
    }

    var alertCritical: Bool {
        get { defaults.bool(forKey: Key.alertCritical) }
        set { defaults.set(newValue, forKey: Key.alertCritical) }
    }
}
