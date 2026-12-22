import AppKit
import SwiftUI

// Ajustes na janela (J7, H5): blocos agrupados por assunto. No menu da barra ficam só as escolhas rápidas.

struct SettingsPanel: View {
    @ObservedObject var model: LiveModel
    @ObservedObject var bridge: SettingsBridge
    @StateObject private var loginBox = Box(InicioAutomatico.isEnabled)

    init(model: LiveModel) {
        self.model = model
        self.bridge = model.bridge
    }

    private var s: Settings { bridge.settings }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            barCard
            gaugeCard
            menuCard
            alertsCard
            generalCard
        }
    }

    // MARK: Barra de menus

    private var barCard: some View {
        group(L("Menu bar"), symbol: "menubar.rectangle") {
            Picker(L("Style"), selection: bridge.binding(\.style, .bar)) {
                Text(L("Text (numbers only)")).tag(BarStyle.text)
                Text(L("Gauge")).tag(BarStyle.gauge)
            }
            .pickerStyle(.segmented)
            indicator(L("Show CPU"), \.showCPU)
            indicator(L("Show GPU"), \.showGPU)
            indicator(L("Show memory pressure"), \.showPressure)
            indicator(L("Show network (download and upload)"), \.showNetwork)
            toggle(L("Show chip temperature"), \.showTemperature, .temperature)
            toggle(L("Show labels (CPU, GPU, PRESS)"), \.showLabels, .bar)
            toggle(L("Color the pressure"), \.colorPressure, .bar).disabled(!s.showPressure)
            Picker(L("Spacing"), selection: bridge.binding(\.spacing, .bar)) {
                Text(L("Compact")).tag(Spacing.compact)
                Text(L("Normal")).tag(Spacing.normal)
            }
            .pickerStyle(.segmented)
            Picker(L("Update interval"), selection: bridge.binding(\.interval, .interval)) {
                ForEach(Settings.intervals, id: \.self) { sec in
                    Text(sec == 1 ? L("1 second") : L("%d seconds", Int(sec))).tag(sec)
                }
            }
        }
    }

    private var gaugeCard: some View {
        group(L("Gauge and animation"), symbol: "gauge.with.needle") {
            toggle(L("Show number on the gauge"), \.gaugeShowsNumber, .bar).disabled(s.style != .gauge)
            toggle(L("Colored gauge"), \.gaugeColored, .bar).disabled(s.style != .gauge)
            toggle(L("Animate pointer"), \.animatePointer, .bar).disabled(s.style != .gauge)
            toggle(L("Animate numbers"), \.animateNumbers, .bar)
            Text(L("Animations follow “Reduce motion” in System Settings."))
                .font(.system(size: 11)).foregroundStyle(.tertiary)
        }
    }

    private var menuCard: some View {
        group(L("Menu"), symbol: "list.bullet") {
            Picker(L("Apps per list"), selection: bridge.binding(\.appsPerList, .appsPerList)) {
                ForEach(Settings.appsPerListOptions, id: \.self) { Text(L("%d apps", $0)).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: Alertas

    private var alertsCard: some View {
        group(L("Alerts"), symbol: "bell.badge") {
            toggleRow(L("Notify when memory pressure is critical"), isOn: Binding(
                get: { s.alertCritical },
                set: { bridge.setCriticalAlert($0) }))
            Picker(L("High CPU for several minutes"), selection: Binding(
                get: { s.alertCPU }, set: { bridge.setCPUAlert($0) })) {
                Text(L("Off")).tag(0)
                ForEach(Array(Settings.cpuAlertOptions.enumerated()), id: \.offset) { i, o in
                    Text(L("From %d%% for %d min", Int(o.percent), o.minutes)).tag(i + 1)
                }
            }
            AppCPUAlertPicker()
            Picker(L("Hot chip"), selection: Binding(
                get: { s.alertTemp }, set: { bridge.setTempAlert($0) })) {
                Text(L("Off")).tag(0)
                ForEach(Array(Settings.tempAlertOptions.enumerated()), id: \.offset) { i, o in
                    Text(L("From %d °C for %d min", Int(o.celsius), o.minutes)).tag(i + 1)
                }
            }
            Picker(L("Low free disk space"), selection: Binding(
                get: { Settings.diskAlertOptions.firstIndex(of: s.alertDiskGB).map { $0 + 1 } ?? 0 },
                set: { bridge.setDiskAlert($0) })) {
                Text(L("Off")).tag(0)
                ForEach(Array(Settings.diskAlertOptions.enumerated()), id: \.offset) { i, gb in
                    Text(L("Less than %d GB free", gb)).tag(i + 1)
                }
            }
            Button(L("Test notification")) { bridge.sendTest() }
        }
    }

    // MARK: Geral

    private var generalCard: some View {
        group(L("General"), symbol: "gearshape") {
            toggleRow(L("Open at login"), isOn: Binding(
                get: { loginBox.value },
                set: { on in
                    do { try InicioAutomatico.setEnabled(on) } catch {
                        let alert = NSAlert()
                        alert.messageText = L("Could not change “Open at login”")
                        alert.informativeText = error.localizedDescription
                        alert.runModal()
                    }
                    loginBox.value = InicioAutomatico.isEnabled
                }))
            toggle(L("Keep history"), \.keepHistory, .history)
            Button(L("Clear history…")) { bridge.clearHistory() }.disabled(!s.keepHistory)
            Divider()
            HStack {
                Text("BarStats \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Text(L("Never uses the internet. Everything stays on this Mac."))
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: Peças

    private func group<C: View>(_ title: String, symbol: String, @ViewBuilder _ content: () -> C) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(text: title, symbol: symbol, tint: Panel.settings.tint)
                content()
            }
            .font(.system(size: 13))
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch)
        }
    }

    private func toggle(_ title: String, _ path: ReferenceWritableKeyPath<Settings, Bool>,
                        _ event: SettingsBridge.Event) -> some View {
        toggleRow(title, isOn: bridge.binding(path, event))
    }

    /// Indicador da barra: o último ligado fica travado para a barra nunca ficar vazia.
    private func indicator(_ title: String, _ path: ReferenceWritableKeyPath<Settings, Bool>) -> some View {
        let on = [s.showCPU, s.showGPU, s.showPressure, s.showNetwork].filter { $0 }.count
        return toggleRow(title, isOn: bridge.binding(path, .bar)).disabled(on == 1 && s[keyPath: path])
    }
}


/// Alerta por app: CPU alta por 5 minutos seguidos (usa o histórico por app, por isso só vale com o histórico ligado).
private struct AppCPUAlertPicker: View {
    @AppStorage(AppHistoryStore.alertKey) private var percent = 0

    var body: some View {
        Picker(L("One app using a lot of CPU"), selection: $percent) {
            Text(L("Off")).tag(0)
            ForEach([50, 100, 200, 400], id: \.self) { Text(L("From %d%% for %d min", $0, AppHistoryStore.alertMinutes)).tag($0) }
        }
    }
}
