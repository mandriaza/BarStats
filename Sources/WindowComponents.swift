import AppKit
import Charts
import SwiftUI

// Peças visuais reutilizadas pelos painéis da janela: cartão, anel, gráfico ao vivo, barras e listas.

/// Estado local de uma tela. `@State` é macro do SwiftUI e não existe sem o Xcode (só Command Line Tools),
/// então o estado vive em um objeto observável, com `@StateObject`.
final class Box<T>: ObservableObject {
    @Published var value: T
    init(_ value: T) { self.value = value }
}

/// Cor do anel pela faixa de uso. A faixa também aparece em texto (número e rótulo), nunca só em cor.
func levelColor(_ percent: Double, tint: Color) -> Color {
    percent >= 90 ? .red : percent >= 75 ? .orange : tint
}

/// Cartão de superfície simples (HIG › Materials): conteúdo em fundo sólido, sem vidro sobre vidro.
struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.primary.opacity(0.06)))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }
}

struct CardTitle: View {
    let text: String
    var symbol: String?
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).foregroundStyle(tint) }
            Text(text.uppercased()).tracking(0.5).foregroundStyle(.secondary)
        }
        .font(.system(size: 11, weight: .semibold))
    }
}

/// Anel de progresso com número no centro.
struct Ring: View {
    let value: Double          // 0...100
    let tint: Color
    var size: CGFloat = 120
    var line: CGFloat = 12
    var centerText: String?
    var caption: String?
    /// Falso quando valor alto é bom (bateria cheia): o anel não fica laranja nem vermelho.
    var warns = true

    var body: some View {
        let color = warns ? levelColor(value, tint: tint) : tint
        ZStack {
            Circle().stroke(color.opacity(0.16), lineWidth: line)
            Circle().trim(from: 0, to: max(0.004, min(value, 100) / 100))
                .stroke(AngularGradient(colors: [color.opacity(0.6), color], center: .center,
                                        startAngle: .degrees(0), endAngle: .degrees(360 * max(0.05, value / 100))),
                        style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(centerText ?? "\(Int(value.rounded()))%")
                    .font(.system(size: size * 0.25, weight: .semibold, design: .rounded).monospacedDigit())
                    .minimumScaleFactor(0.5).lineLimit(1)
                if let caption {
                    Text(caption).font(.system(size: max(10, size * 0.09))).foregroundStyle(.secondary)
                }
            }
            .padding(line + 4)
        }
        .frame(width: size, height: size)
    }
}

/// Número grande com rótulo pequeno.
struct BigStat: View {
    let label: String
    let value: String
    var size: CGFloat = 26
    var muted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
            Text(value).font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(muted ? .secondary : .primary)
                .minimumScaleFactor(0.6).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ChartLine: Identifiable {
    let id: String
    let name: String
    let values: [Double]
    let color: Color
}

/// Gráfico ao vivo: o último ponto é "agora", o eixo vai em segundos para trás. Dica ao passar o mouse.
struct LiveChart: View {
    let lines: [ChartLine]
    var yMax: Double?
    var height: CGFloat = 150
    var format: (Double) -> String
    var step: Double = 2
    @StateObject private var hoverBox = Box<Int?>(nil)

    private var count: Int { lines.map(\.values.count).max() ?? 0 }

    var body: some View {
        let n = count
        Chart {
            ForEach(lines) { line in
                ForEach(Array(line.values.enumerated()), id: \.offset) { i, v in
                    let x = Double(i - (line.values.count - 1)) * step
                    AreaMark(x: .value("t", x), y: .value(line.name, v), series: .value("s", line.id))
                        .foregroundStyle(LinearGradient(colors: [line.color.opacity(0.28), line.color.opacity(0.02)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("t", x), y: .value(line.name, v), series: .value("s", line.id))
                        .foregroundStyle(line.color)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
                        .interpolationMethod(.monotone)
                }
            }
            if let hover = hoverBox.value, n > 0 {
                RuleMark(x: .value("t", Double(hover - (n - 1)) * step))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        tooltip(index: hover)
                    }
            }
        }
        .chartYScale(domain: 0...(yMax ?? autoMax))
        .chartXScale(domain: (-Double(max(n - 1, 1)) * step)...0)
        .chartXAxis {
            AxisMarks(values: [-0.66, -0.33, 0].map { $0 * Double(max(n - 1, 1)) * step }) { v in
                AxisGridLine().foregroundStyle(.primary.opacity(0.05))
                AxisValueLabel {
                    if let s = v.as(Double.self) { Text(s == 0 ? L("now") : L("%d s ago", Int(-s))) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in
                AxisGridLine().foregroundStyle(.primary.opacity(0.07))
                AxisValueLabel { if let d = v.as(Double.self) { Text(format(d)) } }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let p):
                            let frame = geo[proxy.plotAreaFrame]
                            guard n > 0, frame.width > 0 else { return }
                            let f = min(max((p.x - frame.minX) / frame.width, 0), 1)
                            hoverBox.value = Int((f * Double(n - 1)).rounded())
                        case .ended: hoverBox.value = nil
                        }
                    }
            }
        }
        .frame(height: height)
        .transaction { $0.animation = nil } // sem animação implícita: o gráfico só redesenha a cada leitura
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    private var autoMax: Double {
        let m = lines.flatMap(\.values).max() ?? 0
        return max(m * 1.2, 1)
    }

    private func tooltip(index i: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(lines) { line in
                if i < line.values.count {
                    HStack(spacing: 6) {
                        Circle().fill(line.color).frame(width: 7, height: 7)
                        Text("\(line.name) \(format(line.values[i]))").font(.system(size: 11, weight: .medium).monospacedDigit())
                    }
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// Resumo para o VoiceOver: "CPU, agora 21%, máximo 92%".
    private var summary: String {
        lines.map { line in
            guard let last = line.values.last, let top = line.values.max() else { return line.name }
            return L("%@, now %@, peak %@", line.name, format(last), format(top))
        }.joined(separator: "; ")
    }
}

/// Barra horizontal de proporção.
struct MeterBar: View {
    let fraction: Double
    let tint: Color
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.15))
                Capsule().fill(tint).frame(width: max(height, geo.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Faixa dividida em partes (composição da memória, espaço em disco).
struct SegmentedBar: View {
    struct Part: Identifiable { let id = UUID(); let fraction: Double; let color: Color }
    let parts: [Part]
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(parts) { p in
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(p.color)
                        .frame(width: max(0, geo.size.width * p.fraction - 2))
                }
                Spacer(minLength: 0)
            }
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(.primary.opacity(0.07)))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct LegendRow: View {
    let color: Color
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(label).font(.system(size: 13))
            Spacer()
            Text(value).font(.system(size: 13, weight: .medium).monospacedDigit()).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Mensagem de painel vazio (sem bateria, sem sensores…).
struct EmptyCard: View {
    let symbol: String
    let text: String

    var body: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(.secondary)
                Text(text).foregroundStyle(.secondary)
            }
            .font(.system(size: 13))
        }
    }
}

/// Ícone do app pelo caminho do .app (com cache).
@MainActor
enum AppIcons {
    private static var cache: [String: NSImage] = [:]

    static func icon(for path: String?) -> NSImage {
        guard let path else { return NSWorkspace.shared.icon(for: .applicationBundle) }
        if let c = cache[path] { return c }
        let image = NSWorkspace.shared.icon(forFile: path)
        image.size = NSSize(width: 28, height: 28)
        cache[path] = image
        return image
    }
}

/// Uma linha de lista de apps: ícone, nome, barra de proporção, valor e o menu de ações.
struct AppRow: View {
    let name: String
    let bundlePath: String?
    let value: String
    let fraction: Double
    let tint: Color
    var actions = true

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: AppIcons.icon(for: bundlePath)).resizable().frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                MeterBar(fraction: fraction, tint: tint, height: 5)
            }
            Text(value).font(.system(size: 13, weight: .medium).monospacedDigit())
                .frame(minWidth: 90, alignment: .trailing).lineLimit(1)
            if actions { AppActionsMenu(name: name, bundlePath: bundlePath) }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

/// Ações sobre um app, com as mesmas regras do menu: nunca BarStats, Finder, Dock nem loginwindow;
/// forçar encerramento pede confirmação. O alvo é o app da linha (caminho fixado na criação do menu).
struct AppActionsMenu: View {
    let name: String
    let bundlePath: String?

    private var allowed: [AppActions.Action] {
        let id = bundlePath.flatMap { Bundle(path: $0)?.bundleIdentifier }
        return AppActions.allowed(bundlePath: bundlePath, bundleID: id, ownBundleID: Bundle.main.bundleIdentifier,
                                  ownBundlePath: Bundle.main.bundlePath)
    }

    var body: some View {
        Menu {
            let ok = allowed
            if let path = bundlePath {
                if ok.contains(.quit) { Button(L("Quit")) { _ = AppActions.quit(bundlePath: path) } }
                if ok.contains(.forceQuit) { Button(L("Force quit…")) { confirmForceQuit(path) } }
                if ok.contains(.showInFinder) { Button(L("Show in Finder")) { AppActions.showInFinder(bundlePath: path) } }
            }
            Button(L("Open Activity Monitor")) { AppActions.openActivityMonitor() }
        } label: {
            Image(systemName: "ellipsis.circle").font(.system(size: 16)).foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .accessibilityLabel(L("Actions for %@", name))
    }

    @MainActor private func confirmForceQuit(_ path: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("Force quit “%@”?", name)
        alert.informativeText = L("Unsaved work in this app will be lost.")
        alert.addButton(withTitle: L("Force Quit")).hasDestructiveAction = true
        alert.addButton(withTitle: L("Cancel"))
        if alert.runModal() == .alertFirstButtonReturn { _ = AppActions.forceQuit(bundlePath: path) }
    }
}
