/**
 * @see https://developer.apple.com/documentation/foundation/filemanager/removeitem(atpath:)
 * @see https://developer.apple.com/documentation/kernel/1502546-host_statistics
 * @see https://developer.apple.com/documentation/coregraphics/cgeventsource/secondssincelasteventtype(_:eventtype:)
 * @see https://doc.rust-lang.org/cargo/reference/build-cache.html
 * @see https://github.com/apple-oss-distributions/xnu/blob/main/libsyscall/wrappers/libproc/libproc.h
 */
import AppKit

/** Time without changes after which a build folder or a log may be deleted. */
let settledAge = 86400.0

/** Share of the processor time from which the Mac counts as busy. */
let busyShare = 0.7

/** Seconds without input after which the Mac counts as idle. */
let idleTime = 600.0

/** Folders in the caches of the user that are safe to delete, with the names of the processes that use them. */
let knownCaches: [(folder: String, users: Set<String>)] = [
    ("Google/Chrome", ["Google Chrome"]),
    ("Firefox", ["firefox"]),
    ("Homebrew", ["brew", "ruby"]),
    ("pip", ["pip", "pip3", "python", "python3", "Python"]),
    ("Yarn", ["yarn", "node"]),
    ("typescript", ["node"]),
    ("go-build", ["go"]),
]

/** Form of a cache name that is the bundle identifier of an application. */
let identifierPattern = "^[a-z]{2,10}(\\.[a-z0-9_-]+){2,}$"

/** Parts of bundle identifiers that do not name an application. */
let commonNameParts: Set<String> = ["desktop", "helper", "client", "macos", "electron", "agent", "launcher", "service"]

/** Rule that starts the cleaning without the button. */
enum Schedule: String, CaseIterable {
    case never
    case idle
    case daily

    /** Name in the list of rules. */
    var title: String {
        switch self {
        case .never: return tr("Never", "Ніколі", "Никогда")
        case .idle: return tr("When the Mac is idle for over 10 minutes", "Калі Mac неактыўны больш за 10 хвілін", "Если Mac не активен больше 10 минут")
        case .daily: return tr("Once a day", "Раз на суткі", "Раз в сутки")
        }
    }

    /** Name on the button that opens the list. */
    var label: String {
        switch self {
        case .never: return tr("Auto-clean: never", "Аўтаачыстка: ніколі", "Автоочистка: никогда")
        case .idle: return tr("Auto-clean: when idle", "Аўтаачыстка: падчас прастою", "Автоочистка: при простое")
        case .daily: return tr("Auto-clean: daily", "Аўтаачыстка: раз на суткі", "Автоочистка: раз в сутки")
        }
    }
}

/** Kind of files that can be deleted without a loss. */
struct CleanableKind {
    /** Name under which the whole kind is excluded. */
    let key: String
    let title: String
    var paths: [String]
    /** Tells whether nobody uses an item now. */
    let isUnused: (String, Activity) -> Bool
}

/** Lists the paths of the items in a folder. */
private func items(_ folder: String) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).map { folder + "/" + $0 }
}

/** Returns the date of the last change of an item, or nil when it cannot be read. */
private func changeDate(_ path: String) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
}

/** Tells whether an item and the two levels under it have no recent changes. */
private func isSettled(_ path: String) -> Bool {
    let children = items(path)
    return ([path] + children + children.flatMap(items)).allSatisfy {
        changeDate($0).map { Date().timeIntervalSince($0) > settledAge } ?? false
    }
}

/** Names, programs and working folders of the running processes. */
struct Activity {
    let names: Set<String>
    /** Real paths of the programs and the working folders. */
    let paths: Set<String>
    /** Words from the names and the bundle identifiers of the running applications. */
    let words: Set<String>

    /**
     * Reads the current state of the Mac.
     *
     * - takes the names from the process table
     * - asks the kernel for the program and the working folder of every process
     * - splits the names of the running applications into words
     */
    static func read() -> Activity {
        let processes = readProcesses()
        var paths = Set<String>()
        for process in processes {
            var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
            if proc_pidpath(Int32(process.pid), &buffer, UInt32(buffer.count)) > 0 {
                paths.insert(String(cString: buffer))
            }
            var info = proc_vnodepathinfo()
            let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
            if proc_pidinfo(Int32(process.pid), PROC_PIDVNODEPATHINFO, 0, &info, size) == size {
                paths.insert(withUnsafeBytes(of: &info.pvi_cdir.vip_path) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) })
            }
        }
        let words = NSWorkspace.shared.runningApplications.flatMap { application in
            [application.bundleIdentifier, application.localizedName].compactMap { $0?.lowercased() }
                .flatMap { $0.split { !$0.isLetter && !$0.isNumber }.map(String.init) }
        }.filter { $0.count >= 4 && !commonNameParts.contains($0) }
        return Activity(names: Set(processes.map(\.name)), paths: paths, words: Set(words))
    }

    /** Tells whether a process has one of the names. */
    func runs(_ names: Set<String>) -> Bool {
        !self.names.isDisjoint(with: names)
    }

    /** Tells whether a process was started from a folder or works in it. */
    func uses(_ folder: String) -> Bool {
        paths.contains { $0 == folder || $0.hasPrefix(folder + "/") }
    }
}

/** Lists the paths of the running commands of other programs and the folders from which servers work. */
private struct Sites {
    /** Full commands, with their arguments. */
    let commands: [String]
    /** Files and folders that the arguments name relative to the working folder. */
    let arguments: Set<String>
    /** Working folders of the servers and the folders of the files in their arguments. */
    let servers: Set<String>

    /** Reads the working folder of a process, or returns nil for a process of another user. */
    private static func workingFolder(_ pid: Int) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(Int32(pid), PROC_PIDVNODEPATHINFO, 0, &info, size) == size else {
            return nil
        }
        return withUnsafeBytes(of: &info.pvi_cdir.vip_path) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
    }

    /**
     * Reads the running commands, or returns nil when the list cannot be read.
     *
     * - leaves out the commands of this app
     * - counts a process that waits for connections as a server
     */
    static func read() -> Sites? {
        let list = run("/bin/ps", ["-axwwo", "pid=,ppid=,args="])
        let sockets = run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-Fp"])
        guard list.status == 0, sockets.status == 0 || sockets.status == 1 else {
            return nil
        }
        let listening = Set(sockets.output.split(separator: "\n").compactMap { $0.hasPrefix("p") ? Int($0.dropFirst()) : nil })
        let own = Int(getpid())
        var commands: [String] = []
        var arguments = Set<String>()
        var servers = Set<String>()
        for line in list.output.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 2)
            guard parts.count == 3, let pid = Int(parts[0]), let parent = Int(parts[1]), pid != own, parent != own else {
                continue
            }
            commands.append(String(parts[2]))
            let folder = workingFolder(pid)
            let named = parts[2].split(separator: " ").filter { !$0.hasPrefix("-") }.compactMap { argument -> String? in
                if argument.hasPrefix("/") {
                    return URL(fileURLWithPath: String(argument)).standardizedFileURL.path
                }
                return folder.map { URL(fileURLWithPath: $0 + "/" + argument).standardizedFileURL.path }
            }
            arguments.formUnion(named)
            if listening.contains(pid) {
                servers.formUnion(([folder].compactMap { $0 } + named.map { ($0 as NSString).deletingLastPathComponent }).filter { $0.hasPrefix(home + "/") })
            }
        }
        return Sites(commands: commands, arguments: arguments, servers: servers)
    }

    /** Tells whether a command names the project or a server works from a folder around it. */
    func use(_ project: String) -> Bool {
        commands.contains { $0.contains(project) } || arguments.contains { $0 == project || $0.hasPrefix(project + "/") }
            || servers.contains { project == $0 || project.hasPrefix($0 + "/") }
    }
}

/**
 * Tells whether a build holds a program that somebody can run or give away.
 *
 * - looks for the server that Next.js puts together for a deployment
 * - looks for programs and installers in the folders of the profiles, also under the name of a platform
 * - looks for files that the build tool does not put next to its marks
 */
private func hasProgram(_ path: String) -> Bool {
    let files = FileManager.default
    if path.hasSuffix("/.next") {
        return !items(path + "/standalone").isEmpty
    }
    func isFolder(_ path: String) -> Bool {
        var isFolder: ObjCBool = false
        return files.fileExists(atPath: path, isDirectory: &isFolder) && isFolder.boolValue
    }
    let children = items(path)
    let isForeign = children.contains { !isFolder($0) && !($0 as NSString).lastPathComponent.hasPrefix(".") && !$0.hasSuffix("/CACHEDIR.TAG") }
    let folders = children.filter(isFolder)
    let profiles = folders.flatMap { folder in
        files.fileExists(atPath: folder + "/deps") ? [folder] : [folder] + items(folder).filter(isFolder)
    }
    return isForeign || !items(path + "/distrib").isEmpty || profiles.contains { folder in
        !items(folder + "/bundle").isEmpty || items(folder).contains { !isFolder($0) && files.isExecutableFile(atPath: $0) }
    }
}

/**
 * Tells whether a folder is an old build that nobody uses now.
 *
 * - checks the marks of the build tool
 * - checks that the folder has no recent changes and no finished programs
 * - checks that no process works in the project and no site runs from it
 */
private func isUnusedBuild(_ path: String, _ activity: Activity) -> Bool {
    let project = (path as NSString).deletingLastPathComponent
    let isBuild = path.hasSuffix("/.next")
        ? FileManager.default.fileExists(atPath: project + "/package.json")
        : FileManager.default.fileExists(atPath: path + "/CACHEDIR.TAG") && FileManager.default.fileExists(atPath: path + "/.rustc_info.json")
    return isBuild && !activity.uses(project) && isSettled(path) && !hasProgram(path) && Sites.read()?.use(project) == false
}

/**
 * Tells whether a cache can be deleted.
 *
 * - accepts the known folders when their programs are not running
 * - accepts the folders named after the bundle identifier of an application that is not running
 * - rejects the caches of macOS and the updates that wait for an installation
 */
private func isUnusedCache(_ path: String, _ activity: Activity) -> Bool {
    if let known = knownCaches.first(where: { path == home + "/Library/Caches/" + $0.folder }) {
        return !activity.runs(known.users) && !activity.uses(path)
    }
    let name = (path as NSString).lastPathComponent.lowercased()
    return name.range(of: identifierPattern, options: .regularExpression) != nil && !name.hasPrefix("com.apple.") && !name.hasSuffix(".shipit")
        && !activity.words.contains(where: name.contains) && !activity.uses(path)
}

/** Lists the caches, the temporary files and the logs, by kind. */
func commonKinds() -> [CleanableKind] {
    [
        CleanableKind(
            key: "kind:caches", title: tr("App caches", "Кэш праграм", "Кэш программ"),
            paths: knownCaches.map { home + "/Library/Caches/" + $0.folder } + items(home + "/Library/Caches").filter { path in !knownCaches.contains { path.hasSuffix("/Caches/" + $0.folder) } },
            isUnused: isUnusedCache),
        CleanableKind(
            key: "kind:packages", title: tr("Package caches", "Кэш пакетаў", "Кэш пакетов"),
            paths: ["/.npm/_cacache", "/.bun/install/cache", "/.cargo/registry"].map { home + $0 },
            isUnused: { path, activity in !activity.runs(["cargo", "rustc", "rust-analyzer", "npm", "npx", "bun", "bunx", "pnpm", "node"]) && !activity.uses(path) }),
        CleanableKind(
            key: "kind:xcode", title: tr("Temporary Xcode files", "Часовыя файлы Xcode", "Временные файлы Xcode"),
            paths: items(home + "/Library/Developer/Xcode/DerivedData"),
            isUnused: { path, activity in !activity.runs(["Xcode", "xcodebuild"]) && !activity.uses(path) && isSettled(path) }),
        CleanableKind(
            key: "kind:logs", title: tr("App logs", "Журналы праграм (логі)", "Журналы программ (логи)"),
            paths: items(home + "/Library/Logs"), isUnused: { path, _ in isSettled(path) }),
    ]
}

/** Name under which all builds are excluded. */
let buildsKey = "kind:builds"

/** Lists the builds of projects. */
func buildsKind() -> CleanableKind {
    CleanableKind(key: buildsKey, title: buildsPhrase.text, paths: projectFolders(["target", ".next"]), isUnused: isUnusedBuild)
}

/** Leaves in the kinds only the items that can be deleted now. */
func usable(_ kinds: [CleanableKind]) -> [CleanableKind] {
    let activity = Activity.read()
    return kinds.map { kind in
        var kind = kind
        kind.paths = kind.paths.filter { isDeletable($0) && kind.isUnused($0, activity) }
        return kind
    }
}

/** Tells whether a path is a real item inside the home folder, not reached through a link. */
func isDeletable(_ path: String) -> Bool {
    guard path.hasPrefix(home + "/"), FileManager.default.fileExists(atPath: path) else {
        return false
    }
    return URL(fileURLWithPath: path).resolvingSymlinksInPath().path == path
}

/**
 * Deletes the files of every kind.
 *
 * - lists the files again, because the running programs could change
 * - stops when the rule of the cleaning no longer allows it
 * - skips the excluded kinds and items, and the items with something excluded inside
 * - checks right before the deletion that nobody uses the item
 * - returns the number of freed bytes
 */
func clean(while isAllowed: () -> Bool = { true }) -> Int64 {
    var freed: Int64 = 0
    for kind in usable(commonKinds() + [buildsKind()]) {
        let sizes = diskUsage(kind.paths)
        for path in kind.paths {
            guard isAllowed() else {
                return max(0, freed)
            }
            let excluded = excludedKeys()
            guard !excluded.contains(kind.key), protectingKeys(path, in: excluded).isEmpty, isDeletable(path), kind.isUnused(path, .read()) else {
                continue
            }
            try? FileManager.default.removeItem(atPath: path)
            freed += (sizes[path] ?? 0) - (FileManager.default.fileExists(atPath: path) ? diskUsage(path) ?? 0 : 0)
        }
    }
    return max(0, freed)
}

/** Measures the share of the processor time that all programs used between two calls. */
final class LoadMeter {
    private var previous = LoadMeter.ticks()

    /** Returns the used and the total number of processor ticks. */
    private static func ticks() -> (used: Double, total: Double) {
        var info = host_cpu_load_info()
        var size = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &size)
            }
        }
        guard status == KERN_SUCCESS else {
            return (0, 0)
        }
        let (user, system, idle, nice) = info.cpu_ticks
        let used = Double(user) + Double(system) + Double(nice)
        return (used, used + Double(idle))
    }

    /** Returns the used share of the processor time since the previous call. */
    func share() -> Double {
        let current = LoadMeter.ticks()
        defer { previous = current }
        let total = current.total - previous.total
        return total > 0 ? (current.used - previous.used) / total : 0
    }

    /** Tells whether the Mac was busy since the previous call or is too hot. */
    func isBusy() -> Bool {
        share() >= busyShare || ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
    }
}

/** Returns the number of seconds since the last input of the user. */
func secondsWithoutInput() -> Double {
    CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
}
