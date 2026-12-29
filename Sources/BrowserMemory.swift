/**
 * @see https://github.com/apple-oss-distributions/xnu/blob/main/bsd/sys/resource.h
 * @see https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/API/Cocoa/WKWebViewPrivate.h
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

/** Memory of a tab: its own, or the memory that it shares with other tabs of the same process. */
enum TabMemory {
    case own(Int64)
    /** The first tab of a process shows the memory of all its tabs. */
    case common(Int64, tabs: Int)
    case shared

    var text: String {
        switch self {
        case .own(let bytes): return formatMemory(bytes)
        case .common(let bytes, let tabs):
            let text = "\(formatMemory(bytes)) for \(tabs) tabs"
            return tr(text, text, text)
        case .shared: return tr("shared", "shared", "shared")
        }
    }
}

/**
 * Tells the memory of each tab by the processes of the tabs.
 *
 * - returns the tabs in the order in which they are shown: the tabs of one process stand together
 * - gives no memory to a tab without a process
 */
func tabMemories(_ processes: [pid_t?], footprint: (pid_t) -> Int64? = memoryFootprint) -> [(index: Int, memory: TabMemory?)] {
    let groups = Dictionary(grouping: processes.indices.filter { processes[$0] != nil }) { processes[$0]! }
    return processes.indices.flatMap { index -> [(index: Int, memory: TabMemory?)] in
        guard let pid = processes[index], let group = groups[pid] else {
            return [(index, nil)]
        }
        guard group.first == index else {
            return []
        }
        guard let bytes = footprint(pid) else {
            return group.map { ($0, nil) }
        }
        return group.count == 1 ? [(index, .own(bytes))] : group.map { ($0, $0 == index ? .common(bytes, tabs: group.count) : .shared) }
    }
}
