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

/// Como cada indicador aparece na barra: texto (`CPU 12%`) ou mini medidor com ponteiro.
enum BarStyle: String, CaseIterable {
    case text
    case gauge
}

/// Opções do app, guardadas no UserDefaults. Os valores padrão reproduzem a barra da versão 1.1.
@MainActor
final class Settings {
    private enum Key {
        static let showCPU = "mostrarCPU"
        static let showGPU = "mostrarGPU"
        static let showPressure = "mostrarPressao"
        static let showNetwork = "mostrarRede"
        static let showLabels = "mostrarRotulos"
        static let colorPressure = "colorirPressao"
        static let spacing = "espacamento"
        static let interval = "intervalo"
        static let alertCritical = "avisarPressaoCritica"
        static let style = "estilo"
        static let gaugeShowsNumber = "mostrarNumeroMedidor"
        static let gaugeColored = "medidorColorido"
        static let animateNumbers = "animarNumeros"
        static let animatePointer = "animarPonteiro"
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
            Key.showNetwork: true,
            Key.showLabels: true,
            Key.colorPressure: true,
            Key.spacing: Spacing.normal.rawValue,
            Key.interval: Settings.defaultInterval,
            Key.alertCritical: false,
            Key.style: BarStyle.text.rawValue,
            Key.gaugeShowsNumber: true,
            Key.gaugeColored: true,
            Key.animateNumbers: true,
            Key.animatePointer: true,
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

    var showNetwork: Bool {
        get { defaults.bool(forKey: Key.showNetwork) }
        set { defaults.set(newValue, forKey: Key.showNetwork) }
    }

    /// Mostra os rótulos (CPU, GPU, PRES) antes de cada valor; desligado, a barra fica só com os números.
    var showLabels: Bool {
        get { defaults.bool(forKey: Key.showLabels) }
        set { defaults.set(newValue, forKey: Key.showLabels) }
    }

    var colorPressure: Bool {
        get { defaults.bool(forKey: Key.colorPressure) }
        set { defaults.set(newValue, forKey: Key.colorPressure) }
    }

    var spacing: Spacing {
        get { Spacing(rawValue: defaults.string(forKey: Key.spacing) ?? "") ?? .normal }
        set { defaults.set(newValue.rawValue, forKey: Key.spacing) }
    }

    var style: BarStyle {
        get { BarStyle(rawValue: defaults.string(forKey: Key.style) ?? "") ?? .text }
        set { defaults.set(newValue.rawValue, forKey: Key.style) }
    }

    var gaugeShowsNumber: Bool {
        get { defaults.bool(forKey: Key.gaugeShowsNumber) }
        set { defaults.set(newValue, forKey: Key.gaugeShowsNumber) }
    }

    var gaugeColored: Bool {
        get { defaults.bool(forKey: Key.gaugeColored) }
        set { defaults.set(newValue, forKey: Key.gaugeColored) }
    }

    /// Os números contam de um valor ao outro (14, 15, 16...) em vez de trocar de uma vez.
    var animateNumbers: Bool {
        get { defaults.bool(forKey: Key.animateNumbers) }
        set { defaults.set(newValue, forKey: Key.animateNumbers) }
    }

    /// O ponteiro do medidor desliza até o novo valor; desligado, ele salta a cada leitura (gasta menos CPU).
    var animatePointer: Bool {
        get { defaults.bool(forKey: Key.animatePointer) }
        set { defaults.set(newValue, forKey: Key.animatePointer) }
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
