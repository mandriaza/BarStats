import AppKit
import ServiceManagement

// MARK: - Ponto de entrada

@main
struct BarStatsApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // sem ícone no Dock (reforça o LSUIElement)
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

// MARK: - Delegate / barra de menus

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let sampler = MetricsSampler()
    private var statusItem: NSStatusItem?
    private var timer: Timer?

    private let cpuItem = NSMenuItem(title: "CPU: –", action: nil, keyEquivalent: "")
    private let gpuItem = NSMenuItem(title: "GPU: –", action: nil, keyEquivalent: "")
    private let ramItem = NSMenuItem(title: "Memória: –", action: nil, keyEquivalent: "")
    private let pressureItem = NSMenuItem(title: "Pressão da memória: –", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Abrir ao iniciar o Mac", action: nil, keyEquivalent: "")

    private let barFont = NSFont.monospacedDigitSystemFont(
        ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
    private let ptBR = Locale(identifier: "pt_BR")

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Na primeira execução, já ativa "Abrir ao iniciar o Mac" (dá para desligar no menu).
        let chave = "inicioAutomaticoConfigurado"
        if !UserDefaults.standard.bool(forKey: chave) {
            try? InicioAutomatico.setEnabled(true)
            UserDefaults.standard.set(true, forKey: chave)
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.font = barFont
        item.menu = buildMenu()
        statusItem = item

        refresh()

        let t = Timer(timeInterval: 2.0, target: self, selector: #selector(tick(_:)),
                      userInfo: nil, repeats: true)
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common) // continua atualizando com o menu aberto
        timer = t
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    // MARK: Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        for item in [cpuItem, gpuItem, ramItem, pressureItem] {
            item.isEnabled = false
            menu.addItem(item)
        }
        menu.addItem(.separator())

        loginItem.target = self
        loginItem.action = #selector(toggleLoginItem(_:))
        menu.addItem(loginItem)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Sair", action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]
        menu.addItem(quit)

        updateLoginItemState()
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateLoginItemState()
    }

    private func updateLoginItemState() {
        loginItem.state = InicioAutomatico.isEnabled ? .on : .off
    }

    @objc private func toggleLoginItem(_ sender: NSMenuItem) {
        let enable = !InicioAutomatico.isEnabled
        do {
            try InicioAutomatico.setEnabled(enable)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Não foi possível alterar \"Abrir ao iniciar o Mac\""
            alert.informativeText = error.localizedDescription
            NSApp.activate()
            alert.runModal()
        }
        updateLoginItemState()
    }

    // MARK: Atualização

    @objc private func tick(_ timer: Timer) {
        refresh()
    }

    private func refresh() {
        let s = sampler.sample()

        let gpuBar = s.gpu.map { "\(pct($0))%" } ?? "–"
        let text = "CPU \(pct(s.cpu))%  GPU \(gpuBar)  "
        let title = NSMutableAttributedString(string: text, attributes: [.font: barFont])
        let pressureText = s.pressure.map { "PRES \(pct($0.percent))%" } ?? "PRES –"
        var pressureAttrs: [NSAttributedString.Key: Any] = [.font: barFont]
        if let p = s.pressure {
            pressureAttrs[.foregroundColor] = color(for: p.level)
        }
        title.append(NSAttributedString(string: pressureText, attributes: pressureAttrs))
        statusItem?.button?.attributedTitle = title

        cpuItem.title = "CPU: \(pct(s.cpu))%"
        gpuItem.title = s.gpu.map { "GPU: \(pct($0))%" } ?? "GPU: indisponível"
        ramItem.title = "Memória: \(gb(s.ramUsed)) GB de \(gb(s.ramTotal)) GB usados"
        pressureItem.title = s.pressure.map { "Pressão da memória: \(pct($0.percent))% (\(name(for: $0.level)))" }
            ?? "Pressão da memória: indisponível"
    }

    private func color(for level: MemoryPressure.Level) -> NSColor {
        switch level {
        case .normal: .systemGreen
        case .warning: .systemYellow
        case .critical: .systemRed
        }
    }

    private func name(for level: MemoryPressure.Level) -> String {
        switch level {
        case .normal: "normal"
        case .warning: "aviso"
        case .critical: "crítica"
        }
    }

    private func pct(_ v: Double) -> Int {
        Int(min(max(v, 0), 100).rounded())
    }

    private func gb(_ bytes: UInt64) -> String {
        String(format: "%.1f", locale: ptBR, Double(bytes) / 1_073_741_824)
    }
}

// MARK: - Abrir ao iniciar o Mac

/// Usa `SMAppService.mainApp` (item de login moderno). Se o registro falhar,
/// recorre a um LaunchAgent em ~/Library/LaunchAgents/br.local.barstats.plist.
@MainActor
enum InicioAutomatico {
    static let label = "br.local.barstats"

    static var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    private static var agentExists: Bool {
        FileManager.default.fileExists(atPath: agentURL.path)
    }

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled || agentExists
    }

    static func setEnabled(_ enable: Bool) throws {
        let service = SMAppService.mainApp
        if enable {
            do {
                try service.register()
                switch service.status {
                case .enabled:
                    removeAgent()
                    return
                case .requiresApproval:
                    // Registrado, mas o usuário precisa aprovar em Ajustes > Itens de Início.
                    SMAppService.openSystemSettingsLoginItems()
                    return
                default:
                    break // cai no fallback
                }
            } catch {
                // cai no fallback
            }
            try installAgent()
        } else {
            if service.status != .notRegistered && service.status != .notFound {
                try service.unregister()
            }
            removeAgent()
        }
    }

    private static func installAgent() throws {
        let installed = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications/BarStats.app/Contents/MacOS/BarStats").path
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [installed],
            "RunAtLoad": true,
            "ProcessType": "Interactive",
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try FileManager.default.createDirectory(
            at: agentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: agentURL, options: .atomic)
    }

    private static func removeAgent() {
        if agentExists {
            try? FileManager.default.removeItem(at: agentURL)
        }
    }
}
