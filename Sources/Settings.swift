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
        static let showTemperature = "mostrarTemperatura"
        static let alertTemp = "alertaTemperatura"
        static let alertCPU = "alertaCPU"
        static let alertDiskGB = "alertaDiscoGB"
        static let style = "estilo"
        static let gaugeShowsNumber = "mostrarNumeroMedidor"
        static let gaugeColored = "medidorColorido"
        static let animateNumbers = "animarNumeros"
        static let animatePointer = "animarPonteiro"
        static let keepHistory = "guardarHistorico"
        static let appsPerList = "appsPorLista"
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
            Key.showTemperature: false,
            Key.alertTemp: 0,
            Key.alertCPU: 0,
            Key.alertDiskGB: 0,
            Key.style: BarStyle.text.rawValue,
            Key.gaugeShowsNumber: true,
            Key.gaugeColored: true,
            Key.animateNumbers: true,
            Key.animatePointer: true,
            Key.keepHistory: true,
            Key.appsPerList: Settings.defaultAppsPerList,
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

    /// Quantos apps cada lista mostra (HIG, Menus: menu curto). Padrão 5; 10 para quem quer mais.
    static let appsPerListOptions = [5, 10]
    static let defaultAppsPerList = 5

    var appsPerList: Int {
        get {
            let v = defaults.integer(forKey: Key.appsPerList)
            return Settings.appsPerListOptions.contains(v) ? v : Settings.defaultAppsPerList
        }
        set { defaults.set(newValue, forKey: Key.appsPerList) }
    }

    /// Opções do alerta de chip quente: (°C, minutos). O macOS começa a reduzir o desempenho perto de 100 °C.
    static let tempAlertOptions: [(celsius: Double, minutes: Int)] = [(85, 3), (90, 3), (95, 1)]

    /// Mostrar a temperatura do chip na barra (desligado de início: ler sensores custa alguns ms).
    var showTemperature: Bool {
        get { defaults.bool(forKey: Key.showTemperature) }
        set { defaults.set(newValue, forKey: Key.showTemperature) }
    }

    /// Opção escolhida do alerta de temperatura: 0 = desligado, n = `tempAlertOptions[n - 1]`.
    var alertTemp: Int {
        get { min(max(defaults.integer(forKey: Key.alertTemp), 0), Settings.tempAlertOptions.count) }
        set { defaults.set(newValue, forKey: Key.alertTemp) }
    }

    /// Opções do alerta de CPU alta contínua: (limite em %, minutos).
    static let cpuAlertOptions: [(percent: Double, minutes: Int)] = [(70, 5), (80, 5), (90, 5), (90, 10)]
    /// Opções do alerta de pouco espaço livre, em GB.
    static let diskAlertOptions: [Int] = [5, 10, 20, 50]

    /// Opção escolhida do alerta de CPU: 0 = desligado, n = `cpuAlertOptions[n - 1]`.
    var alertCPU: Int {
        get { min(max(defaults.integer(forKey: Key.alertCPU), 0), Settings.cpuAlertOptions.count) }
        set { defaults.set(newValue, forKey: Key.alertCPU) }
    }

    /// Limite do alerta de espaço livre em GB; 0 = desligado.
    var alertDiskGB: Int {
        get { Settings.diskAlertOptions.contains(defaults.integer(forKey: Key.alertDiskGB))
            ? defaults.integer(forKey: Key.alertDiskGB) : 0 }
        set { defaults.set(newValue, forKey: Key.alertDiskGB) }
    }

    /// Guarda o histórico de métricas (amostra a cada 10 s, arquivo local). Ligado de início.
    var keepHistory: Bool {
        get { defaults.bool(forKey: Key.keepHistory) }
        set { defaults.set(newValue, forKey: Key.keepHistory) }
    }

    var alertCritical: Bool {
        get { defaults.bool(forKey: Key.alertCritical) }
        set { defaults.set(newValue, forKey: Key.alertCritical) }
    }
}
