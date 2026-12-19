import Darwin
import Foundation
import SwiftUI

/// Latência por ICMP (T2). OPCIONAL e desligada por padrão: é o único recurso do app que fala com a rede,
/// e só envia um pacote de ping ao endereço escolhido pelo usuário, enquanto o cartão está na tela.
enum Ping {
    /// Uma resposta em milissegundos, ou nil (sem resposta, tempo esgotado ou endereço inválido).
    /// Usa o soquete ICMP de datagrama do macOS, que não precisa de administrador.
    static func once(host: String, timeout: Double = 1.0, seq: UInt16) -> Double? {
        var hints = addrinfo(); hints.ai_family = AF_INET; hints.ai_socktype = SOCK_DGRAM
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &res) == 0, let info = res else { return nil }
        defer { freeaddrinfo(res) }
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var tv = timeval(tv_sec: 0, tv_usec: Int32(timeout * 1_000_000))
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var packet = [UInt8](repeating: 0, count: 16)
        packet[0] = 8 // echo request
        packet[6] = UInt8(seq >> 8); packet[7] = UInt8(seq & 0xFF)
        var sum: UInt32 = 0
        for i in stride(from: 0, to: packet.count, by: 2) { sum += UInt32(packet[i]) << 8 | UInt32(packet[i + 1]) }
        while sum >> 16 != 0 { sum = (sum & 0xFFFF) + (sum >> 16) }
        let ck = ~UInt16(sum & 0xFFFF)
        packet[2] = UInt8(ck >> 8); packet[3] = UInt8(ck & 0xFF)
        let start = DispatchTime.now().uptimeNanoseconds
        let sent = packet.withUnsafeBytes { sendto(fd, $0.baseAddress, packet.count, 0, info.pointee.ai_addr, info.pointee.ai_addrlen) }
        guard sent > 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: 128)
        let got = recv(fd, &buf, buf.count, 0)
        guard got > 0 else { return nil }
        return Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
    }
}

struct PingCard: View {
    @AppStorage("pingEnabled") private var enabled = false
    @AppStorage("pingHost") private var host = "1.1.1.1"
    @State private var values: [Double] = []
    @State private var sent = 0
    @State private var lost = 0

    private var jitter: Double {
        guard values.count > 1 else { return 0 }
        let diffs = zip(values, values.dropFirst()).map { abs($1 - $0) }
        return diffs.reduce(0, +) / Double(diffs.count)
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    CardTitle(text: L("Latency (ping)"), symbol: "timer", tint: Panel.network.tint)
                    Spacer()
                    Toggle("", isOn: $enabled).labelsHidden().toggleStyle(.switch)
                        .accessibilityLabel(L("Latency (ping)"))
                }
                if enabled {
                    HStack(spacing: 32) {
                        BigStat(label: L("Now"), value: values.last.map { String(format: "%.0f ms", $0) } ?? "–", size: 22)
                        BigStat(label: L("Jitter"), value: String(format: "%.1f ms", jitter), size: 22)
                        BigStat(label: L("Loss"), value: sent > 0 ? String(format: "%.0f%%", Double(lost) / Double(sent) * 100) : "–", size: 22)
                    }
                    LiveChart(lines: [ChartLine(id: "p", name: "ms", values: values, color: Panel.network.tint)],
                              height: 90, format: { String(format: "%.0f ms", $0) }, step: 2)
                    HStack {
                        Text(L("Target")).font(.system(size: 12)).foregroundStyle(.secondary)
                        TextField("1.1.1.1", text: $host).textFieldStyle(.roundedBorder).frame(width: 180)
                        Spacer()
                    }
                }
                Text(enabled ? L("Sends one small ping every 2 seconds to the target while this card is on screen.")
                             : L("Off by default. BarStats never touches the internet unless you turn this on."))
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        }
        .task(id: enabled ? host : "") {
            values = []; sent = 0; lost = 0
            guard enabled else { return }
            var seq: UInt16 = 0
            while !Task.isCancelled {
                seq &+= 1
                let h = host, s = seq
                let r = await Task.detached(priority: .utility) { Ping.once(host: h, seq: s) }.value
                sent += 1
                if let r { values.append(r); if values.count > LiveSeries.capacity { values.removeFirst() } } else { lost += 1 }
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
