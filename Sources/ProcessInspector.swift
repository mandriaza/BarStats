import Darwin
import Foundation

/// Um processo de um app, com o que o macOS deixa ler sem administrador.
struct ProcessDetail: Sendable, Identifiable {
    let pid: pid_t
    let parent: pid_t
    let name: String
    let threads: Int
    let openFiles: Int
    let started: Date?
    let path: String?
    var id: pid_t { pid }
}

/// Um soquete de rede aberto por um processo do app.
struct SocketDetail: Sendable, Identifiable {
    let pid: pid_t
    let proto: String      // "TCP" ou "UDP"
    let local: String
    let remote: String     // vazio em soquete que só escuta
    let state: String      // "Listen", "Established"…; vazio em UDP
    let id = UUID()
}

struct AppInspection: Sendable {
    var processes: [ProcessDetail] = []
    var sockets: [SocketDetail] = []
    var started: Date? { processes.compactMap(\.started).min() }
    var threads: Int { processes.reduce(0) { $0 + $1.threads } }
    var openFiles: Int { processes.reduce(0) { $0 + $1.openFiles } }
}

/// Leitura sob demanda (só quando o usuário abre o detalhe de um app): processos, threads, arquivos
/// abertos, portas e conexões. Só leitura, via libproc; processos de outros usuários ficam de fora.
enum ProcessInspector {
    static func inspect(name: String, bundlePath: String?) -> AppInspection {
        var out = AppInspection()
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return out }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let bytes = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard bytes > 0 else { return out }
        for pid in pids.prefix(Int(bytes) / MemoryLayout<pid_t>.stride) where pid > 0 {
            var buffer = [CChar](repeating: 0, count: 4096)
            let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
            let path = length > 0 ? String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self) : nil
            var nameBuffer = [CChar](repeating: 0, count: 256)
            proc_name(pid, &nameBuffer, UInt32(nameBuffer.count))
            let procName = String(decoding: nameBuffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
            if let bundlePath {
                guard let path, path.hasPrefix(bundlePath + "/") else { continue }
            } else {
                let shown = ProcessSampler.readableName(procName.isEmpty ? (path.map { ($0 as NSString).lastPathComponent } ?? "") : procName, path: path)
                guard shown == name, path == nil || !(path!.contains(".app/")) else { continue }
            }
            out.processes.append(detail(pid: pid, name: procName, path: path))
            out.sockets += sockets(pid: pid)
        }
        out.processes.sort { $0.pid < $1.pid }
        return out
    }

    private static func detail(pid: pid_t, name: String, path: String?) -> ProcessDetail {
        var bsd = proc_bsdinfo()
        let okBSD = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsd, Int32(MemoryLayout<proc_bsdinfo>.size)) > 0
        var task = proc_taskinfo()
        let okTask = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, Int32(MemoryLayout<proc_taskinfo>.size)) > 0
        let fdBytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        return ProcessDetail(pid: pid, parent: okBSD ? pid_t(bsd.pbi_ppid) : 0, name: name,
                             threads: okTask ? Int(task.pti_threadnum) : 0,
                             openFiles: fdBytes > 0 ? Int(fdBytes) / MemoryLayout<proc_fdinfo>.stride : 0,
                             started: okBSD ? Date(timeIntervalSince1970: TimeInterval(bsd.pbi_start_tvsec)) : nil,
                             path: path)
    }

    static func sockets(pid: pid_t) -> [SocketDetail] {
        let size = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard size > 0 else { return [] }
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(size) / MemoryLayout<proc_fdinfo>.stride)
        let got = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, size)
        guard got > 0 else { return [] }
        var out: [SocketDetail] = []
        for fd in fds.prefix(Int(got) / MemoryLayout<proc_fdinfo>.stride) where fd.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) {
            var info = socket_fdinfo()
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &info, Int32(MemoryLayout<socket_fdinfo>.size)) > 0 else { continue }
            let kind = info.psi.soi_kind
            if kind == Int32(SOCKINFO_TCP) {
                let t = info.psi.soi_proto.pri_tcp
                out.append(make(pid, "TCP", t.tcpsi_ini, state: tcpState(t.tcpsi_state)))
            } else if kind == Int32(SOCKINFO_IN), info.psi.soi_protocol == IPPROTO_UDP {
                out.append(make(pid, "UDP", info.psi.soi_proto.pri_in, state: ""))
            }
        }
        return out
    }

    private static func make(_ pid: pid_t, _ proto: String, _ i: in_sockinfo, state: String) -> SocketDetail {
        let lport = Int(UInt16(bigEndian: UInt16(truncatingIfNeeded: i.insi_lport)))
        let fport = Int(UInt16(bigEndian: UInt16(truncatingIfNeeded: i.insi_fport)))
        let v4 = (i.insi_vflag & UInt8(INI_IPV4)) != 0
        func addr(_ a: in4in6_addr, port: Int, local: Bool) -> String {
            var text = "*"
            if v4 {
                var x = a.i46a_addr4
                var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                if inet_ntop(AF_INET, &x, &buf, socklen_t(buf.count)) != nil { text = String(cString: buf) }
                if text == "0.0.0.0" { text = "*" }
            }
            return port == 0 ? text : "\(text):\(port)"
        }
        func addr6(_ a: in6_addr, port: Int) -> String {
            var x = a
            var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            var text = inet_ntop(AF_INET6, &x, &buf, socklen_t(buf.count)) != nil ? String(cString: buf) : "*"
            if text == "::" { text = "*" }
            return port == 0 ? text : "[\(text)]:\(port)"
        }
        let local = v4 ? addr(i.insi_laddr.ina_46, port: lport, local: true) : addr6(i.insi_laddr.ina_6, port: lport)
        let remote = fport == 0 ? "" : (v4 ? addr(i.insi_faddr.ina_46, port: fport, local: false) : addr6(i.insi_faddr.ina_6, port: fport))
        return SocketDetail(pid: pid, proto: proto, local: local, remote: remote, state: state)
    }

    private static func tcpState(_ s: Int32) -> String {
        switch s {
        case 1: "Listen"
        case 2: "SYN sent"
        case 3: "SYN received"
        case 4: "Established"
        case 5: "Close wait"
        case 6: "FIN wait 1"
        case 7: "Closing"
        case 8: "Last ACK"
        case 9: "FIN wait 2"
        case 10: "Time wait"
        default: "Closed"
        }
    }
}

/// Conexões de rede abertas agora, por app (T2). Só TCP estabelecido e portas que escutam; só leitura.
struct AppConnections: Sendable, Identifiable {
    let name: String
    let bundlePath: String?
    let established: [SocketDetail]
    let listening: [SocketDetail]
    var id: String { name + (bundlePath ?? "") }
}

enum ConnectionReader {
    static func read() -> [AppConnections] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let bytes = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard bytes > 0 else { return [] }
        var groups: [String: (name: String, path: String?, est: [SocketDetail], lis: [SocketDetail])] = [:]
        for pid in pids.prefix(Int(bytes) / MemoryLayout<pid_t>.stride) where pid > 0 {
            let socks = ProcessInspector.sockets(pid: pid).filter { $0.state == "Established" || $0.state == "Listen" }
            if socks.isEmpty { continue }
            var buffer = [CChar](repeating: 0, count: 4096)
            let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
            let path = length > 0 ? String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self) : nil
            var name: String, bundle: String?
            if let path, let r = path.range(of: ".app/") {
                bundle = String(path[..<r.lowerBound]) + ".app"
                name = ((bundle! as NSString).lastPathComponent as NSString).deletingPathExtension
            } else {
                var nb = [CChar](repeating: 0, count: 256)
                proc_name(pid, &nb, UInt32(nb.count))
                let raw = String(decoding: nb.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
                name = ProcessSampler.readableName(raw.isEmpty ? "pid \(pid)" : raw, path: path)
                bundle = nil
            }
            let key = bundle ?? "proc:" + name
            var g = groups[key] ?? (name, bundle, [], [])
            g.est += socks.filter { $0.state == "Established" }
            g.lis += socks.filter { $0.state == "Listen" }
            groups[key] = g
        }
        return groups.values.map { AppConnections(name: $0.name, bundlePath: $0.path, established: $0.est, listening: $0.lis) }
            .sorted { ($0.established.count, $0.listening.count) > ($1.established.count, $1.listening.count) }
    }
}
