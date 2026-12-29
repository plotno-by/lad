/**
 * @see https://developer.apple.com/documentation/appkit/nsworkspace/runningapplications
 * @see https://developer.apple.com/documentation/foundation/filemanager/displayname(atpath:)
 */
import AppKit

/** Number of processes in the lists by load and by memory. */
let processLimit = 10

/** App that does not react to the user. */
struct FrozenApp {
    let name: String
    let path: String?
}

/** Number that the window server gives to a process. */
private struct ProcessSerial {
    var high: UInt32 = 0
    var low: UInt32 = 0
}

/** Finds a function of macOS that is not in the public headers. */
private func hiddenFunction<T>(_ name: String, as type: T.Type) -> T? {
    dlsym(UnsafeMutableRawPointer(bitPattern: -2), name).map { unsafeBitCast($0, to: type) }
}

private let connection = hiddenFunction("CGSMainConnectionID", as: (@convention(c) () -> Int32).self)
private let isUnresponsive = hiddenFunction("CGSEventIsAppUnresponsive", as: (@convention(c) (Int32, UnsafeRawPointer) -> Bool).self)
private let readSerial = hiddenFunction("GetProcessForPID", as: (@convention(c) (pid_t, UnsafeMutableRawPointer) -> Int32).self)

/**
 * Finds the apps that do not react to the user, or returns nil when macOS does not tell it.
 *
 * - asks the window server, which marks an app some seconds after it stops taking the clicks
 * - covers only apps, because a process without windows takes no clicks
 */
func frozenApps() -> [FrozenApp]? {
    guard let connection, let isUnresponsive, let readSerial else {
        return nil
    }
    let own = connection()
    return NSWorkspace.shared.runningApplications.filter { app in
        var serial = ProcessSerial()
        return readSerial(app.processIdentifier, &serial) == 0 && isUnresponsive(own, &serial)
    }.map { FrozenApp(name: $0.localizedName ?? $0.bundleIdentifier ?? "", path: $0.bundleURL?.path) }
}

/** Returns the outermost app that contains a program. */
private func enclosingApp(_ path: String) -> String? {
    path.range(of: ".app/").map { path[..<$0.lowerBound] + ".app" }
}

/** Reads the real path of the program of a process. */
private func programPath(_ pid: pid_t) -> String? {
    var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
    return proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : nil
}

/**
 * Makes the line of a process.
 *
 * - names the app that contains the program, or the app for which macOS runs it
 * - names macOS for the other programs from the system folders
 */
private func processRow(_ process: ProcessEntry, value: String) -> Row {
    let pid = pid_t(process.pid)
    let path = programPath(pid) ?? process.path
    let name = (path as NSString).lastPathComponent
    let responsible = pid > 0 ? responsibleProcess?(pid) : nil
    let app = enclosingApp(path) ?? responsible.flatMap { $0 > 0 && $0 != pid ? programPath($0) : nil }.flatMap(enclosingApp)
    let isSystem = pid == 0 || ["/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/bin/"].contains(where: path.hasPrefix)
    let source = app.map { (FileManager.default.displayName(atPath: $0) as NSString) }.map { $0.pathExtension == "app" ? $0.deletingPathExtension : $0 as String } ?? (isSystem ? "macOS" : "")
    return Row(title: name, value: value, process: systemProcess(process.pid), app: app, isProcess: true, source: source == name ? "" : source, target: processTarget(process, name: name, path: path, app: app, isSystem: isSystem))
}

/** Makes the cards with the frozen apps and with the processes that load the processor and the memory most. */
func processCards(_ processes: [ProcessEntry], frozen: [FrozenApp]?) -> [Row] {
    var cards: [Row] = []
    if let frozen {
        let title = "Not responding"
        let count = plural(frozen.count, "app", "apps")
        let state = "not responding"
        cards.append(Row(title: tr(title, title, title), value: frozen.isEmpty ? nothing : tr(count, count, count), children: frozen.map { Row(title: $0.name, detail: tr(state, state, state), app: $0.path, isProcess: true) }, isCard: true))
    }
    let limit = "top \(processLimit)"
    let busy = processes.sorted { $0.load > $1.load }.prefix(processLimit).map { process in
        processRow(process, value: (process.load / 100).formatted(.percent.precision(.fractionLength(1)).locale(Language.current.locale)))
    }
    let large = processes.sorted { $0.memory > $1.memory }.prefix(processLimit).map { processRow($0, value: formatMemory($0.memory)) }
    cards.append(Row(title: "CPU", detail: tr(limit, limit, limit), children: busy, isCard: true, hasMonitor: true))
    let memory = "Memory"
    cards.append(Row(title: tr(memory, "Памяць", "Память"), detail: tr(limit, limit, limit), children: large, isCard: true, hasMonitor: true))
    return cards
}
