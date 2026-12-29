/**
 * @see https://github.com/apple-oss-distributions/xnu/blob/main/bsd/sys/resource.h
 */
import AppKit

/**
 * Returns the process on whose behalf macOS runs another one, nil when macOS does not tell it.
 *
 * - the function is not in the public headers, so it is looked up by name
 */
let responsibleProcess: (@convention(c) (pid_t) -> pid_t)? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid")
    .map { unsafeBitCast($0, to: (@convention(c) (pid_t) -> pid_t).self) }

/** Reads the memory of a process as Activity Monitor counts it, or returns nil when the process is gone. */
func memoryFootprint(_ pid: pid_t) -> Int64? {
    var usage = rusage_info_v4()
    let status = withUnsafeMutablePointer(to: &usage) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
    }
    return status == 0 ? Int64(usage.ri_phys_footprint) : nil
}

/**
 * Adds up the memory of a browser with all its processes.
 *
 * - counts the processes that macOS runs for the browser
 * - returns nil when they cannot be told from the processes of other apps
 */
func browserMemory(_ app: NSRunningApplication) -> Int64? {
    let main = app.processIdentifier
    guard let responsibleProcess, let own = memoryFootprint(main) else {
        return nil
    }
    var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
    let found = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    return pids.prefix(max(0, Int(found))).filter { $0 > 0 && $0 != main && responsibleProcess($0) == main }.compactMap(memoryFootprint).reduce(own, +)
}
