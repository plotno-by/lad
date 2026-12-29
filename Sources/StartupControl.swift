/**
 * @see https://github.com/alienator88/Pearcleaner/blob/7724df7111bff82ae243301cf701992ef05ecf19/Pearcleaner/Views/DaemonView.swift
 * @see https://developer.apple.com/library/archive/technotes/tn2065/_index.html
 */
import AppKit

/** Longest wait for System Events in seconds. */
private let loginTimeout = 60.0

/** Reason why the startup of a program was not changed. */
enum StartupFailure {
    /** The user has closed the request for the password. */
    case cancelled
    /** The app may not control System Events. */
    case closed
    case unknown
}

/** Programs that this app has removed from the startup, with everything that brings them back. */
enum RemovedStartup {
    private static let identifier = Bundle.main.bundleIdentifier ?? "by.plotno.lad"
    private static let lock = NSLock()
    private static let userFolder = home + "/Library/Application Support/" + identifier + "/Startup"
    /** Folder for the services of all users. Only an administrator can write there, so nobody else can change what will be restored. */
    static let systemFolder = "/Library/Application Support/" + identifier + "/Startup"
    private static let listPath = userFolder + "/removed.json"

    static func read() -> [StartupProgram] {
        lock.withLock { load() }
    }

    private static func load() -> [StartupProgram] {
        (try? Data(contentsOf: URL(fileURLWithPath: listPath))).flatMap { try? JSONDecoder().decode([StartupProgram].self, from: $0) } ?? []
    }

    private static func save(_ programs: [StartupProgram]) throws {
        try FileManager.default.createDirectory(atPath: userFolder, withIntermediateDirectories: true)
        try JSONEncoder().encode(programs).write(to: URL(fileURLWithPath: listPath), options: .atomic)
    }

    /** Remembers a program together with its items that were removed earlier, except the login items whose app is gone. */
    static func add(_ program: StartupProgram) throws {
        try lock.withLock {
            var programs = load()
            var program = program
            if let index = programs.firstIndex(where: { $0.key == program.key }) {
                let old = programs.remove(at: index)
                program.items += old.items.filter { item in !program.items.contains { $0.isSame(item) } }
            }
            program.items.removeAll { $0.kind == .registered || $0.kind == .login && $0.path.isEmpty }
            try save(program.items.isEmpty ? programs : programs + [program])
        }
    }

    static func forget(_ program: StartupProgram) {
        lock.withLock { try? save(load().filter { $0.key != program.key }) }
    }

    /** Returns the place where the property list of a removed service is kept. */
    static func keptPath(_ item: StartupItem) -> String {
        let path = item.path as NSString
        let folder = (path.deletingLastPathComponent as NSString).lastPathComponent
        return (item.isSystem ? systemFolder : userFolder) + "/" + folder + "/" + path.lastPathComponent
    }
}

/** Puts a text into quotes for the shell. */
private func quoted(_ text: String) -> String {
    "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
}

/** Returns the domain of launchctl that runs a service. */
private func domain(_ item: StartupItem) -> String {
    item.path.hasPrefix("/Library/LaunchDaemons/") ? "system" : "gui/\(getuid())"
}

/** Tells whether a property list lies directly in one of the launch folders. */
private func isLaunchFile(_ path: String) -> Bool {
    launchFolders.contains((path as NSString).deletingLastPathComponent) && path.hasSuffix(".plist")
}

/** Runs shell commands after the user types the password of an administrator. */
func runAsAdministrator(_ commands: [String], prompt: String) -> StartupFailure? {
    let script = """
        on run argv
          do shell script (item 1 of argv) with prompt (item 2 of argv) with administrator privileges
        end run
        """
    let result = run("/usr/bin/osascript", ["-e", script, commands.joined(separator: "\n"), prompt], timeout: answerTimeout)
    return result.status == 0 ? nil : result.error.contains("(-128)") ? .cancelled : .unknown
}

/** Changes the login items through System Events. */
private func changeLogin(_ script: String, _ arguments: [String]) -> StartupFailure? {
    let result = run("/usr/bin/osascript", ["-e", "on run argv\ntell application \"System Events\"\n\(script)\nend tell\nend run"] + arguments, timeout: loginTimeout)
    return result.status == 0 ? nil : result.error.contains("(-1743)") ? .closed : .unknown
}

/** Removes a login item. An item whose app is gone has no path, so only its name tells it. */
private func removeLogin(_ item: StartupItem) -> StartupFailure? {
    item.path.isEmpty
        ? changeLogin("if path of login item (item 1 of argv) is not missing value then error \"changed\"\ndelete login item (item 1 of argv)", [item.label])
        : changeLogin("delete (first login item whose path is (item 1 of argv))", [item.path])
}

/**
 * Removes a program from the startup and returns the reason when it stays.
 *
 * - remembers the program first, so that nothing is lost when something fails halfway
 * - begins with the services of all users, because the user can refuse the password and then nothing has changed
 * - stops each service, then moves its property list to the folder of the removed ones
 * - turns off the services inside the app
 */
private func removeStartup(_ program: StartupProgram) -> StartupFailure? {
    let files = program.items.filter { $0.kind == .file }
    guard files.allSatisfy({ isLaunchFile($0.path) }), (try? RemovedStartup.add(program)) != nil else {
        return .unknown
    }
    let system = files.filter(\.isSystem)
    if !system.isEmpty {
        let commands = ["set -e"] + system.flatMap { item in
            let kept = RemovedStartup.keptPath(item)
            return [
                "/bin/mkdir -p \(quoted((kept as NSString).deletingLastPathComponent))",
                "/bin/launchctl bootout \(quoted(domain(item) + "/" + item.label)) 2>/dev/null || true",
                "/bin/mv -f \(quoted(item.path)) \(quoted(kept))",
            ]
        }
        if let failure = runAsAdministrator(commands, prompt: tr("\(appName) wants to remove \(program.title) from startup.", "\(appName) хоча прыбраць \(program.title) з аўтазапуску.", "\(appName) хочет убрать \(program.title) из автозапуска.")) {
            return failure
        }
    }
    for item in files where !item.isSystem {
        let kept = RemovedStartup.keptPath(item)
        _ = run("/bin/launchctl", ["bootout", domain(item) + "/" + item.label], timeout: loginTimeout)
        do {
            try FileManager.default.createDirectory(atPath: (kept as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: kept) {
                try FileManager.default.removeItem(atPath: kept)
            }
            try FileManager.default.moveItem(atPath: item.path, toPath: kept)
        } catch {
            return .unknown
        }
    }
    for item in program.items where item.kind == .helper && !item.isOff {
        let service = domain(item) + "/" + item.label
        _ = run("/bin/launchctl", ["bootout", service], timeout: loginTimeout)
        if run("/bin/launchctl", ["disable", service], timeout: loginTimeout).status != 0 {
            return .unknown
        }
    }
    for item in program.items where item.kind == .login {
        if let failure = removeLogin(item) {
            return failure
        }
    }
    return nil
}

/**
 * Returns a removed program to the startup and returns the reason when it fails.
 *
 * - moves the property lists back unless the program has already made new ones
 * - starts the services that were on, and leaves the others off
 * - adds the login item with the same hidden state
 */
private func restoreStartup(_ program: StartupProgram) -> StartupFailure? {
    let files = program.items.filter { $0.kind == .file }
    guard files.allSatisfy({ isLaunchFile($0.path) }) else {
        return .unknown
    }
    let system = files.filter(\.isSystem)
    if !system.isEmpty {
        let commands = ["set -e"] + system.flatMap { item in
            [
                "[ -e \(quoted(item.path)) ] || /bin/mv \(quoted(RemovedStartup.keptPath(item))) \(quoted(item.path))",
                item.isOff ? ":" : "/bin/launchctl bootstrap \(quoted(domain(item))) \(quoted(item.path)) 2>/dev/null || true",
            ]
        }
        if let failure = runAsAdministrator(commands, prompt: tr("\(appName) wants to return \(program.title) to startup.", "\(appName) хоча вярнуць \(program.title) у аўтазапуск.", "\(appName) хочет вернуть \(program.title) в автозапуск.")) {
            return failure
        }
    }
    for item in files where !item.isSystem {
        guard FileManager.default.fileExists(atPath: item.path) || (try? FileManager.default.moveItem(atPath: RemovedStartup.keptPath(item), toPath: item.path)) != nil else {
            return .unknown
        }
        if !item.isOff {
            _ = run("/bin/launchctl", ["bootstrap", domain(item), item.path], timeout: loginTimeout)
        }
    }
    for item in program.items where item.kind == .helper {
        if run("/bin/launchctl", ["enable", domain(item) + "/" + item.label], timeout: loginTimeout).status != 0 {
            return .unknown
        }
    }
    for item in program.items where item.kind == .login {
        if let failure = changeLogin("make login item at end with properties {path:(item 1 of argv), hidden:((item 2 of argv) is \"true\")}", [item.path, String(item.isHidden)]) {
            return failure
        }
    }
    RemovedStartup.forget(program)
    return nil
}

extension Model {
    /** Asks before a program is removed or turned off, and restores it at once. */
    func askStartup(_ program: StartupProgram) {
        if program.action == .restore {
            startStartup(program)
        } else {
            question = .startup(program)
        }
    }

    /**
     * Changes the startup of a program in the background.
     *
     * - lets only one change run, because each reads and writes the same list
     * - tells the reason when nothing has changed, unless the user has refused the password
     * - collects the list again
     */
    func startStartup(_ program: StartupProgram) {
        guard changing == nil else {
            return
        }
        changing = program.key
        DispatchQueue.global(qos: .userInitiated).async {
            let failure = program.isRemoved ? restoreStartup(program) : removeStartup(program)
            DispatchQueue.main.async {
                self.changing = nil
                if let failure, failure != .cancelled, self.question == nil {
                    self.question = .startupFailure(program, failure)
                }
                sections.firstIndex { $0.name.en == Access.startup.section }.map(self.reload)
            }
        }
    }
}
