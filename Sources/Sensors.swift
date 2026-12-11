import Foundation
import IOKit

// Sensores de temperatura do Apple Silicon, pela interface HID de sensores do IOKit.
// Essa interface não é documentada pela Apple: os nomes dos sensores mudam de chip para chip e
// podem mudar no macOS. Por isso tudo aqui falha em silêncio (devolve nil) e o app esconde a seção.
private typealias HIDSystemClient = AnyObject
private typealias HIDServiceClient = AnyObject

@_silgen_name("IOHIDEventSystemClientCreate")
private func IOHIDEventSystemClientCreate(_ allocator: CFAllocator?) -> Unmanaged<HIDSystemClient>?
@_silgen_name("IOHIDEventSystemClientSetMatching")
private func IOHIDEventSystemClientSetMatching(_ client: HIDSystemClient, _ match: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices")
private func IOHIDEventSystemClientCopyServices(_ client: HIDSystemClient) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty")
private func IOHIDServiceClientCopyProperty(_ service: HIDServiceClient, _ key: CFString) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDServiceClientCopyEvent")
private func IOHIDServiceClientCopyEvent(_ service: HIDServiceClient, _ type: Int64, _ options: Int32,
                                         _ timestamp: Int64) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventGetFloatValue")
private func IOHIDEventGetFloatValue(_ event: CFTypeRef, _ field: Int32) -> Double

/// Temperaturas em °C. Cada campo é nil se o Mac não tiver (ou não mostrar) aquele sensor.
struct Temperatures: Sendable {
    let chip: Double?       // média dos sensores de temperatura do chip lidos
    let chipMax: Double?    // o mais quente deles
    let ssd: Double?
    let battery: Double?
}

/// Escolhe, entre os nomes de sensores do Mac, os que valem a pena ler. Cada leitura custa cerca
/// de 1 a 2 ms (é uma ida e volta ao sistema), então lemos só uma amostra do chip: até `chipSamples`
/// sensores espalhados entre os `tdie` (temperatura do silício), o SSD e a bateria.
enum SensorPlan {
    static let chipSamples = 6

    struct Pick: Equatable {
        var chip: [Int] = []
        var ssd: Int?
        var battery: Int?
    }

    /// `names[i]` é o nome do sensor `i`. Devolve os índices a ler.
    static func pick(from names: [String]) -> Pick {
        var pick = Pick()
        let dies = names.indices.filter { names[$0].contains("tdie") }
        if dies.count <= chipSamples {
            pick.chip = dies
        } else {
            // Espalha a amostra pela lista, para pegar núcleos de grupos diferentes.
            pick.chip = (0..<chipSamples).map { dies[$0 * dies.count / chipSamples] }
        }
        pick.ssd = names.firstIndex { $0.contains("NAND") }
        pick.battery = names.firstIndex { $0.contains("gas gauge battery") }
        return pick
    }

    /// Leituras fora de uma faixa plausível (sensor desligado devolve -22 °C, por exemplo) são ignoradas.
    static func valid(_ celsius: Double) -> Bool {
        celsius > 0 && celsius < 130
    }

    static func summarize(chip: [Double], ssd: Double?, battery: Double?) -> Temperatures {
        let dies = chip.filter(valid)
        return Temperatures(chip: dies.isEmpty ? nil : dies.reduce(0, +) / Double(dies.count),
                            chipMax: dies.max(),
                            ssd: ssd.flatMap { valid($0) ? $0 : nil },
                            battery: battery.flatMap { valid($0) ? $0 : nil })
    }
}

/// Lê as temperaturas. Não é Sendable: use sempre na mesma thread (a principal).
final class SensorReader {
    private static let temperatureType: Int64 = 15 // kIOHIDEventTypeTemperature
    private static let field = Int32(temperatureType << 16)

    private let client: HIDSystemClient?
    private let services: [HIDServiceClient]
    private let pick: SensorPlan.Pick

    init() {
        let client = IOHIDEventSystemClientCreate(kCFAllocatorDefault)?.takeRetainedValue()
        var list: [HIDServiceClient] = []
        if let client {
            let match: [String: Any] = ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5]
            _ = IOHIDEventSystemClientSetMatching(client, match as CFDictionary)
            list = (IOHIDEventSystemClientCopyServices(client)?.takeRetainedValue() as? [AnyObject]) ?? []
        }
        self.client = client
        let names = list.map {
            (IOHIDServiceClientCopyProperty($0, "Product" as CFString)?.takeRetainedValue() as? String) ?? ""
        }
        services = list
        pick = SensorPlan.pick(from: names)
    }

    /// nil se este Mac não expõe temperatura por essa interface.
    func read() -> Temperatures? {
        guard !pick.chip.isEmpty || pick.ssd != nil || pick.battery != nil else { return nil }
        let t = SensorReader.summarize(pick: pick, value: value(at:))
        return t.chip == nil && t.ssd == nil && t.battery == nil ? nil : t
    }

    private static func summarize(pick: SensorPlan.Pick, value: (Int) -> Double?) -> Temperatures {
        SensorPlan.summarize(chip: pick.chip.compactMap(value),
                             ssd: pick.ssd.flatMap(value), battery: pick.battery.flatMap(value))
    }

    private func value(at index: Int) -> Double? {
        guard let event = IOHIDServiceClientCopyEvent(services[index], SensorReader.temperatureType, 0, 0)?
            .takeRetainedValue() else { return nil }
        return IOHIDEventGetFloatValue(event, SensorReader.field)
    }
}
