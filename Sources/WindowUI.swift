import SwiftUI

/// Cores da janela: fundo e cartões seguem a aparência do sistema (HIG › Dark Mode).
enum Theme {
    static let background = adaptive(light: (0xF3, 0xF4, 0xF6), dark: (0x1B, 0x1E, 0x26))
    static let card = adaptive(light: (0xFF, 0xFF, 0xFF), dark: (0x24, 0x28, 0x33))

    private static func adaptive(light: (Int, Int, Int), dark: (Int, Int, Int)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
        })
    }
}

extension View {
    /// Fundo do conteúdo que continua por baixo da barra lateral de vidro (macOS 26+).
    @ViewBuilder
    func extendsUnderSidebar() -> some View {
        if #available(macOS 26, *) { self.backgroundExtensionEffect() } else { self }
    }
}

/// Janela principal: barra lateral com os painéis e o painel escolhido à direita.
struct RootView: View {
    @ObservedObject var model: LiveModel

    var body: some View {
        NavigationSplitView {
            List(selection: $model.selection) {
                ForEach(Panel.groups, id: \.title) { group in
                    Section {
                        ForEach(group.panels) { p in
                            Label { Text(p.title).font(.system(size: 13, weight: .medium)) }
                                icon: { PanelIcon(panel: p, size: 26) }
                                .padding(.vertical, 3)
                                .tag(p)
                        }
                    } header: {
                        if !group.title.isEmpty {
                            Text(group.title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
            .safeAreaInset(edge: .bottom) {
                SidebarSettingsButton(selected: model.selection == .settings) { model.selection = .settings }
            }
        } detail: {
            let panel = model.selection ?? .overview
            PanelView(panel: panel, model: model)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(PanelBackground(panel: panel))
        }
    }
}

/// Painel à direita: cabeçalho com ícone, título e valor ao vivo, e o conteúdo do painel.
struct PanelView: View {
    let panel: Panel
    @ObservedObject var model: LiveModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PanelHeader(panel: panel, headline: model.headlines[panel])
                PanelContent(panel: panel, model: model)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PanelHeader: View {
    let panel: Panel
    let headline: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            PanelIcon(panel: panel, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(panel.title).font(.system(size: 26, weight: .bold))
                Text(panel.subtitle).font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            if let headline {
                Text(headline)
                    .font(.system(size: 28, weight: .semibold).monospacedDigit())
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .lineLimit(1)
                    .accessibilityLabel("\(panel.title): \(headline)")
            }
        }
    }
}

/// Conteúdo de cada painel (J3–J7).
struct PanelContent: View {
    let panel: Panel
    @ObservedObject var model: LiveModel

    var body: some View {
        switch panel {
        case .overview: OverviewPanel(model: model)
        case .cpu: CPUPanel(model: model)
        case .gpu: GPUPanel(model: model)
        case .memory: MemoryPanel(model: model)
        case .network: NetworkPanel(model: model)
        case .disk: DiskPanel(model: model)
        case .battery: BatteryPanel(model: model)
        case .sensors: SensorsPanel(model: model)
        case .bluetooth: BluetoothPanel(model: model)
        case .system: SystemPanel(model: model)
        case .apps: AppsPanel(model: model)
        case .history: HistoryPanel(model: model)
        case .settings: SettingsPanel(model: model)
        }
    }
}

/// Botão de Ajustes no rodapé da barra lateral, como no FileDiet.
private struct SidebarSettingsButton: View {
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                PanelIcon(panel: .settings, size: 22)
                Text(Panel.settings.title).font(.system(size: 13, weight: .medium))
                Spacer()
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(selected ? Color.accentColor.opacity(0.18) : .clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10).padding(.bottom, 10)
    }
}

/// Ícone com profundidade: quadrado na cor do painel, luz no topo, sombra embaixo e símbolo branco.
struct PanelIcon: View {
    let panel: Panel
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        ZStack {
            shape.fill(panel.tint)
                .shadow(color: panel.tint.opacity(0.4), radius: size * 0.18, y: size * 0.07)
            shape.fill(LinearGradient(colors: [.white.opacity(0.32), .clear, .black.opacity(0.14)],
                                      startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(.white.opacity(0.18), lineWidth: max(0.5, size * 0.025))
            Image(systemName: panel.symbol)
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.2), radius: size * 0.05, y: size * 0.03)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Fundo do conteúdo: a cor de fundo do tema com brilhos suaves na cor do painel. Estático: só anima na troca
/// de painel, então não gasta CPU parado.
struct PanelBackground: View {
    let panel: Panel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Theme.background
            GeometryReader { geo in
                let r = max(geo.size.width, geo.size.height)
                ZStack {
                    RadialGradient(colors: [panel.tint.opacity(0.20), .clear], center: UnitPoint(x: 0.15, y: 0),
                                   startRadius: 0, endRadius: r * 0.75)
                    RadialGradient(colors: [panel.tint.opacity(0.09), .clear], center: UnitPoint(x: 1, y: 1),
                                   startRadius: 0, endRadius: r * 0.6)
                    LinearGradient(colors: [.clear, .black.opacity(0.08)], startPoint: .center, endPoint: .bottom)
                }
            }
            .id(panel)
            .transition(.opacity)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.5), value: panel)
        .ignoresSafeArea()
        .extendsUnderSidebar()
        .allowsHitTesting(false)
    }
}
