import AppKit
import ServiceManagement

// MARK: - Ponto de entrada

@main
struct BarStatsApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        // Modo de teste: imprime o menu no terminal e sai, sem item na barra nem janela.
        if CommandLine.arguments.contains("--dump-menu") {
            print(delegate.dumpMenu())
            exit(0)
        }
        // Grava cada painel da janela em claro e escuro, com a janela atrás das outras.
        if let i = CommandLine.arguments.firstIndex(of: "--capture"), i + 1 < CommandLine.arguments.count {
            let folder = URL(fileURLWithPath: CommandLine.arguments[i + 1])
            exit(MainWindowController.capture(to: folder, settings: delegate.settings, history: AppDelegate.syntheticHistory()) ? 0 : 1)
        }
        // Desenha o cabeçalho do menu em PNG (claro e escuro), sem abrir nada na tela.
        if let i = CommandLine.arguments.firstIndex(of: "--render-header"), i + 1 < CommandLine.arguments.count {
            let ok = delegate.renderHeader(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
            print(ok ? "OK" : "ERRO")
            exit(ok ? 0 : 1)
        }
        // Reproduz sem tela o cenário em que a lista reordena com o submenu de uma linha aberto.
        if CommandLine.arguments.contains("--test-rows") {
            let lines = delegate.testRowPinning()
            print(lines.joined(separator: "\n"))
            exit(lines.contains { $0.hasPrefix("FALHOU") } ? 1 : 0)
        }
        // Métricas em JSON no terminal (`--json`, com `--apps` inclui os apps que mais usam recursos).
        if CommandLine.arguments.contains("--json") {
            CLI.printJSON(includeApps: CommandLine.arguments.contains("--apps"))
            exit(0)
        }
        // Detalhe de um app no terminal (`--inspect "Nome"`): processos, threads, portas (teste sem tela).
        if let i = CommandLine.arguments.firstIndex(of: "--inspect"), i + 1 < CommandLine.arguments.count {
            let name = CommandLine.arguments[i + 1]
            let path = ["/Applications/\(name).app", "/System/Applications/\(name).app",
                        "/System/Applications/Utilities/\(name).app", "/System/Library/CoreServices/\(name).app"]
                .first { FileManager.default.fileExists(atPath: $0) }
            let r = ProcessInspector.inspect(name: name, bundlePath: path)
            print("processos \(r.processes.count), threads \(r.threads), arquivos \(r.openFiles), soquetes \(r.sockets.count)")
            for p in r.processes.prefix(5) { print("  pid \(p.pid) pai \(p.parent) \(p.name) thr \(p.threads) arq \(p.openFiles)") }
            for s in r.sockets.prefix(8) { print("  \(s.proto) \(s.local) \(s.remote.isEmpty ? "" : "-> " + s.remote) \(s.state)") }
            exit(r.processes.isEmpty ? 1 : 0)
        }
        // Leituras da fase Telemetria total no terminal (`--probe`): teste sem tela.
        if let i = CommandLine.arguments.firstIndex(of: "--ping"), i + 1 < CommandLine.arguments.count {
            let r = Ping.once(host: CommandLine.arguments[i + 1], seq: 1)
            print(r.map { String(format: "%.1f ms", $0) } ?? "sem resposta")
            exit(r == nil ? 1 : 0)
        }
        if CommandLine.arguments.contains("--test-appalert") {
            let store = AppHistoryStore(fileURL: nil)
            let busy = AppUsage(name: "Pesado", bundlePath: nil, memory: 1, cpu: 150, diskRead: 0, diskWrite: 0, watts: 0)
            let calm = AppUsage(name: "Pesado", bundlePath: nil, memory: 1, cpu: 10, diskRead: 0, diskWrite: 0, watts: 0)
            var fired: [Int] = []
            for i in 1...13 { if !store.evaluateAlert([i == 8 ? calm : busy], threshold: 100).isEmpty { fired.append(i) } }
            let off = store.evaluateAlert([busy], threshold: 0).isEmpty
            let ok = fired == [5, 13] && off  // dispara no 5º minuto; a pausa no 8º reinicia a contagem (13º = 5º seguido)
            print(ok ? "OK appalert: disparou em \(fired)" : "ERRO appalert: \(fired) off \(off)")
            exit(ok ? 0 : 1)
        }
        if CommandLine.arguments.contains("--test-apphistory") {
            let store = AppHistoryStore(fileURL: nil)
            let now = Date()
            let a = AppUsage(name: "Teste", bundlePath: nil, memory: 100, cpu: 50, diskRead: 1000, diskWrite: 1000, watts: 2)
            for i in 0..<60 { store.record([a], elapsed: 60, now: now.addingTimeInterval(Double(i) * 60 - 3600)) }
            store.record([AppUsage(name: "Quieto", bundlePath: nil, memory: 1, cpu: 0, diskRead: 0, diskWrite: 0, watts: 0)], elapsed: 60, now: now)
            let t = store.totals(last: 86_400, now: now)
            let ok = t.count == 1 && abs(t[0].cpuSeconds - 1800) < 1 && abs(t[0].joules - 7200) < 1 && abs(t[0].disk - 7_200_000) < 1
            print(ok ? "OK apphistory: \(t[0].cpuSeconds) s de CPU, \(t[0].wattHours) Wh" : "ERRO apphistory: \(t)")
            exit(ok ? 0 : 1)
        }
        if CommandLine.arguments.contains("--probe") {
            let f = SystemFactsReader.read()
            print("sistema: \(f.model) | \(f.chip) | \(f.coresPerformance)P+\(f.coresEfficiency)E | \(f.os) | térmico \(f.thermal) | swap \(f.swapUsed)/\(f.swapTotal) | comprimida \(f.compressed) | processos \(f.processes)")
            for d in f.displays { print("tela: \(d.name) \(d.pixels) \(d.hertz)Hz \(d.scale)x") }
            for v in VolumeReader.read() { print("volume: \(v.name) \(v.format) livre \(v.free)/\(v.total) interno \(v.isInternal)") }
            for h in DiskHealthReader.read() { print("saúde: \(h.device) \(h.smart) ssd \(h.solidState) \(h.protocolName)") }
            for i in InterfaceReader.read() { print("interface: \(i.name) \(i.kind) \(i.address) up \(i.isUp) rx \(i.bytesIn) tx \(i.bytesOut)") }
            if let w = WiFiReader.read() { print("wifi: ssid \(w.ssid ?? "nil") rssi \(w.rssi) ruído \(w.noise) \(w.txRate)Mb/s canal \(w.channel) \(w.band) \(w.width) \(w.security) \(w.phy)") } else { print("wifi: nil") }
            let ps = ProcessSampler(); _ = ps.sample(); let t0 = DispatchTime.now().uptimeNanoseconds; _ = ps.sample(); print("amostra de apps: \(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6) ms")
            let gs = GPUSampler(); _ = gs.sample(); Thread.sleep(forTimeInterval: 1); let gp = gs.sample(); print("gpu por app: \(gp.prefix(4).map { "\($0.name)=\(String(format: "%.1f", $0.percent))%" })")
            let cn = ConnectionReader.read(); print("conexões: \(cn.count) apps, \(cn.reduce(0) { $0 + $1.established.count }) estabelecidas; ex.: \(cn.prefix(3).map { "\($0.name)=\($0.established.count)" })")
            let dg = DiagnosticsReader.read(); print("diagnósticos: \(dg.count) em 30 dias; ex.: \(dg.prefix(2).map { $0.process })")
            let st = StartupReader.read(); print("inicialização: \(st.count) itens, \(st.filter { $0.pid != nil }.count) rodando")
            if let p = PowerReader.read() { print("energia: adaptador \(p.adapterWatts.map(String.init) ?? "-")W V \(p.voltage ?? 0) A \(p.amperage ?? 0) temp \(p.batteryTemp ?? 0) cap \(p.designCapacity ?? 0)/\(p.maxCapacity ?? 0) W \(p.systemWatts ?? 0)") }
            exit(0)
        }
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
    let settings = Settings()
    private var statusItem: NSStatusItem?
    private var timer: Timer?

    // Apps que mais usam memória e CPU (só medidos enquanto o menu está aberto).
    private let processSampler = ProcessSampler()
    private var topTimer: Timer?
    private var mainMenu: NSMenu?
    private var memoryAppItems: [NSMenuItem] = []
    private var cpuAppItems: [NSMenuItem] = []
    private var netAppItems: [NSMenuItem] = []
    private var diskAppItems: [NSMenuItem] = []
    private var energyAppItems: [NSMenuItem] = []
    private let energyPlaceholder = NSMenuItem(title: L("Measuring…"), action: nil, keyEquivalent: "")
    private let diskPlaceholder = NSMenuItem(title: L("Measuring…"), action: nil, keyEquivalent: "")
    private let netPlaceholder = NSMenuItem(title: L("Measuring…"), action: nil, keyEquivalent: "")
    private var netReading = false // há um `nettop` em andamento
    private let cpuPlaceholder = NSMenuItem(title: L("Measuring…"), action: nil, keyEquivalent: "")
    private var iconCache: [String: NSImage] = [:]
    private static let topCount = 10

    private lazy var mainWindow = MainWindowController(settings: settings)
    private let headerView = MenuHeaderView()
    private let headerItem = NSMenuItem()
    // Linhas de texto das métricas principais: fora do menu (o cabeçalho as mostra), servem ao
    // VoiceOver e ao `--dump-menu`.
    private let cpuItem = NSMenuItem(title: "CPU: –", action: nil, keyEquivalent: "")
    private let gpuItem = NSMenuItem(title: "GPU: –", action: nil, keyEquivalent: "")
    private let ramItem = NSMenuItem(title: L("Memory: –"), action: nil, keyEquivalent: "")
    private let pressureItem = NSMenuItem(title: L("Memory pressure: –"), action: nil, keyEquivalent: "")
    private let netItem = NSMenuItem(title: L("Network: –"), action: nil, keyEquivalent: "")
    private let diskItem = NSMenuItem(title: L("Disk: –"), action: nil, keyEquivalent: "")
    private let batteryItem = NSMenuItem(title: L("Battery: –"), action: nil, keyEquivalent: "")
    private let batteryDetailItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: L("Open at login"), action: nil, keyEquivalent: "")

    private let showCPUItem = NSMenuItem(title: L("Show CPU"), action: nil, keyEquivalent: "")
    private let showGPUItem = NSMenuItem(title: L("Show GPU"), action: nil, keyEquivalent: "")
    private let showPressureItem = NSMenuItem(title: L("Show memory pressure"), action: nil, keyEquivalent: "")
    private let showNetworkItem = NSMenuItem(title: L("Show network (download and upload)"), action: nil, keyEquivalent: "")
    private let showLabelsItem = NSMenuItem(title: L("Show labels (CPU, GPU, PRESS)"), action: nil, keyEquivalent: "")
    private let colorItem = NSMenuItem(title: L("Color the pressure"), action: nil, keyEquivalent: "")
    private let gaugeNumberItem = NSMenuItem(title: L("Show number on the gauge"), action: nil, keyEquivalent: "")
    private let gaugeColorItem = NSMenuItem(title: L("Colored gauge"), action: nil, keyEquivalent: "")
    private let animateItem = NSMenuItem(title: L("Animate numbers"), action: nil, keyEquivalent: "")
    private let animatePointerItem = NSMenuItem(title: L("Animate pointer"), action: nil, keyEquivalent: "")
    private var styleItems: [NSMenuItem] = []
    private let alertItem = NSMenuItem(title: L("Notify when memory pressure is critical"), action: nil, keyEquivalent: "")
    private let testNotificationItem = NSMenuItem(title: L("Test notification"), action: nil, keyEquivalent: "")
    private var alertPolicy = AlertPolicy()
    private var cpuPolicy = SustainedAlertPolicy(threshold: 90, duration: 300)
    private var diskPolicy = LowSpaceAlertPolicy(limitBytes: 0)
    private var lastDiskCheck = Date.distantPast
    private var cpuAlertItems: [NSMenuItem] = []
    private var tempAlertItems: [NSMenuItem] = []
    private var tempPolicy = SustainedAlertPolicy(threshold: 90, duration: 180)
    private let sensors = SensorReader()
    private var lastTemps: Temperatures?
    private var lastTempRead = Date.distantPast
    private static let tempInterval: TimeInterval = 10 // com a temperatura na barra ou com alerta ligado
    private let tempItem = NSMenuItem(title: L("Temperature: –"), action: nil, keyEquivalent: "")
    private let tempDetailItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let coresItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let addressItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let bluetoothItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var lastExtras: Date?

    // Histórico: amostra a cada 10 s reaproveitando a leitura da barra. Em memória só no modo de teste.
    private var history: HistoryStore?
    private var appHistory: AppHistoryStore?
    private var historyMenu: NSMenu?
    private var lastHistorySample = Date.distantPast
    private var lastTopApp: (name: String, date: Date)?
    private static let historyInterval: TimeInterval = 10
    private static let historyWindow: TimeInterval = 24 * 3600
    private let keepHistoryItem = NSMenuItem(title: L("Keep history"), action: nil, keyEquivalent: "")
    private let clearHistoryItem = NSMenuItem(title: L("Clear history…"), action: nil, keyEquivalent: "")
    private let showTempItem = NSMenuItem(title: L("Show chip temperature"), action: nil, keyEquivalent: "")
    private var diskAlertItems: [NSMenuItem] = []
    private var intervalItems: [NSMenuItem] = []
    private var appsPerListItems: [NSMenuItem] = []
    private var spacingItems: [NSMenuItem] = []
    private var lastSnapshot: SystemSnapshot?
    private var menuIsOpen = false

    // Animação do ponteiro: ele desliza do valor anterior ao novo em vez de pular.
    private var shown: [String: Double] = [:]      // valor que o ponteiro mostra agora, por indicador
    private var animFrom: [String: Double] = [:]
    private var animTo: [String: Double] = [:]
    private var animStart = Date()
    private var animTimer: Timer?
    private var appearanceObservation: NSKeyValueObservation?
    private var renderKey = "" // resumo do que está desenhado na barra, para pular quadros iguais
    /// Quadros por segundo da animação. Cada quadro faz o macOS redesenhar o item da barra, e é
    /// isso que custa CPU (veja docs/desempenho.md); 12 ainda parece contínuo num ponteiro tão pequeno.
    private static let animationFPS: Double = 12
    /// Mudanças menores que isto (em pontos percentuais) são aplicadas direto, sem animar.
    private static let minAnimatedDelta: Double = 3

    private let barFont = NSFont.monospacedDigitSystemFont(
        ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
    /// Fonte de largura fixa para a rede: letras (B, K, M) e vírgula não têm largura de dígito
    /// na fonte da barra, e a troca de unidade (340K → 1,2M) deslocava o item.
    private let netFont = NSFont.monospacedSystemFont(
        ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
    private let numberLocale = Locale.autoupdatingCurrent

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Na primeira execução, já ativa "Abrir ao iniciar o Mac" (dá para desligar no menu).
        let chave = "inicioAutomaticoConfigurado"
        if !UserDefaults.standard.bool(forKey: chave) {
            try? InicioAutomatico.setEnabled(true)
            UserDefaults.standard.set(true, forKey: chave)
        }

        // Remonta os alertas de CPU e disco a partir do que ficou gravado.
        if settings.alertCPU > 0 {
            let o = Settings.cpuAlertOptions[settings.alertCPU - 1]
            cpuPolicy = SustainedAlertPolicy(threshold: o.percent, duration: Double(o.minutes) * 60)
        }
        diskPolicy = LowSpaceAlertPolicy(limitBytes: UInt64(settings.alertDiskGB) * 1_000_000_000)
        if settings.alertTemp > 0 {
            let o = Settings.tempAlertOptions[settings.alertTemp - 1]
            tempPolicy = SustainedAlertPolicy(threshold: o.celsius, duration: Double(o.minutes) * 60)
        }

        if settings.keepHistory { history = HistoryStore(); appHistory = AppHistoryStore() }
        else { try? FileManager.default.removeItem(at: HistoryStore.defaultURL); try? FileManager.default.removeItem(at: AppHistoryStore.defaultURL) } // desligado: não deixa arquivo antigo

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.font = barFont
        item.menu = buildMenu()
        statusItem = item
        // H8: a barra muda de aparência por tela e por papel de parede; redesenha o medidor quando mudar.
        appearanceObservation = item.button?.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.renderKey = ""
                self?.updateBar()
            }
        }

        refresh()

        scheduleTimer()
        if CommandLine.arguments.contains("--window-back") { // medição (Tools/medir.sh)
            let args = CommandLine.arguments
            let panel = args.firstIndex(of: "--window-panel").flatMap { i in args.indices.contains(i + 1) ? Panel(rawValue: args[i + 1]) : nil }
            showWindow(panel: panel, inBack: true)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        animTimer?.invalidate()
        if settings.keepHistory { history?.save(); appHistory?.flush() }
    }

    // MARK: Teste sem tela

    /// Monta o menu, faz as leituras (como se ele tivesse acabado de abrir) e devolve todos os
    /// títulos em texto. Serve para testar conteúdo, traduções e marcas sem abrir nada na tela:
    /// `BarStats.app/Contents/MacOS/BarStats --dump-menu [-AppleLanguages "(en)"]`.
    func dumpMenu() -> String {
        let menu = buildMenu()
        let first = sampler.sample()
        _ = processSampler.sample()
        processSampler.resetTraffic()
        _ = processSampler.traffic(from: Nettop.read())
        Thread.sleep(forTimeInterval: 1.5) // as listas por app comparam duas leituras
        let s = sampler.sample()
        lastSnapshot = s
        _ = first
        updateMenuItems(s)
        updateTopApps(processSampler.sample(), cpuReady: true)
        updateNetApps(processSampler.traffic(from: Nettop.read()))
        // Histórico sintético, só em memória (nunca toca o arquivo real).
        history = Self.syntheticHistory()
        populateHistoryMenu()

        var lines: [String] = []
        func walk(_ menu: NSMenu, depth: Int) {
            for item in menu.items {
                if item.isSeparatorItem { lines.append(String(repeating: "  ", count: depth) + "—"); continue }
                if item.isHidden { continue }
                if item.view is MenuHeaderView {
                    for line in headerLines { lines.append(String(repeating: "  ", count: depth) + "  [header] " + line) }
                    continue
                }
                let mark = item.state == .on ? "✓ " : "  "
                let title = (item.view is HistoryChartView ? "[chart] " : "") + (item.attributedTitle?.string ?? item.title)
                lines.append(String(repeating: "  ", count: depth) + mark + title.replacingOccurrences(of: "\t", with: "  |  "))
                if let sub = item.submenu { walk(sub, depth: depth + 1) }
            }
        }
        walk(menu, depth: 0)
        lines.insert("barra: " + barTitle(for: s).0.string, at: 0)
        return lines.joined(separator: "\n")
    }

    /// 24 h de amostras inventadas: um trecho de CPU alta (Safari) e aquecimento do chip.
    static func syntheticHistory() -> HistoryStore {
        let store = HistoryStore(fileURL: nil)
        let now = Date()
        let start = now.addingTimeInterval(-historyWindow)
        for i in 0..<(24 * 120) { // uma amostra a cada 30 s
            let t = start.addingTimeInterval(Double(i) * 30)
            let busy = t > now.addingTimeInterval(-4 * 3600) && t < now.addingTimeInterval(-3.5 * 3600)
            let wave = 0.5 + 0.5 * sin(Double(i) / 40)
            store.append(HistorySample(
                date: t, cpu: busy ? 92 : 8 + 20 * wave, ramUsed: UInt64((9 + 4 * wave) * 1_073_741_824),
                pressure: busy ? 85 : 20, netDown: 200_000 * wave + (i % 50 == 0 ? 8_000_000 : 0),
                netUp: 30_000, diskRead: 100_000, diskWrite: 500_000 * wave,
                chipTemp: busy ? 84 : 45 + 10 * wave, topApp: busy ? "Safari" : nil))
        }
        return store
    }

    func testRowPinning() -> [String] {
        var out: [String] = []
        func check(_ ok: Bool, _ text: String) { out.append((ok ? "ok: " : "FALHOU: ") + text) }
        func app(_ name: String, _ path: String, memory: UInt64) -> AppUsage {
            AppUsage(name: name, bundlePath: path, memory: memory, cpu: 0, diskRead: 0, diskWrite: 0, watts: 0)
        }
        // Nomes legíveis de processos sem app (H3 da revisão HIG).
        for (name, path, want) in [
            ("2.1.353", "/Users/x/.local/share/claude/versions/2.1.353", "claude"),
            ("com.apple.appkit.xpc.openAndSavePanelService",
             "/System/Library/Frameworks/AppKit.framework/Versions/C/XPCServices/com.apple.appkit.xpc.openAndSavePanelService.xpc/Contents/MacOS/com.apple.appkit.xpc.openAndSavePanelService",
             "openAndSavePanelService (AppKit)"),
            ("MTLCompilerService",
             "/System/Library/Frameworks/Metal.framework/Versions/A/XPCServices/MTLCompilerService.xpc/Contents/MacOS/MTLCompilerService",
             "MTLCompilerService (Metal)"),
            ("kernel_task", "/kernel_task", "kernel_task"),
            ("node", "/opt/homebrew/bin/node", "node"),
        ] {
            let got = ProcessSampler.readableName(name, path: path)
            check(got == want, "nome legível: \(name) → \(got)")
        }
        let calc = "/System/Applications/Calculator.app", notes = "/System/Applications/Notes.app"
        let menu = buildMenu()
        _ = menu
        let row = memoryAppItems[0]
        let quitItem = row.submenu!.items[0]

        updateTopApps([app("Calculadora", calc, memory: 900), app("Notas", notes, memory: 100)], cpuReady: true)
        check((row.representedObject as? RowApp)?.bundlePath == calc, "linha 1 começa com a Calculadora")
        check(quitItem.parent === row, "o item do submenu enxerga a linha como pai")
        check(rowApp(quitItem) == nil, "sem submenu aberto, nenhuma ação é aceita")

        menuWillOpen(row.submenu!)
        check(rowSubmenuOpen && pinnedRowApp?.bundlePath == calc, "ao abrir o submenu, fixa a Calculadora")
        check(rowApp(quitItem)?.bundlePath == calc, "com tudo igual, a ação vale para a Calculadora")

        updateTopApps([app("Notas", notes, memory: 900), app("Calculadora", calc, memory: 100)], cpuReady: true)
        check((row.representedObject as? RowApp)?.bundlePath == calc, "com o submenu aberto, a lista NÃO reordena")

        // Se mesmo assim a linha mudasse (falha do congelamento), a ação tem de ser recusada.
        rowSubmenuOpen = false
        updateTopApps([app("Notas", notes, memory: 900), app("Calculadora", calc, memory: 100)], cpuReady: true)
        check((row.representedObject as? RowApp)?.bundlePath == notes, "sem congelar, a linha 1 vira Notas")
        check(rowApp(quitItem) == nil, "linha mudou depois de fixar: a ação é RECUSADA (não atinge as Notas)")

        menuDidClose(row.submenu!)
        check(!rowSubmenuOpen, "ao fechar o submenu, a lista volta a atualizar")
        menuWillOpen(row.submenu!)
        check(rowApp(quitItem)?.bundlePath == notes, "reaberto, fixa as Notas e a ação vale para elas")
        return out
    }

    // MARK: Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        mainMenu = menu

        headerItem.view = headerView
        menu.addItem(headerItem)
        for item in [coresItem, addressItem, diskItem,
                     batteryItem, batteryDetailItem, tempItem, tempDetailItem, bluetoothItem] {
            item.isHidden = item === coresItem || item === addressItem || item === bluetoothItem
            item.isEnabled = false
            menu.addItem(item)
        }
        menu.addItem(.separator())

        let memoryParent = NSMenuItem(title: L("Top apps by memory"), action: nil, keyEquivalent: "")
        memoryParent.submenu = buildTopMenu(items: &memoryAppItems, placeholder: nil)
        menu.addItem(memoryParent)
        let cpuParent = NSMenuItem(title: L("Top apps by CPU"), action: nil, keyEquivalent: "")
        cpuParent.submenu = buildTopMenu(items: &cpuAppItems, placeholder: cpuPlaceholder)
        menu.addItem(cpuParent)
        let netParent = NSMenuItem(title: L("Top apps by network"), action: nil, keyEquivalent: "")
        netParent.submenu = buildTopMenu(items: &netAppItems, placeholder: netPlaceholder)
        menu.addItem(netParent)
        let diskParent = NSMenuItem(title: L("Top apps by disk"), action: nil, keyEquivalent: "")
        diskParent.submenu = buildTopMenu(items: &diskAppItems, placeholder: diskPlaceholder)
        menu.addItem(diskParent)
        let energyParent = NSMenuItem(title: L("Top apps by energy use"), action: nil, keyEquivalent: "")
        energyParent.submenu = buildTopMenu(items: &energyAppItems, placeholder: energyPlaceholder)
        menu.addItem(energyParent)
        menu.addItem(.separator())

        let historyParent = NSMenuItem(title: L("History"), action: nil, keyEquivalent: "")
        let hMenu = NSMenu()
        hMenu.autoenablesItems = false
        hMenu.delegate = self
        historyParent.submenu = hMenu
        historyMenu = hMenu
        menu.addItem(historyParent)
        menu.addItem(.separator())

        let openItem = NSMenuItem(title: L("Open BarStats…"), action: #selector(openWindow(_:)), keyEquivalent: "o")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: L("Menu bar"), action: nil, keyEquivalent: "")
        settingsItem.submenu = buildSettingsMenu()
        menu.addItem(settingsItem)

        loginItem.target = self
        loginItem.action = #selector(toggleLoginItem(_:))
        menu.addItem(loginItem)

        menu.addItem(.separator())
        let about = NSMenuItem(title: L("About BarStats"), action: #selector(showAbout(_:)), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let quit = NSMenuItem(title: L("Quit"), action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]
        menu.addItem(quit)

        updateLoginItemState()
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        if menu === historyMenu {
            populateHistoryMenu() // os gráficos só existem (e desenham) com o submenu aberto
            return
        }
        if let row = rowItem(owning: menu) {
            rowSubmenuOpen = true
            pinnedRowApp = row.representedObject as? RowApp
            return
        }
        updateLoginItemState()
        syncSettingsItems()
        if menu === mainMenu {
            menuIsOpen = true
            if let s = lastSnapshot { updateMenuItems(s) }
            startTopSampling()
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        if menu === historyMenu {
            menu.removeAllItems() // solta as views dos gráficos
            return
        }
        if rowItem(owning: menu) != nil { rowSubmenuOpen = false }
        if menu === mainMenu {
            menuIsOpen = false
            stopTopSampling()
        }
    }

    // MARK: Histórico

    private func populateHistoryMenu() {
        guard let menu = historyMenu else { return }
        menu.removeAllItems()
        func note(_ text: String) {
            let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        guard settings.keepHistory || history != nil, let history else { note(L("History is turned off")); return }
        let now = Date()
        let window = now.addingTimeInterval(-Self.historyWindow)...now
        note(L("Last 24 hours"))
        for line in HistoryInsights.lines(for: history, last: Self.historyWindow, now: now) {
            for part in HistoryChart.wrap(line, width: 46) { note("   " + part) }
        }
        menu.addItem(.separator())

        let ramTotal = lastSnapshot.map { Double($0.ramTotal) }
        func add(_ title: String, _ metric: Metric, yMax: Double? = nil, format: (Double) -> String) {
            let series = history.series(for: metric, last: Self.historyWindow, now: now)
            guard let last = series.last, let peak = series.map(\.value).max() else { return }
            let detail = L("%@ (max %@)", format(last.value), format(peak))
            let view = HistoryChartView(title: title, detail: detail,
                                        points: HistoryChart.normalize(series, window: window, yMax: yMax))
            let item = NSMenuItem(title: "\(title)  \(detail)", action: nil, keyEquivalent: "")
            item.view = view
            menu.addItem(item)
        }
        add(L("CPU"), .cpu, yMax: 100) { "\(self.pct($0))%" }
        add(L("Memory"), .ramUsed, yMax: ramTotal) { self.gb(UInt64(max(0, $0))) + " GB" }
        add(L("Network (download)"), .netDown) { self.speedText($0, padded: false) }
        add(L("Disk (write)"), .diskWrite) { self.speedText($0, padded: false) }
        add(L("Chip temperature"), .chipTemp) { L("%d °C", Int($0.rounded())) }
        if menu.items.count <= 2 { note(L("No data yet")) }
    }

    @objc private func clearHistory(_ sender: NSMenuItem) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("Clear the history?")
        alert.informativeText = L("The saved metrics will be deleted. BarStats starts recording again right away.")
        let clear = alert.addButton(withTitle: L("Clear"))
        clear.hasDestructiveAction = true
        alert.addButton(withTitle: L("Cancel"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { history?.clear(); appHistory?.clear() }
    }

    /// Chamado a cada leitura da barra; só grava uma amostra a cada 10 s, sem ler nada a mais do sistema.
    private func recordHistory(_ s: SystemSnapshot) {
        guard settings.keepHistory, let history else { return }
        let now = Date()
        guard now.timeIntervalSince(lastHistorySample) >= Self.historyInterval - 1 else { return }
        lastHistorySample = now
        // Temperatura e app só se já estão sendo medidos (barra/alerta; menu aberto): nada ligado por causa do histórico.
        let temp = (settings.showTemperature || settings.alertTemp > 0) && now.timeIntervalSince(lastTempRead) < 15
            ? lastTemps?.chip : nil
        let app = lastTopApp.flatMap { now.timeIntervalSince($0.date) < 5 ? $0.name : nil }
        let bat = BatteryReader.read()
        history.append(HistorySample(snapshot: s, date: now, chipTemp: temp, topApp: app, battery: bat.map { Double($0.percent) },
                                     batteryPower: bat.flatMap { b in b.watts.map { b.isCharging ? $0 : (b.onACPower ? 0 : -$0) } }))
        history.saveIfDue(now: now)
        appHistory?.tick(now: now)
    }

    // MARK: Apps que mais usam memória e CPU

    private func buildTopMenu(items: inout [NSMenuItem], placeholder: NSMenuItem?) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if let placeholder {
            placeholder.isEnabled = false
            menu.addItem(placeholder)
        }
        for _ in 0..<Self.topCount {
            let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            item.submenu = buildRowActionsMenu()
            item.isHidden = true
            menu.addItem(item)
            items.append(item)
        }
        return menu
    }

    /// Mede ao abrir o menu: a memória aparece na hora; a CPU, na leitura seguinte (a CPU é a
    /// diferença entre duas leituras). Depois atualiza a cada 2 s enquanto o menu ficar aberto.
    private func startTopSampling() {
        updateTopApps(processSampler.sample(), cpuReady: false)
        processSampler.resetTraffic()
        netPlaceholder.title = L("Measuring…")
        netPlaceholder.isHidden = false
        for item in netAppItems { item.isHidden = true }
        readTraffic()
        topTimer?.invalidate()
        let t = Timer(fireAt: Date().addingTimeInterval(1), interval: 2, target: self,
                      selector: #selector(topTick(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common) // roda com o menu aberto
        topTimer = t
    }

    private func stopTopSampling() {
        topTimer?.invalidate()
        topTimer = nil
    }

    @objc private func topTick(_ timer: Timer) {
        updateTopApps(processSampler.sample(), cpuReady: true)
        readTraffic()
    }

    /// O `nettop` roda fora da thread principal; o resultado volta para atualizar a lista.
    private func readTraffic() {
        guard !netReading else { return }
        netReading = true
        Task.detached {
            let rows = Nettop.read()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.netReading = false
                guard self.menuIsOpen else { return }
                self.updateNetApps(self.processSampler.traffic(from: rows))
            }
        }
    }

    private func updateNetApps(_ traffic: [AppTraffic]?) {
        guard !rowSubmenuOpen, let traffic else { return } // primeira leitura: só serve de base
        let busy = traffic.filter { $0.total >= 100 }.sorted { $0.total > $1.total }.prefix(settings.appsPerList)
        netPlaceholder.title = L("No app using the network")
        netPlaceholder.isHidden = !busy.isEmpty
        let rows = Array(busy)
        for (i, item) in netAppItems.enumerated() {
            guard i < rows.count else {
                item.isHidden = true
                continue
            }
            let app = rows[i]
            setRow(item, name: app.name,
                   value: "↓ \(speedText(app.down, padded: false))  ↑ \(speedText(app.up, padded: false))")
            setActions(item, name: app.name, bundlePath: app.bundlePath)
            item.image = icon(for: app.bundlePath)
            item.isHidden = false
        }
    }

    private func updateTopApps(_ apps: [AppUsage], cpuReady: Bool) {
        if cpuReady, let top = apps.max(by: { $0.cpu < $1.cpu }), top.cpu >= 1 { lastTopApp = (top.name, Date()) }
        guard !rowSubmenuOpen else { return }
        let byMemory = apps.sorted { $0.memory > $1.memory }.prefix(settings.appsPerList)
        fill(memoryAppItems, with: Array(byMemory)) { memoryText($0.memory) }

        let busy = apps.filter { $0.cpu >= 0.1 }.sorted { $0.cpu > $1.cpu }.prefix(settings.appsPerList)
        cpuPlaceholder.title = cpuReady ? L("No app with relevant usage") : L("Measuring…")
        cpuPlaceholder.isHidden = cpuReady && !busy.isEmpty
        fill(cpuAppItems, with: cpuReady ? Array(busy) : []) { "\(pct($0.cpu))%" }

        let hungry = apps.filter { $0.watts >= 0.05 }.sorted { $0.watts > $1.watts }.prefix(settings.appsPerList)
        energyPlaceholder.title = cpuReady ? L("No app using energy") : L("Measuring…")
        energyPlaceholder.isHidden = cpuReady && !hungry.isEmpty
        fill(energyAppItems, with: cpuReady ? Array(hungry) : []) { wattsText($0.watts) }

        let active = apps.filter { $0.disk >= 1_000 }.sorted { $0.disk > $1.disk }.prefix(settings.appsPerList)
        diskPlaceholder.title = cpuReady ? L("No app using the disk") : L("Measuring…")
        diskPlaceholder.isHidden = cpuReady && !active.isEmpty
        fill(diskAppItems, with: cpuReady ? Array(active) : []) {
            "↓ \(speedText($0.diskRead, padded: false))  ↑ \(speedText($0.diskWrite, padded: false))"
        }
    }

    /// Título de uma linha das listas: nome à esquerda, valor alinhado à direita.
    private func setRow(_ item: NSMenuItem, name: String, value: String, tabAt: CGFloat = 330) {
        let tabs = NSMutableParagraphStyle()
        tabs.tabStops = [NSTextTab(textAlignment: .right, location: tabAt, options: [:])]
        let attributes: [NSAttributedString.Key: Any] = [
            .paragraphStyle: tabs, .font: NSFont.menuFont(ofSize: 0),
        ]
        let shortName = name.count > 28 ? String(name.prefix(27)) + "…" : name
        item.attributedTitle = NSAttributedString(string: "\(shortName)\t\(value)", attributes: attributes)
    }

    private func fill(_ items: [NSMenuItem], with apps: [AppUsage], value: (AppUsage) -> String) {
        for (i, item) in items.enumerated() {
            guard i < apps.count else {
                item.isHidden = true
                continue
            }
            let app = apps[i]
            setRow(item, name: app.name, value: value(app), tabAt: 250)
            setActions(item, name: app.name, bundlePath: app.bundlePath)
            item.image = icon(for: app.bundlePath)
            item.isHidden = false
        }
    }

    private func icon(for bundlePath: String?) -> NSImage? {
        guard let bundlePath else { return nil }
        if let cached = iconCache[bundlePath] { return cached }
        // Teto simples: o cache só guarda apps que já apareceram nas listas; ao passar de 64, recomeça.
        if iconCache.count >= 64 { iconCache.removeAll(keepingCapacity: true) }
        let icon = NSWorkspace.shared.icon(forFile: bundlePath)
        icon.size = NSSize(width: 16, height: 16)
        iconCache[bundlePath] = icon
        return icon
    }

    private func memoryText(_ bytes: UInt64) -> String {
        bytes >= 1_073_741_824 ? "\(gb(bytes)) GB" : "\(bytes / 1_048_576) MB"
    }

    // MARK: Ações nos apps das listas

    /// O que a linha guarda em representedObject; o submenu lê de `sender.parent`.
    private struct RowApp { let name: String; let bundlePath: String? }

    /// Enquanto o submenu de uma linha está aberto a lista fica parada (senão ela reordena a cada
    /// 2 s e o clique cairia em outro app) e o app da linha fica fixado aqui, na hora da abertura.
    private var rowSubmenuOpen = false
    private var pinnedRowApp: RowApp?

    /// A linha dona deste menu, se ele for o submenu de ações de uma linha de app.
    private func rowItem(owning menu: NSMenu) -> NSMenuItem? {
        menu.supermenu?.items.first { $0.submenu === menu && $0.representedObject is RowApp }
    }

    private func buildRowActionsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        for (title, action) in [(L("Quit"), #selector(rowQuit(_:))),
                                (L("Force quit…"), #selector(rowForceQuit(_:))),
                                (L("Show in Finder"), #selector(rowShowInFinder(_:))),
                                (L("Open Activity Monitor"), #selector(rowOpenActivityMonitor(_:)))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        return menu
    }

    /// Guarda o app na linha e mostra só as ações permitidas para ele.
    private func setActions(_ row: NSMenuItem, name: String, bundlePath: String?) {
        row.representedObject = RowApp(name: name, bundlePath: bundlePath)
        let bundleID = bundlePath.flatMap { Bundle(path: $0)?.bundleIdentifier }
        let allowed = AppActions.allowed(bundlePath: bundlePath, bundleID: bundleID,
                                         ownBundleID: Bundle.main.bundleIdentifier,
                                         ownBundlePath: Bundle.main.bundlePath)
        guard let items = row.submenu?.items, items.count == 4 else { return }
        for (item, action) in zip(items, AppActions.Action.allCases) { item.isHidden = !allowed.contains(action) }
    }

    /// App da linha cujo submenu contém `sender`; nil se não puder ser encerrado.
    private func rowApp(_ sender: NSMenuItem) -> RowApp? {
        // O app fixado ao abrir o submenu e o da linha têm de ser o mesmo; se divergirem, recusa.
        guard let app = pinnedRowApp, let path = app.bundlePath,
              let live = sender.parent?.representedObject as? RowApp, live.bundlePath == path else { return nil }
        let bundleID = Bundle(path: path)?.bundleIdentifier
        let ok = AppActions.allowed(bundlePath: path, bundleID: bundleID, ownBundleID: Bundle.main.bundleIdentifier,
                                    ownBundlePath: Bundle.main.bundlePath)
        return ok.contains(.quit) ? app : nil
    }

    @objc private func rowQuit(_ sender: NSMenuItem) {
        guard let app = rowApp(sender), let path = app.bundlePath else { return }
        AppActions.quit(bundlePath: path)
    }

    @objc private func rowForceQuit(_ sender: NSMenuItem) {
        guard let app = rowApp(sender), let path = app.bundlePath else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("Force quit “%@”?", app.name)
        alert.informativeText = L("Unsaved work in this app will be lost.")
        let force = alert.addButton(withTitle: L("Force Quit"))
        force.hasDestructiveAction = true
        alert.addButton(withTitle: L("Cancel"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { AppActions.forceQuit(bundlePath: path) }
    }

    @objc private func rowShowInFinder(_ sender: NSMenuItem) {
        guard let app = rowApp(sender), let path = app.bundlePath else { return }
        AppActions.showInFinder(bundlePath: path)
    }

    @objc private func rowOpenActivityMonitor(_ sender: NSMenuItem) {
        AppActions.openActivityMonitor()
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
            alert.messageText = L("Could not change “Open at login”")
            alert.informativeText = error.localizedDescription
            NSApp.activate()
            alert.runModal()
        }
        updateLoginItemState()
    }

    // MARK: Configurações

    private func buildSettingsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        for item in [showCPUItem, showGPUItem, showPressureItem, showNetworkItem] {
            item.target = self
            item.action = #selector(toggleSetting(_:))
            menu.addItem(item)
        }
        menu.addItem(.separator())

        let styleParent = NSMenuItem(title: L("Style"), action: nil, keyEquivalent: "")
        let styleMenu = NSMenu()
        styleMenu.autoenablesItems = false
        for option in BarStyle.allCases {
            let item = NSMenuItem(title: option == .gauge ? L("Gauge") : L("Text (numbers only)"),
                                  action: #selector(chooseStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            styleMenu.addItem(item)
            styleItems.append(item)
        }
        styleParent.submenu = styleMenu
        menu.addItem(styleParent)
        menu.addItem(.separator())
        let more = NSMenuItem(title: L("All Settings…"), action: #selector(openSettingsWindow(_:)), keyEquivalent: ",")
        more.target = self
        menu.addItem(more)

        syncSettingsItems()
        return menu
    }

    private func buildAlertsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        alertItem.target = self
        alertItem.action = #selector(toggleAlert(_:))
        menu.addItem(alertItem)

        let cpuParent = NSMenuItem(title: L("High CPU for several minutes"), action: nil, keyEquivalent: "")
        let cpuMenu = NSMenu()
        cpuMenu.autoenablesItems = false
        let cpuTitles = [L("Off")] + Settings.cpuAlertOptions.map { L("From %d%% for %d min", Int($0.percent), $0.minutes) }
        for (i, title) in cpuTitles.enumerated() {
            let item = NSMenuItem(title: title, action: #selector(chooseCPUAlert(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = i
            cpuMenu.addItem(item)
            cpuAlertItems.append(item)
        }
        cpuParent.submenu = cpuMenu
        menu.addItem(cpuParent)

        let tempParent = NSMenuItem(title: L("Hot chip"), action: nil, keyEquivalent: "")
        let tempMenu = NSMenu()
        tempMenu.autoenablesItems = false
        let tempTitles = [L("Off")] + Settings.tempAlertOptions.map { L("From %d °C for %d min", Int($0.celsius), $0.minutes) }
        for (i, title) in tempTitles.enumerated() {
            let item = NSMenuItem(title: title, action: #selector(chooseTempAlert(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = i
            tempMenu.addItem(item)
            tempAlertItems.append(item)
        }
        tempParent.submenu = tempMenu
        menu.addItem(tempParent)

        let diskParent = NSMenuItem(title: L("Low free disk space"), action: nil, keyEquivalent: "")
        let diskMenu = NSMenu()
        diskMenu.autoenablesItems = false
        let diskTitles = [L("Off")] + Settings.diskAlertOptions.map { L("Less than %d GB free", $0) }
        for (i, title) in diskTitles.enumerated() {
            let item = NSMenuItem(title: title, action: #selector(chooseDiskAlert(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = i
            diskMenu.addItem(item)
            diskAlertItems.append(item)
        }
        diskParent.submenu = diskMenu
        menu.addItem(diskParent)

        menu.addItem(.separator())
        testNotificationItem.target = self
        testNotificationItem.action = #selector(testNotification(_:))
        menu.addItem(testNotificationItem)
        return menu
    }

    /// Marca os itens conforme as opções. O último indicador ligado fica desabilitado,
    /// para a barra nunca ficar vazia.
    private func syncSettingsItems() {
        showCPUItem.state = settings.showCPU ? .on : .off
        showGPUItem.state = settings.showGPU ? .on : .off
        showPressureItem.state = settings.showPressure ? .on : .off
        showNetworkItem.state = settings.showNetwork ? .on : .off
        colorItem.state = settings.colorPressure ? .on : .off
        showTempItem.state = settings.showTemperature ? .on : .off
        keepHistoryItem.state = settings.keepHistory ? .on : .off

        let indicators = [(showCPUItem, settings.showCPU), (showGPUItem, settings.showGPU),
                          (showPressureItem, settings.showPressure), (showNetworkItem, settings.showNetwork)]
        let onlyOne = indicators.filter { $0.1 }.count == 1
        for (item, isOn) in indicators {
            item.isEnabled = !(onlyOne && isOn)
        }
        colorItem.isEnabled = settings.showPressure
        alertItem.state = settings.alertCritical ? .on : .off
        for (i, item) in cpuAlertItems.enumerated() { item.state = i == settings.alertCPU ? .on : .off }
        for (i, item) in tempAlertItems.enumerated() { item.state = i == settings.alertTemp ? .on : .off }
        let diskIndex = Settings.diskAlertOptions.firstIndex(of: settings.alertDiskGB).map { $0 + 1 } ?? 0
        for (i, item) in diskAlertItems.enumerated() { item.state = i == diskIndex ? .on : .off }

        showLabelsItem.state = settings.showLabels ? .on : .off
        gaugeNumberItem.state = settings.gaugeShowsNumber ? .on : .off
        gaugeColorItem.state = settings.gaugeColored ? .on : .off
        animateItem.state = settings.animateNumbers ? .on : .off
        animatePointerItem.state = settings.animatePointer ? .on : .off
        animatePointerItem.isEnabled = settings.style == .gauge
        gaugeNumberItem.isEnabled = settings.style == .gauge
        gaugeColorItem.isEnabled = settings.style == .gauge
        for item in styleItems {
            item.state = (item.representedObject as? String) == settings.style.rawValue ? .on : .off
        }

        for item in appsPerListItems {
            item.state = (item.representedObject as? Int) == settings.appsPerList ? .on : .off
        }
        for item in intervalItems {
            item.state = (item.representedObject as? Double) == settings.interval ? .on : .off
        }
        for item in spacingItems {
            item.state = (item.representedObject as? String) == settings.spacing.rawValue ? .on : .off
        }
    }

    @objc private func toggleSetting(_ sender: NSMenuItem) {
        switch sender {
        case showCPUItem: settings.showCPU.toggle()
        case showGPUItem: settings.showGPU.toggle()
        case showPressureItem: settings.showPressure.toggle()
        case showNetworkItem: settings.showNetwork.toggle()
        case showTempItem:
            settings.showTemperature.toggle()
            lastTempRead = .distantPast // lê já na próxima atualização
        case keepHistoryItem:
            settings.keepHistory.toggle()
            if settings.keepHistory {
                appHistory = AppHistoryStore()
                history = HistoryStore()
            } else { // desligado: para de amostrar e apaga o arquivo
                history?.clear()
                history = nil
                appHistory?.clear(); appHistory = nil
                try? FileManager.default.removeItem(at: HistoryStore.defaultURL)
            }
        case colorItem: settings.colorPressure.toggle()
        case showLabelsItem: settings.showLabels.toggle()
        case gaugeNumberItem: settings.gaugeShowsNumber.toggle()
        case gaugeColorItem: settings.gaugeColored.toggle()
        case animateItem: settings.animateNumbers.toggle()
        case animatePointerItem: settings.animatePointer.toggle()
        default: return
        }
        syncSettingsItems()
        updateBar()
    }

    @objc private func chooseStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let option = BarStyle(rawValue: raw) else { return }
        settings.style = option
        syncSettingsItems()
        updateBar()
    }

    @objc private func toggleAlert(_ sender: NSMenuItem) {
        if settings.alertCritical {
            settings.alertCritical = false
            syncSettingsItems()
            return
        }
        Task { @MainActor in
            if await Notifier.authorize() {
                settings.alertCritical = true
                alertPolicy.reset()
            } else {
                showNotificationsDisabledAlert()
            }
            syncSettingsItems()
        }
    }

    /// Liga um alerta só se o macOS deixar notificar; senão mostra como ativar e mantém desligado.
    private func enableAlert(_ apply: @escaping @MainActor () -> Void, done: @escaping @MainActor () -> Void = {}) {
        Task { @MainActor in
            if await Notifier.authorize() {
                apply()
            } else {
                showNotificationsDisabledAlert()
            }
            syncSettingsItems()
            done()
        }
    }

    @objc private func chooseCPUAlert(_ sender: NSMenuItem) {
        guard let option = sender.representedObject as? Int else { return }
        applyCPUAlert(option) {}
    }

    private func applyCPUAlert(_ option: Int, done: @escaping @MainActor () -> Void) {
        let apply: @MainActor () -> Void = { [self] in
            settings.alertCPU = option
            cpuPolicy.reset()
            if option > 0 {
                let o = Settings.cpuAlertOptions[option - 1]
                cpuPolicy = SustainedAlertPolicy(threshold: o.percent, duration: Double(o.minutes) * 60)
            }
        }
        if option == 0 { apply(); syncSettingsItems(); done() } else { enableAlert(apply, done: done) }
    }

    @objc private func chooseDiskAlert(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int else { return }
        applyDiskAlert(index) {}
    }

    private func applyDiskAlert(_ index: Int, done: @escaping @MainActor () -> Void) {
        let gb = index == 0 ? 0 : Settings.diskAlertOptions[index - 1]
        let apply: @MainActor () -> Void = { [self] in
            settings.alertDiskGB = gb
            diskPolicy = LowSpaceAlertPolicy(limitBytes: UInt64(gb) * 1_000_000_000)
            lastDiskCheck = .distantPast // confere já na próxima leitura
        }
        if gb == 0 { apply(); syncSettingsItems(); done() } else { enableAlert(apply, done: done) }
    }

    @objc private func chooseTempAlert(_ sender: NSMenuItem) {
        guard let option = sender.representedObject as? Int else { return }
        applyTempAlert(option) {}
    }

    private func applyTempAlert(_ option: Int, done: @escaping @MainActor () -> Void) {
        let apply: @MainActor () -> Void = { [self] in
            settings.alertTemp = option
            if option > 0 {
                let o = Settings.tempAlertOptions[option - 1]
                tempPolicy = SustainedAlertPolicy(threshold: o.celsius, duration: Double(o.minutes) * 60)
                lastTempRead = .distantPast
            }
            tempPolicy.reset()
        }
        if option == 0 { apply(); syncSettingsItems(); done() } else { enableAlert(apply, done: done) }
    }

    /// Lê os sensores de tempos em tempos, só se algo precisar (barra ou alerta), e confere o alerta.
    private func sampleTemperature() {
        guard settings.showTemperature || settings.alertTemp > 0 else { return }
        let now = Date()
        guard now.timeIntervalSince(lastTempRead) >= Self.tempInterval else { return }
        lastTempRead = now
        lastTemps = sensors.read()
        let option = settings.alertTemp
        guard option > 0, let chip = lastTemps?.chipMax,
              tempPolicy.shouldNotify(value: chip, at: now) else { return }
        let o = Settings.tempAlertOptions[option - 1]
        let value = Int(chip.rounded())
        Task { @MainActor in
            await Notifier.send(
                title: L("Chip running hot"),
                body: L("The chip has been at %d °C for %d minutes. Close heavy apps and keep the vents clear.",
                        value, o.minutes))
        }
    }

    /// CPU alta contínua: avisa depois do tempo escolhido acima do limite.
    private func checkCPUAlert(_ cpu: Double) {
        let option = settings.alertCPU
        guard option > 0, cpuPolicy.shouldNotify(value: cpu, at: Date()) else { return }
        let o = Settings.cpuAlertOptions[option - 1]
        Task { @MainActor in
            await Notifier.send(
                title: L("High CPU for %d minutes", o.minutes),
                body: L("Usage is at %d%%. Open the BarStats menu to see which apps use the most CPU.", pct(cpu)))
        }
    }

    /// Espaço livre: confere uma vez por minuto (não precisa de mais, e a leitura do volume é mais cara).
    private func checkDiskAlert() {
        let gb = settings.alertDiskGB
        let now = Date()
        guard gb > 0, now.timeIntervalSince(lastDiskCheck) >= 60 else { return }
        lastDiskCheck = now
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey]
        guard let free = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys)
            .volumeAvailableCapacityForImportantUsage, free >= 0 else { return }
        diskPolicy.limitBytes = UInt64(gb) * 1_000_000_000
        guard diskPolicy.shouldNotify(freeBytes: UInt64(free), at: now) else { return }
        let text = "\(self.gb(UInt64(free))) GB"
        Task { @MainActor in
            await Notifier.send(
                title: L("Low free disk space"),
                body: L("%@ left. Free up space so your Mac does not slow down.", text))
        }
    }

    @objc private func testNotification(_ sender: NSMenuItem) {
        Task { @MainActor in
            let ok = await Notifier.send(
                title: L("BarStats: test"),
                body: L("This is how you will be notified when one of the alerts you turned on fires."))
            if !ok { showNotificationsDisabledAlert() }
        }
    }

    private func showNotificationsDisabledAlert() {
        let alert = NSAlert()
        alert.messageText = L("BarStats notifications are turned off")
        alert.informativeText = L("Turn them on in System Settings › Notifications › BarStats.")
        NSApp.activate()
        alert.runModal()
    }

    private func checkCriticalAlert(_ pressure: MemoryPressure?) {
        guard settings.alertCritical, let pressure,
              alertPolicy.shouldNotify(level: pressure.level, at: Date()) else { return }
        let percent = pct(pressure.percent)
        Task { @MainActor in
            await Notifier.send(
                title: L("Critical memory pressure"),
                body: L("Pressure is at %d%%. Close heavy apps to avoid slowdowns.", percent))
        }
    }

    @objc private func chooseAppsPerList(_ sender: NSMenuItem) {
        guard let count = sender.representedObject as? Int else { return }
        settings.appsPerList = count
        syncSettingsItems()
    }

    @objc private func chooseInterval(_ sender: NSMenuItem) {
        guard let seconds = sender.representedObject as? Double else { return }
        settings.interval = seconds
        scheduleTimer()
        syncSettingsItems()
    }

    @objc private func chooseSpacing(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let option = Spacing(rawValue: raw) else { return }
        settings.spacing = option
        syncSettingsItems()
        updateBar()
    }

    // MARK: Atualização

    /// (Re)cria o timer com o intervalo das configurações.
    private func scheduleTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: settings.interval, target: self, selector: #selector(tick(_:)),
                      userInfo: nil, repeats: true)
        t.tolerance = settings.interval * 0.1
        RunLoop.main.add(t, forMode: .common) // continua atualizando com o menu aberto
        timer = t
    }

    /// Atualiza o título da barra. Com `force: false`, pula o redesenho se nada visível mudou
    /// (mesmo número, mesmo ângulo do ponteiro): cada redesenho custa caro ao macOS.
    private func updateBar(force: Bool = true) {
        guard let s = lastSnapshot else { return }
        let (title, key) = barTitle(for: s)
        if !force && key == renderKey { return }
        renderKey = key
        statusItem?.button?.attributedTitle = title
        statusItem?.button?.setAccessibilityLabel(accessibilityText(for: s))
    }

    /// O que o VoiceOver lê no item da barra: os mesmos indicadores ligados, em frase (no modo
    /// medidor a barra só tem desenhos, e as setas da rede não são lidas).
    private func accessibilityText(for s: SystemSnapshot) -> String {
        var parts: [String] = []
        if settings.showCPU { parts.append(L("CPU %d%%", pct(s.cpu))) }
        if settings.showGPU, let gpu = s.gpu { parts.append(L("GPU %d%%", pct(gpu))) }
        if settings.showPressure, let p = s.pressure { parts.append(L("Memory pressure %d%%", pct(p.percent))) }
        if settings.showNetwork {
            parts.append(L("Download %@, upload %@", speedText(s.netDown, padded: false), speedText(s.netUp, padded: false)))
        }
        if settings.showTemperature, let chip = lastTemps?.chip {
            parts.append(L("Chip temperature %d degrees", Int(chip.rounded())))
        }
        return (["BarStats"] + parts).joined(separator: ", ")
    }

    @objc private func tick(_ timer: Timer) {
        refresh()
    }

    // MARK: Janela

    @objc private func openWindow(_ sender: NSMenuItem) {
        showWindow(panel: nil)
    }

    /// Abre a janela (no painel pedido) e liga os ajustes dela ao app.
    private func showWindow(panel: Panel?, inBack: Bool = false) {
        if !mainWindow.isOpen {
            let model = mainWindow.model
            model.history = { [weak self] in self?.history }
            model.appHistory = { [weak self] in self?.appHistory }
            wireSettingsBridge(model.bridge)
        }
        mainWindow.show(panel: panel, inBack: inBack)
    }

    @objc func openSettingsWindow(_ sender: NSMenuItem) {
        showWindow(panel: .settings)
    }

    private func wireSettingsBridge(_ b: SettingsBridge) {
        b.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case .bar, .appsPerList: break
            case .interval: scheduleTimer()
            case .temperature: lastTempRead = .distantPast
            case .history:
                if settings.keepHistory { history = HistoryStore() } else {
                    history?.clear()
                    history = nil
                    try? FileManager.default.removeItem(at: HistoryStore.defaultURL)
                }
                mainWindow.model.historyRevision += 1
            }
            syncSettingsItems()
            if event == .bar || event == .temperature { updateBar() }
        }
        b.setCriticalAlert = { [weak self] on in
            guard let self else { return }
            if !on { settings.alertCritical = false; syncSettingsItems(); b.refresh(); return }
            Task { @MainActor in
                if await Notifier.authorize() { self.settings.alertCritical = true; self.alertPolicy.reset() }
                else { self.showNotificationsDisabledAlert() }
                self.syncSettingsItems(); b.refresh()
            }
        }
        b.setCPUAlert = { [weak self] option in self?.applyCPUAlert(option) { b.refresh() } }
        b.setDiskAlert = { [weak self] index in self?.applyDiskAlert(index) { b.refresh() } }
        b.setTempAlert = { [weak self] option in self?.applyTempAlert(option) { b.refresh() } }
        b.sendTest = { [weak self] in self?.testNotification(NSMenuItem()) }
        b.clearHistory = { [weak self] in
            guard let self else { return }
            self.clearHistory(NSMenuItem())
            self.mainWindow.model.historyRevision += 1
        }
    }

    @objc private func showAbout(_ sender: NSMenuItem) {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    // MARK: Animação do ponteiro

    private func needleTargets(_ s: SystemSnapshot) -> [String: Double] {
        var targets = ["CPU": s.cpu]
        if let gpu = s.gpu { targets["GPU"] = gpu }
        if let pressure = s.pressure { targets["PRES"] = pressure.percent }
        return targets
    }

    /// Começa a deslizar o ponteiro até a nova leitura. Sem medidor, ou na primeira leitura,
    /// o valor é aplicado direto (sem animar nem gastar timer).
    private func startNeedleAnimation(to s: SystemSnapshot) {
        let targets = needleTargets(s)
        let animatesPointer = settings.style == .gauge && settings.animatePointer
        // "Reduzir movimento" (Acessibilidade) vale acima das opções do app: valor direto, sem animar.
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard animatesPointer || settings.animateNumbers, !reduceMotion, !shown.isEmpty else {
            animTimer?.invalidate()
            animTimer = nil
            shown = targets
            return
        }
        // Só anima o que mudou de forma visível; o resto já parte do valor final.
        var from = shown
        for (key, to) in targets where abs(to - (from[key] ?? to)) < Self.minAnimatedDelta {
            from[key] = to
        }
        guard targets.contains(where: { $0.value != (from[$0.key] ?? $0.value) }) else {
            animTimer?.invalidate()
            animTimer = nil
            shown = targets
            return
        }
        animFrom = from
        animTo = targets
        animStart = Date()
        guard animTimer == nil else { return }
        let t = Timer(timeInterval: 1.0 / Self.animationFPS, target: self, selector: #selector(animationTick(_:)),
                      userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        animTimer = t
    }

    @objc private func animationTick(_ timer: Timer) {
        let duration = min(0.6, settings.interval * 0.4)
        let t = min(Date().timeIntervalSince(animStart) / duration, 1)
        let eased = t * t * (3 - 2 * t) // começa e termina devagar
        var next: [String: Double] = [:]
        for (key, to) in animTo {
            let from = animFrom[key] ?? to
            next[key] = from + (to - from) * eased
        }
        shown = next
        updateBar(force: false)
        if t >= 1 {
            animTimer?.invalidate()
            animTimer = nil
        }
    }

    private func refresh() {
        let s = sampler.sample()

        lastSnapshot = s
        startNeedleAnimation(to: s)
        updateBar(force: false)
        checkCriticalAlert(s.pressure)
        sampleTemperature()
        checkCPUAlert(s.cpu)
        checkDiskAlert()
        recordHistory(s)
        if menuIsOpen { updateMenuItems(s) }
    }

    /// Linhas de detalhe do menu. Só são atualizadas com o menu aberto (e ao abrir).
    private func updateMenuItems(_ s: SystemSnapshot) {
        cpuItem.title = "CPU: \(pct(s.cpu))%"
        updateCores(s.cores)
        updateExtraItems()
        gpuItem.title = s.gpu.map { "GPU: \(pct($0))%" } ?? L("GPU: unavailable")
        ramItem.title = L("Memory: %@ GB of %@ GB used", gb(s.ramUsed), gb(s.ramTotal))
        pressureItem.title = s.pressure.map { L("Memory pressure: %d%% (%@)", pct($0.percent), name(for: $0.level)) }
            ?? L("Memory pressure: unavailable")
        updateBatteryItems()
        updateTemperatureItems()
        diskItem.title = L("Disk: ↓ %@  ↑ %@", speedText(s.diskRead, padded: false), speedText(s.diskWrite, padded: false))
            + freeDiskText()
        netItem.title = L("Network: ↓ %@  ↑ %@", speedText(s.netDown, padded: false), speedText(s.netUp, padded: false))
        headerView.blocks = headerBlocks(for: s)
        headerView.summary = headerLines.joined(separator: ", ")
    }

    private var headerLines: [String] { [cpuItem, gpuItem, ramItem, pressureItem, netItem].map(\.title) }

    /// Blocos do cabeçalho: CPU, GPU, memória (anel = pressão) e rede.
    private func headerBlocks(for s: SystemSnapshot) -> [HeaderBlock] {
        var blocks: [HeaderBlock] = []
        blocks.append(HeaderBlock(title: "CPU", value: "\(pct(s.cpu))%",
                                  fraction: s.cpu / 100, color: MenuHeaderView.color(forPercent: s.cpu), symbol: "cpu"))
        if let g = s.gpu {
            blocks.append(HeaderBlock(title: "GPU", value: "\(pct(g))%", fraction: g / 100,
                                      color: MenuHeaderView.color(forPercent: g), symbol: "cube"))
        } else {
            blocks.append(HeaderBlock(title: "GPU", value: "–", fraction: 0, symbol: "cube", quiet: true))
        }
        let ramText = gb(s.ramUsed) + " GB"
        if let p = s.pressure {
            blocks.append(HeaderBlock(title: L("Memory"), value: "\(pct(p.percent))%", detail: ramText,
                                      fraction: p.percent / 100, color: color(for: p.level), symbol: "memorychip"))
        } else {
            let f = s.ramTotal > 0 ? Double(s.ramUsed) / Double(s.ramTotal) : 0
            blocks.append(HeaderBlock(title: L("Memory"), value: "\(gb(s.ramUsed)) GB", detail: ramText,
                                      fraction: f, color: MenuHeaderView.color(forPercent: f * 100), symbol: "memorychip"))
        }
        let idle = s.netDown + s.netUp < 1_000
        blocks.append(HeaderBlock(title: L("Network"), value: "",
                                  lines: idle ? [L("Idle")] : ["↓ " + speedText(s.netDown, padded: false),
                                                               "↑ " + speedText(s.netUp, padded: false)],
                                  fraction: nil, symbol: "network", quiet: idle))
        return blocks
    }

    /// `--render-header <pasta>`: grava cabecalho.png e cabecalho-alerta.png (claro em cima, escuro embaixo).
    func renderHeader(to folder: URL) -> Bool {
        let cores = (0..<10).map { CoreLoad(percent: Double($0 * 9), isPerformance: $0 >= 4) }
        let samples = [
            SystemSnapshot(cpu: 23, gpu: 71, ramUsed: 11_200_000_000, ramTotal: 17_179_869_184,
                           pressure: MemoryPressure(percent: 41, level: .normal), netDown: 1_240_000, netUp: 86_000,
                           diskRead: 0, diskWrite: 0, cores: cores),
            SystemSnapshot(cpu: 92, gpu: nil, ramUsed: 15_900_000_000, ramTotal: 17_179_869_184,
                           pressure: MemoryPressure(percent: 88, level: .critical), netDown: 0, netUp: 0,
                           diskRead: 0, diskWrite: 0, cores: cores),
        ]
        // cabecalho.png: exemplo 1 claro e escuro (README); cabecalho-alerta.png: exemplo 2 (CPU alta, sem GPU, rede parada).
        var ok = true
        for (name, s) in [("cabecalho", samples[0]), ("cabecalho-alerta", samples[1])] {
            let reps = [false, true].compactMap { MenuHeaderView.renderRep(blocks: headerBlocks(for: s), dark: $0) }
            ok = reps.count == 2
                && MenuHeaderView.writeStacked(reps, to: folder.appendingPathComponent(name + ".png")) && ok
        }
        return ok
    }

    /// Velocidade curta (`0B`, `340K`, `1,2M`). Com `padded`, reserva 4 colunas com espaço comum,
    /// que na fonte monoespaçada da rede tem a mesma largura dos outros caracteres: a barra não muda
    /// de largura em nenhuma troca de unidade.
    private func wattsText(_ w: Double) -> String {
        String(format: w < 10 ? "%.1f W" : "%.0f W", locale: numberLocale, w)
    }

    private func durationText(_ seconds: Int) -> String {
        let minutes = max(1, seconds / 60)
        return minutes >= 60 ? L("%d h %02d min", minutes / 60, minutes % 60) : L("%d min", minutes)
    }

    /// Linhas de temperatura. Lê na hora (só com o menu aberto) e esconde se o Mac não tiver sensores.
    private func updateTemperatureItems() {
        if Date().timeIntervalSince(lastTempRead) >= 2 {
            lastTemps = sensors.read()
            lastTempRead = Date()
        }
        guard let t = lastTemps, t.chip != nil || t.ssd != nil || t.battery != nil else {
            tempItem.isHidden = true
            tempDetailItem.isHidden = true
            return
        }
        func deg(_ v: Double) -> String { L("%d °C", Int(v.rounded())) }
        if let chip = t.chip, let max = t.chipMax {
            tempItem.title = L("Temperature: chip %@ (max %@)", deg(chip), deg(max))
        } else {
            tempItem.title = L("Temperature: –")
        }
        tempItem.isHidden = t.chip == nil
        var detail: [String] = []
        if let v = t.ssd { detail.append(L("SSD %@", deg(v))) }
        if let v = t.battery { detail.append(L("battery %@", deg(v))) }
        tempDetailItem.title = "     " + detail.joined(separator: " · ")
        tempDetailItem.isHidden = detail.isEmpty
    }

    /// Linhas da bateria: estado e, abaixo, saúde e ciclos. Escondidas em Mac sem bateria.
    /// Uma linha com a carga de cada núcleo: E = eficiência, P = desempenho (só aparece em Apple Silicon).
    private func updateCores(_ cores: [CoreLoad]) {
        guard !cores.isEmpty else { coresItem.isHidden = true; return }
        func list(_ group: [CoreLoad]) -> String { group.map { "\(pct($0.percent))" }.joined(separator: " ") }
        let e = cores.filter { $0.isPerformance == false }, p = cores.filter { $0.isPerformance == true }
        let text = (e.isEmpty && p.isEmpty) ? list(cores)
            : [e.isEmpty ? nil : "E \(list(e))", p.isEmpty ? nil : "P \(list(p))"].compactMap { $0 }.joined(separator: "  ·  ")
        coresItem.title = L("Cores: %@", text)
        coresItem.isHidden = false
    }

    /// Endereço local e Bluetooth mudam devagar: relê no máximo a cada 10 s (custa cerca de 3 ms).
    private func updateExtraItems() {
        if let last = lastExtras, Date().timeIntervalSince(last) < 10 { return }
        lastExtras = Date()
        let addrs = AddressReader.read()
        if let first = addrs.first, let ip = first.ipv4 ?? first.ipv6 {
            addressItem.title = L("Local IP: %@", "\(ip) (\(first.name))")
            addressItem.isHidden = false
        } else {
            addressItem.isHidden = true
        }
        let devices = BluetoothReader.read()
        if devices.isEmpty {
            bluetoothItem.isHidden = true
        } else {
            let text = devices.map { "\($0.name) \(BluetoothReader.formatPercent($0.percent))" }.joined(separator: " · ")
            bluetoothItem.title = L("Bluetooth: %@", text)
            bluetoothItem.isHidden = false
        }
    }

    private func updateBatteryItems() {
        guard let b = BatteryReader.read() else {
            batteryItem.isHidden = true
            batteryDetailItem.isHidden = true
            return
        }
        var parts = ["\(b.percent)%"]
        if b.isCharging {
            parts.append(b.secondsRemaining.map { L("charging, %@ to full", durationText($0)) } ?? L("charging"))
        } else if b.onACPower {
            parts.append(L("plugged in"))
        } else {
            parts.append(b.secondsRemaining.map { L("%@ remaining", durationText($0)) } ?? L("calculating time remaining"))
        }
        if let w = b.watts, b.isCharging || !b.onACPower { parts.append(wattsText(w)) }
        batteryItem.title = L("Battery: %@", parts.joined(separator: " · "))
        batteryItem.isHidden = false

        var detail: [String] = []
        if let h = b.health { detail.append(L("health %d%%", h)) }
        if let c = b.cycles { detail.append(L("%d cycles", c)) }
        batteryDetailItem.title = "     " + detail.joined(separator: " · ")
        batteryDetailItem.isHidden = detail.isEmpty
    }

    /// " · 173 GB livres": o mesmo "disponível" que o Finder mostra (conta o que o macOS pode liberar).
    private func freeDiskText() -> String {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey]
        guard let free = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys)
            .volumeAvailableCapacityForImportantUsage, free > 0 else { return "" }
        return L(" · %@ GB free", gb(UInt64(free)))
    }

    private func speedText(_ bytesPerSecond: Double, padded: Bool = true) -> String {
        let v = max(0, bytesPerSecond)
        let text: String
        switch v {
        case ..<1_000: text = "\(Int(v))B"
        case ..<999_500: text = "\(Int((v / 1_000).rounded()))K"
        case ..<9_950_000: text = String(format: "%.1fM", locale: numberLocale, v / 1_000_000)
        case ..<999_500_000: text = "\(Int((v / 1_000_000).rounded()))M"
        default: text = String(format: "%.1fG", locale: numberLocale, v / 1_000_000_000)
        }
        guard padded else { return text.replacingOccurrences(of: "B", with: " B/s")
            .replacingOccurrences(of: "K", with: " KB/s").replacingOccurrences(of: "M", with: " MB/s")
            .replacingOccurrences(of: "G", with: " GB/s") }
        return String(repeating: " ", count: max(0, 4 - text.count)) + text
    }

    /// Monta o texto da barra só com os indicadores ligados nas configurações.
    /// Devolve também uma chave com tudo que é visível (números, ângulos, cores), para comparar quadros.
    private func barTitle(for s: SystemSnapshot) -> (NSAttributedString, String) {
        var parts: [NSAttributedString] = []
        var key = ""
        func plain(_ text: String) -> NSAttributedString {
            NSAttributedString(string: text, attributes: [.font: barFont])
        }
        /// Um indicador: texto (`CPU 12%`) ou rótulo + mini medidor (+ número, se ligado).
        /// `level` só vale para a pressão: pinta o número e, no medidor monocromático, o arco.
        func part(_ label: String, _ percent: Double?, level: MemoryPressure.Level? = nil) -> NSAttributedString {
            var attrs: [NSAttributedString.Key: Any] = [.font: barFont]
            var levelColor: NSColor?
            if settings.colorPressure, let level {
                levelColor = color(for: level)
                attrs[.foregroundColor] = levelColor
            }
            // O número conta junto com o ponteiro (se "Animar números" estiver ligado).
            let counted = settings.animateNumbers ? (shown[label] ?? percent) : percent
            let number = percent == nil ? "–" : paddedPercent(counted ?? 0)
            key += "\(label)|\(settings.showLabels)|\(number)|\(level.map { "\($0)" } ?? "")|"

            guard settings.style == .gauge else {
                return NSAttributedString(string: settings.showLabels ? "\(L(label)) \(number)" : number, attributes: attrs)
            }

            let result = NSMutableAttributedString(string: settings.showLabels ? "\(L(label)) " : "", attributes: [.font: barFont])
            let height = (barFont.capHeight + 6).rounded()
            let attachment = NSTextAttachment()
            // Ponteiro em passos de 1°: abaixo disso a mudança não aparece na tela.
            let pointerValue = settings.animatePointer ? (shown[label] ?? percent) : percent
            let needle = percent == nil ? nil : (((pointerValue ?? 0) * 2.4).rounded() / 2.4)
            key += "\(needle.map { Int(($0 * 2.4).rounded()) } ?? -1)|"
            attachment.image = GaugeImage.make(percent: needle, colored: settings.gaugeColored,
                                               tint: levelColor, height: height)
            attachment.bounds = CGRect(x: 0, y: ((barFont.capHeight - height) / 2).rounded(),
                                       width: (height * GaugeImage.aspect).rounded(), height: height)
            result.append(NSAttributedString(attachment: attachment))
            if settings.gaugeShowsNumber {
                result.append(NSAttributedString(string: " \(number)", attributes: attrs))
            }
            return result
        }
        if settings.showCPU {
            parts.append(part("CPU", s.cpu))
        }
        if settings.showGPU {
            parts.append(part("GPU", s.gpu))
        }
        if settings.showPressure {
            parts.append(part("PRES", s.pressure?.percent, level: s.pressure?.level))
        }

        if settings.showNetwork {
            let text = "↓\(speedText(s.netDown)) ↑\(speedText(s.netUp))"
            key += "NET|\(text)|"
            parts.append(NSAttributedString(string: text, attributes: [.font: netFont]))
        }

        if settings.showTemperature, let chip = lastTemps?.chip {
            let text = L("TEMP %d°", Int(chip.rounded()))
            key += "TEMP|\(text)|"
            parts.append(NSAttributedString(string: text, attributes: [.font: barFont]))
        }

        let title = NSMutableAttributedString()
        for (i, part) in parts.enumerated() {
            if i > 0 { title.append(plain(settings.spacing.separator)) }
            title.append(part)
        }
        return (title, key)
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
        case .normal: L("normal")
        case .warning: L("warning")
        case .critical: L("critical")
        }
    }

    /// Percentual com 2 dígitos reservados: `\u{2007}1%`, `10%`. O espaço de largura de dígito
    /// mantém o item da barra com a mesma largura de 0% a 99%, para não empurrar os outros ícones.
    private func paddedPercent(_ v: Double) -> String {
        let n = pct(v)
        return (n < 10 ? "\u{2007}" : "") + "\(n)%"
    }

    private func pct(_ v: Double) -> Int {
        Int(min(max(v, 0), 100).rounded())
    }

    private func gb(_ bytes: UInt64) -> String {
        String(format: "%.1f", locale: numberLocale, Double(bytes) / 1_073_741_824)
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
