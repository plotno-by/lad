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
    let detail: String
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

/**
 * Tells whether a folder is a finished build that nobody uses now.
 *
 * - checks the marks of the build tool
 * - checks that no process works in the project
 * - checks that the folder has no recent changes
 */
private func isUnusedBuild(_ path: String, _ activity: Activity) -> Bool {
    let project = (path as NSString).deletingLastPathComponent
    let isBuild = path.hasSuffix("/.next")
        ? FileManager.default.fileExists(atPath: project + "/package.json")
        : FileManager.default.fileExists(atPath: path + "/CACHEDIR.TAG") && FileManager.default.fileExists(atPath: path + "/.rustc_info.json")
    return isBuild && !activity.uses(project) && isSettled(path)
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

/** Lists everything that the cleaning deletes, by kind. */
func cleanableKinds() -> [CleanableKind] {
    let activity = Activity.read()
    return [
        CleanableKind(
            key: "kind:caches", title: tr("App caches", "Кэш праграм", "Кэш программ"), detail: tr("Temporary files, apps create them again", "Часовыя файлы, праграмы створаць іх зноў", "Временные файлы, программы создадут их снова"),
            paths: knownCaches.map { home + "/Library/Caches/" + $0.folder } + items(home + "/Library/Caches").filter { path in !knownCaches.contains { path.hasSuffix("/Caches/" + $0.folder) } },
            isUnused: isUnusedCache),
        CleanableKind(
            key: "kind:builds", title: tr("Builds of your projects", "Зборкі вашых праектаў", "Сборки ваших проектов"), detail: tr("For developers: the next build creates them again (target, .next)", "Для распрацоўшчыкаў: з’явяцца пры наступнай зборцы (target, .next)", "Для разработчиков: появятся при следующей сборке (target, .next)"),
            paths: buildFolders(), isUnused: isUnusedBuild),
        CleanableKind(
            key: "kind:packages", title: tr("Package caches", "Кэш пакетаў", "Кэш пакетов"), detail: tr("For developers: downloaded again when needed (npm, bun, cargo)", "Для распрацоўшчыкаў: спампуюцца зноў (npm, bun, cargo)", "Для разработчиков: скачаются снова (npm, bun, cargo)"),
            paths: ["/.npm/_cacache", "/.bun/install/cache", "/.cargo/registry"].map { home + $0 },
            isUnused: { path, activity in !activity.runs(["cargo", "rustc", "rust-analyzer", "npm", "npx", "bun", "bunx", "pnpm", "node"]) && !activity.uses(path) }),
        CleanableKind(
            key: "kind:xcode", title: tr("Temporary Xcode files", "Часовыя файлы Xcode", "Временные файлы Xcode"), detail: tr("For developers: the next build creates them again", "Для распрацоўшчыкаў: з’явяцца пры наступнай зборцы", "Для разработчиков: появятся при следующей сборке"),
            paths: items(home + "/Library/Developer/Xcode/DerivedData"),
            isUnused: { path, activity in !activity.runs(["Xcode", "xcodebuild"]) && !activity.uses(path) && isSettled(path) }),
        CleanableKind(
            key: "kind:logs", title: tr("App logs", "Журналы праграм (логі)", "Журналы программ (логи)"), detail: tr("Needed only to find the cause of an error", "Патрэбныя, толькі калі шукаюць прычыну памылкі", "Нужны, только когда ищут причину ошибки"),
            paths: items(home + "/Library/Logs"), isUnused: { path, _ in isSettled(path) }),
    ].map { kind in
        var kind = kind
        kind.paths = kind.paths.filter { isDeletable($0) && kind.isUnused($0, activity) }
        return kind
    }
}

/** Tells whether a path is a real item inside the home folder, not reached through a link. */
private func isDeletable(_ path: String) -> Bool {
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
    for kind in cleanableKinds() {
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

    /** Tells whether the Mac was busy since the previous call or is too hot. */
    func isBusy() -> Bool {
        let current = LoadMeter.ticks()
        defer { previous = current }
        let total = current.total - previous.total
        let share = total > 0 ? (current.used - previous.used) / total : 0
        return share >= busyShare || ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
    }
}

/** Returns the number of seconds since the last input of the user. */
func secondsWithoutInput() -> Double {
    CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
}
