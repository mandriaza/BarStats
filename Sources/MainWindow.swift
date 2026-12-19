import AppKit
import SwiftUI

/// Janela opcional do BarStats. Aberta, o app ganha Dock e menu de app; fechada, volta a ser só barra
/// e a janela é descartada (nada fica desenhando nem ocupando memória).
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    static let size = NSSize(width: 1000, height: 680)
    let model: LiveModel
    private let feeder: WindowFeeder
    private(set) var window: NSWindow?

    init(settings: Settings) {
        model = LiveModel(settings: settings)
        feeder = WindowFeeder(model: model)
        super.init()
    }

    var isOpen: Bool { window != nil }

    /// `inBack`: só para medir consumo (`--window-back`): abre atrás das outras, sem Dock nem foco.
    func show(panel: Panel? = nil, inBack: Bool = false) {
        if let panel { model.selection = panel }
        if window == nil {
            let w = Self.makeWindow(model: model)
            w.delegate = self
            w.center()
            w.setFrameAutosaveName("BarStatsMain")
            window = w
        }
        feeder.start()
        if inBack {
            window?.orderBack(nil)
            return
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = Self.mainMenu()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        feeder.stop()
        window = nil
        NSApp.setActivationPolicy(.accessory)
    }

    static func makeWindow(model: LiveModel) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.title = "BarStats"
        w.titlebarAppearsTransparent = true
        w.isReleasedWhenClosed = false
        w.contentMinSize = NSSize(width: 820, height: 560)
        w.contentViewController = NSHostingController(rootView: RootView(model: model))
        w.setContentSize(size)
        return w
    }

    /// Menu de app enquanto a janela existe: Sobre, Esconder, Sair; Editar (copiar); Janela.
    static func mainMenu() -> NSMenu {
        let main = NSMenu()
        func submenu(_ title: String, _ items: [NSMenuItem]) {
            let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let menu = NSMenu(title: title)
            items.forEach(menu.addItem)
            parent.submenu = menu
            main.addItem(parent)
        }
        func item(_ title: String, _ action: Selector, _ key: String, _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.keyEquivalentModifierMask = mods
            return i
        }
        submenu("BarStats", [
            item(L("About BarStats"), #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""),
            item(L("All Settings…"), #selector(AppDelegate.openSettingsWindow(_:)), ","),
            .separator(),
            item(L("Hide BarStats"), #selector(NSApplication.hide(_:)), "h"),
            item(L("Hide Others"), #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            item(L("Show All"), #selector(NSApplication.unhideAllApplications(_:)), ""),
            .separator(),
            item(L("Quit BarStats"), #selector(NSApplication.terminate(_:)), "q"),
        ])
        submenu(L("Edit"), [
            item(L("Copy"), #selector(NSText.copy(_:)), "c"),
            item(L("Select All"), #selector(NSText.selectAll(_:)), "a"),
        ])
        submenu(L("Window"), [
            item(L("Minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"),
            item(L("Zoom"), #selector(NSWindow.performZoom(_:)), ""),
            item(L("Close"), #selector(NSWindow.performClose(_:)), "w"),
        ])
        return main
    }

    /// `--capture <pasta>`: grava cada painel em claro e escuro com `screencapture -l`, a janela atrás das outras
    /// (nada aparece na frente nem rouba o foco). `update` é chamado a cada meio segundo para trazer dados reais.
    static func capture(to folder: URL, settings: Settings, history: HistoryStore?) -> Bool {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let model = LiveModel(settings: settings)
        model.history = { history }
        let feeder = WindowFeeder(model: model)
        feeder.demoApps = true
        let window = makeWindow(model: model)
        window.center()
        window.orderBack(nil)

        func wait(_ seconds: Double) {
            let end = Date().addingTimeInterval(seconds)
            while Date() < end {
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            }
            feeder.feed()
        }
        feeder.feed()
        wait(2)
        var failed = 0
        for (dark, suffix) in [(false, "claro"), (true, "escuro")] {
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for panel in Panel.allCases {
                model.selection = panel
                wait(0.8)
                let file = folder.appendingPathComponent("\(panel.rawValue)-\(suffix).png").path
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                p.arguments = ["-l", String(window.windowNumber), "-o", "-x", file]
                try? p.run()
                p.waitUntilExit()
                if p.terminationStatus == 0, FileManager.default.fileExists(atPath: file) { continue }
                print("ERRO \(panel.rawValue)-\(suffix)")
                failed += 1
            }
        }
        print(failed == 0 ? "OK \(Panel.allCases.count * 2) capturas em \(folder.path)" : "ERRO \(failed) capturas")
        return failed == 0
    }
}
