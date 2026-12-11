import Foundation
import IOKit

/// Dispositivo Bluetooth conectado que informa bateria.
struct BluetoothDevice: Equatable {
    let name: String
    let percent: Int          // 0...100
    let isCharging: Bool?     // nil quando o dispositivo não informa
}

/// FONTE: registro do IOKit (IOServiceGetMatchingServices + propriedade "BatteryPercent"),
/// nas classes que os drivers da Apple publicam para periféricos Bluetooth/HID externos
/// (Magic Keyboard/Mouse/Trackpad e semelhantes). Leitura local, sem IOBluetooth, então
/// NÃO dispara o pedido de permissão de Bluetooth e não precisa de entitlement.
/// Descartados: IOBluetooth (IOBluetoothDevice.batteryPercent não existe público e o
/// framework pede autorização) e `system_profiler SPBluetoothDataType` (processo externo
/// de ~centenas de ms; só serviria para AirPods, que o macOS expõe lá).
/// LIMITE: dispositivos BLE de terceiros (ex.: Logitech) guardam a bateria em GATT, que só se
/// lê com CoreBluetooth (pede permissão); não aparecem. AirPods/fones sem entrada no IOKit
/// também não. Sem dispositivos ou sem acesso: lista vazia.
enum BluetoothReader {
    /// Classes do IORegistry onde "BatteryPercent" costuma aparecer.
    private static let classes = ["AppleDeviceManagementHIDEventService", "AppleHSBluetoothDevice",
                                  "BNBMouseDevice", "BNBTrackpadDevice", "AppleBluetoothHIDKeyboard",
                                  "IOBluetoothHIDDriver"]

    static func read() -> [BluetoothDevice] {
        var raw: [RawBluetooth] = []
        for cls in classes {
            var it: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(cls), &it) == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(it) }
            while case let svc = IOIteratorNext(it), svc != 0 {
                defer { IOObjectRelease(svc) }
                var props: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                      let d = props?.takeRetainedValue() as? [String: Any] else { continue }
                raw.append(RawBluetooth(
                    name: (d["Product"] as? String) ?? (d["DeviceName"] as? String),
                    percent: (d["BatteryPercent"] as? NSNumber)?.intValue,
                    isCharging: (d["IsCharging"] as? Bool) ?? (d["BatteryIsCharging"] as? Bool),
                    builtIn: (d["Built-In"] as? NSNumber)?.boolValue ?? false))
            }
        }
        return devices(from: raw)
    }

    struct RawBluetooth {
        let name: String?
        let percent: Int?
        let isCharging: Bool?
        let builtIn: Bool
    }

    /// Pura: descarta internos e sem bateria/nome, limita a 0...100, une duplicados (mesmo nome:
    /// vale o primeiro com carga conhecida) e ordena por nome.
    static func devices(from raw: [RawBluetooth]) -> [BluetoothDevice] {
        var seen: [String: BluetoothDevice] = [:]
        for r in raw where !r.builtIn {
            guard let n = r.name?.trimmingCharacters(in: .whitespaces), !n.isEmpty, let p = r.percent else { continue }
            if seen[n] == nil { seen[n] = BluetoothDevice(name: n, percent: min(100, max(0, p)), isCharging: r.isCharging) }
        }
        return seen.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Pura: "85%".
    static func formatPercent(_ p: Int) -> String { "\(min(100, max(0, p)))%" }
}
