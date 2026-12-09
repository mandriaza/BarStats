import Darwin
import Foundation

// Mede um processo por alguns segundos: % médio de CPU (de um núcleo), despertares por segundo
// e memória (footprint). Uso: cput PID SEGUNDOS
guard CommandLine.arguments.count == 3, let pid = pid_t(CommandLine.arguments[1]),
      let seconds = Double(CommandLine.arguments[2]) else {
    print("uso: cput PID SEGUNDOS")
    exit(2)
}

func read() -> rusage_info_v4? {
    var info = rusage_info_v4()
    let status = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
    }
    return status == 0 ? info : nil
}

var timebase = mach_timebase_info_data_t()
mach_timebase_info(&timebase)
guard let before = read() else { print("sem acesso ao processo"); exit(1) }
Thread.sleep(forTimeInterval: seconds)
guard let after = read() else { print("o processo saiu"); exit(1) }

let ticks = (after.ri_user_time + after.ri_system_time) - (before.ri_user_time + before.ri_system_time)
let cpuSeconds = Double(ticks) * Double(timebase.numer) / Double(timebase.denom) / 1e9
let wakeups = (after.ri_pkg_idle_wkups + after.ri_interrupt_wkups)
    - (before.ri_pkg_idle_wkups + before.ri_interrupt_wkups)
print(String(format: "cpu=%.2f%% | despertares/s=%.1f | memória=%.1f MB",
             cpuSeconds / seconds * 100, Double(wakeups) / seconds,
             Double(after.ri_phys_footprint) / 1_048_576))
