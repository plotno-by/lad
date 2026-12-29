/**
 * @see https://github.com/microsoft/ProcexpForMac/blob/28449f0d08c6a7941341a5bb24a714b957c79b45/Sources/ProcexpModel/ProcessLifetime.swift
 * @see https://github.com/microsoft/ProcexpForMac/blob/28449f0d08c6a7941341a5bb24a714b957c79b45/Sources/ProcexpActions/ProcessActions.swift
 * @see https://developer.apple.com/documentation/appkit/nsrunningapplication
 */
import AppKit

/** Seconds that a process gets to disappear after it was asked or forced to quit. */
private let endTimeout = (asked: 10.0, forced: 5.0)

/** Parts of the interface of macOS that look like ordinary apps. */
private let interfaceApps: Set<String> = ["com.apple.dock", "com.apple.finder", "com.apple.loginwindow"]

/** Process that the user can end. macOS gives its number to another process later, so the start time tells them apart. */
struct ProcessTarget: Equatable {
    let pid: pid_t
    /** Start of the process in microseconds. */
    let start: UInt64
    let name: String
    /** Tells that the process is an app, which can save its files before it quits. */
    let isApp: Bool

    /** Tells whether this very process still runs. */
    var isRunning: Bool {
        startTime(pid) == start
    }
}

/** Reads the start of a process in microseconds, or returns nil when the process is gone or closed to the user. */
func startTime(_ pid: pid_t) -> UInt64? {
    var info = proc_bsdinfo()
    let size = Int32(MemoryLayout<proc_bsdinfo>.size)
    guard pid > 0, proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
        return nil
    }
    return info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec
}

/**
 * Finds the process that the user can end, or returns nil when the line of the process has no buttons.
 *
 * - leaves out this app
 * - leaves out the processes of macOS and of other users, except the ordinary apps of macOS
 */
func processTarget(_ process: ProcessEntry, name: String, path: String, app: String?, isSystem: Bool) -> ProcessTarget? {
    let pid = pid_t(process.pid)
    if pid == getpid() || pid > 0 && responsibleProcess?(pid) == getpid() || app.map({ isOwnApp(URL(fileURLWithPath: $0)) }) == true {
        return nil
    }
    guard pid > 1, process.user == Int(getuid()), let start = startTime(pid) else {
        return nil
    }
    let running = NSRunningApplication(processIdentifier: pid)
    let isApp = running.map { $0.activationPolicy != .prohibited && $0.bundleURL?.pathExtension == "app" } ?? false
    let isOrdinary = running?.activationPolicy == .regular && !interfaceApps.contains(running?.bundleIdentifier?.lowercased() ?? "")
    guard isSystem ? isOrdinary : !interfaceApps.contains(running?.bundleIdentifier?.lowercased() ?? "") else {
        return nil
    }
    return ProcessTarget(pid: pid, start: start, name: name, isApp: isApp)
}

/**
 * Ends a process and tells whether it is gone.
 *
 * - checks right before it that the number still belongs to the same process
 * - asks an app as its Quit command does, and any other process with the usual signal
 * - waits until the process disappears
 */
private func end(_ target: ProcessTarget, isForced: Bool) -> Bool {
    guard target.isRunning else {
        return true
    }
    if target.isApp, let app = NSRunningApplication(processIdentifier: target.pid) {
        _ = isForced ? app.forceTerminate() : app.terminate()
    } else {
        kill(target.pid, isForced ? SIGKILL : SIGTERM)
    }
    let limit = Date().addingTimeInterval(isForced ? endTimeout.forced : endTimeout.asked)
    while target.isRunning, Date() < limit {
        Thread.sleep(forTimeInterval: 0.25)
    }
    return !target.isRunning
}

/** Opens Activity Monitor. */
func openActivityMonitor() {
    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") {
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

extension Model {
    /**
     * Ends a process in the background.
     *
     * - takes its lines out of the lists at once when it is gone
     * - offers to force it when it has not quit, and never does so without the user
     * - collects the lists again
     */
    func startEnding(_ target: ProcessTarget, isForced: Bool) {
        ending.insert(target.pid)
        DispatchQueue.global(qos: .userInitiated).async {
            let isGone = end(target, isForced: isForced)
            DispatchQueue.main.async {
                self.ending.remove(target.pid)
                if isGone {
                    self.removeLines { $0.target == target }
                } else if self.question == nil {
                    self.question = isForced ? .stillRunning(target) : .forcing(target)
                }
                sections.indices.filter { sections[$0].isLast }.forEach(self.reload)
            }
        }
    }

    /** Takes lines out of the cards of all sections. */
    func removeLines(where isGone: (Row) -> Bool) {
        for (index, report) in reports {
            for card in report.rows.indices where report.rows[card].children.contains(where: isGone) {
                reports[index]?.rows[card].children.removeAll(where: isGone)
            }
        }
    }
}
