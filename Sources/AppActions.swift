import AppKit

/// Ações oferecidas em cada linha das listas "Top apps". A decisão de quais ações valem para um app
/// é uma função pura (`allowed`); achar e encerrar usa só NSRunningApplication, sempre pelo
/// bundleURL do .app. Nunca usa kill/pkill nem procura por nome.
enum AppActions {
    enum Action: CaseIterable, Sendable {
        case quit, forceQuit, showInFinder, openActivityMonitor
    }

    /// Apps que nunca podem ser encerrados pelo BarStats (além dele mesmo).
    static let protectedBundleIDs: Set<String> = [
        "com.apple.finder", "com.apple.dock", "com.apple.loginwindow",
        "com.apple.systemuiserver", "com.apple.controlcenter", "com.apple.notificationcenterui",
    ]

    /// Quais ações são permitidas. Sem bundlePath (processo solto), só o Monitor de Atividade.
    /// O próprio BarStats e os apps protegidos também ficam só com o Monitor de Atividade.
    /// Sem identificador de bundle (não foi possível ler) nega tudo, menos o Monitor de Atividade;
    /// o mesmo vale para qualquer cópia do BarStats, mesmo em outro caminho ou com outro id.
    static func allowed(bundlePath: String?, bundleID: String?, ownBundleID: String?,
                        ownBundlePath: String? = nil) -> [Action] {
        guard let bundlePath, !bundlePath.isEmpty, let bundleID else { return [.openActivityMonitor] }
        if bundleID == ownBundleID || protectedBundleIDs.contains(bundleID) { return [.openActivityMonitor] }
        if let ownBundlePath, sameLocation(bundlePath, ownBundlePath) { return [.openActivityMonitor] }
        return Action.allCases
    }

    static func sameLocation(_ a: String, _ b: String) -> Bool {
        URL(fileURLWithPath: a).standardizedFileURL.resolvingSymlinksInPath()
            == URL(fileURLWithPath: b).standardizedFileURL.resolvingSymlinksInPath()
    }

    /// Instâncias em execução do app cujo .app está em `bundlePath` (comparação por bundleURL).
    /// Nunca inclui o próprio processo.
    static func runningInstances(bundlePath: String) -> [NSRunningApplication] {
        let target = URL(fileURLWithPath: bundlePath).standardizedFileURL.resolvingSymlinksInPath()
        let me = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications.filter { app in
            guard app.processIdentifier != me, let url = app.bundleURL else { return false }
            return url.standardizedFileURL.resolvingSymlinksInPath() == target
        }
    }

    /// Encerramento normal de todas as instâncias. Devolve quantas receberam o pedido.
    @discardableResult
    static func quit(bundlePath: String) -> Int {
        runningInstances(bundlePath: bundlePath).filter { $0.terminate() }.count
    }

    /// Encerramento forçado de todas as instâncias (trabalho não salvo se perde).
    @discardableResult
    static func forceQuit(bundlePath: String) -> Int {
        runningInstances(bundlePath: bundlePath).filter { $0.forceTerminate() }.count
    }

    static func showInFinder(bundlePath: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: bundlePath)])
    }

    static func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
