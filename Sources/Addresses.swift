import Foundation
import Darwin
import SystemConfiguration  // exige -framework SystemConfiguration no swiftc

/// Endereços locais de uma interface física ativa.
struct LocalAddress: Equatable {
    let interface: String   // "en0"
    let name: String        // "Wi-Fi", "Ethernet" ou o nome do SystemConfiguration / BSD
    let ipv4: String?
    let ipv6: String?       // global (nem link-local nem ULA)
}

/// FONTE: getifaddrs (endereços e flags) + SCNetworkInterfaceCopyAll (tipo/nome da interface).
/// Tudo local; nenhuma consulta de rede e nenhum IP público.
/// Só en*; loopback, utun/VPN, bridge, awdl, llw etc. ficam de fora por não começarem com "en".
enum AddressReader {
    struct Raw: Equatable {
        let interface: String
        let up: Bool          // IFF_UP && IFF_RUNNING
        let loopback: Bool
        let address: String   // textual
        let isIPv6: Bool
    }

    static func read() -> [LocalAddress] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [] }
        defer { freeifaddrs(first) }
        var raw: [Raw] = []
        var p: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = p {
            defer { p = cur.pointee.ifa_next }
            guard let sa = cur.pointee.ifa_addr else { continue }
            let fam = Int32(sa.pointee.sa_family)
            guard fam == AF_INET || fam == AF_INET6 else { continue }
            var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(sa, socklen_t(sa.pointee.sa_len), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let flags = Int32(cur.pointee.ifa_flags)
            raw.append(Raw(interface: String(cString: cur.pointee.ifa_name),
                           up: flags & IFF_UP != 0 && flags & IFF_RUNNING != 0,
                           loopback: flags & IFF_LOOPBACK != 0,
                           address: String(decoding: buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self), isIPv6: fam == AF_INET6))
        }
        return addresses(from: raw, kinds: interfaceKinds())
    }

    /// BSD name -> (tipo SC, nome localizado), só para interfaces físicas conhecidas.
    private static func interfaceKinds() -> [String: (type: String, display: String)] {
        var out: [String: (String, String)] = [:]
        for i in (SCNetworkInterfaceCopyAll() as? [SCNetworkInterface]) ?? [] {
            guard let bsd = SCNetworkInterfaceGetBSDName(i) as String? else { continue }
            out[bsd] = ((SCNetworkInterfaceGetInterfaceType(i) as String?) ?? "",
                        (SCNetworkInterfaceGetLocalizedDisplayName(i) as String?) ?? "")
        }
        return out
    }

    /// Pura: filtra (en*, ativa, sem loopback, sem 169.254/fe80/ULA/::1), agrupa por interface,
    /// escolhe 1 IPv4 e 1 IPv6 global, nomeia (Wi-Fi/Ethernet) e ordena por en0, en1, en2...
    static func addresses(from raw: [Raw], kinds: [String: (type: String, display: String)]) -> [LocalAddress] {
        var v4: [String: String] = [:], v6: [String: String] = [:]
        for r in raw where r.up && !r.loopback && isPhysical(r.interface) {
            // Remove escopo "%en0" que o getnameinfo põe em IPv6.
            let a = r.address.split(separator: "%").first.map(String.init) ?? r.address
            if r.isIPv6 {
                if isGlobalIPv6(a), v6[r.interface] == nil { v6[r.interface] = a }
            } else if !a.hasPrefix("169.254."), a != "0.0.0.0", v4[r.interface] == nil {
                v4[r.interface] = a
            }
        }
        return Set(v4.keys).union(v6.keys).sorted { index($0) < index($1) }.map { ifc in
            LocalAddress(interface: ifc, name: friendlyName(ifc, kinds[ifc]), ipv4: v4[ifc], ipv6: v6[ifc])
        }
    }

    static func isPhysical(_ name: String) -> Bool {
        name.hasPrefix("en") && name.dropFirst(2).allSatisfy(\.isNumber) && name.count > 2
    }
    private static func index(_ name: String) -> Int { Int(name.dropFirst(2)) ?? Int.max }

    /// Global = 2000::/3 (descarta ::1, fe80::/10 link-local, fc00::/7 ULA, multicast).
    static func isGlobalIPv6(_ a: String) -> Bool {
        guard let c = a.lowercased().first else { return false }
        return c == "2" || c == "3"
    }

    static func friendlyName(_ ifc: String, _ kind: (type: String, display: String)?) -> String {
        if let k = kind {
            if k.type == (kSCNetworkInterfaceTypeIEEE80211 as String) { return "Wi-Fi" }
            if k.type == (kSCNetworkInterfaceTypeEthernet as String) { return "Ethernet" }
            if !k.display.isEmpty { return k.display }
        }
        return ifc
    }
}
