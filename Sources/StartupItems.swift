/**
 * @see https://github.com/objective-see/DumpBTM/blob/19ba38005242afe07ba6e66c29f65663fa9b9917/library/dumpBTM.m
 * @see https://github.com/alienator88/Pearcleaner/blob/7724df7111bff82ae243301cf701992ef05ecf19/Pearcleaner/Views/DaemonView.swift
 * @see https://chromium.googlesource.com/chromium/src/+/a9a89e5e6c583daba2948fc46b8155b41d3e9e37/chrome/updater/mac/setup/mac_setup.mm
 */
import AppKit

/** Text in place of the path of a login item whose app is gone. */
let missingPath = "missing value"

/** Script that reads the login items: a line with the name, the path and the hidden state of each. */
let startupScript = """
    tell application "System Events" to set {itemNames, itemPaths, itemStates} to {name of every login item, path of every login item, hidden of every login item}
    set output to ""
    repeat with place from 1 to count of itemNames
      set output to output & (item place of itemNames) & tab & (item place of itemPaths) & tab & (item place of itemStates) & linefeed
    end repeat
    return output
    """

/** One thing that starts by itself. A program can have several. */
struct StartupItem: Codable, Equatable {
    enum Kind: String, Codable {
        /** Login item that System Events can remove and add. */
        case login
        /** Property list in one of the launch folders. */
        case file
        /** Service inside an app. It can only be turned off. */
        case helper
        /** App that has added itself to the login items. Only the settings can remove it. */
        case registered
    }

    let kind: Kind
    /** Label of a service or name of a login item. */
    let label: String
    /** Path of the property list or of the app, empty when there is none. */
    var path = ""
    /** Tells that a login item opens without its windows. */
    var isHidden = false
    /** Tells that the item is turned off in macOS. */
    var isOff = false

    /** Tells that the change needs the password of an administrator. */
    var isSystem: Bool {
        kind == .file && path.hasPrefix("/Library/")
    }

    /** Tells whether two items are the same thing, whatever its state is. */
    func isSame(_ other: StartupItem) -> Bool {
        kind == other.kind && (kind == .file ? path == other.path : label == other.label)
    }
}

/** Program with everything that starts it. */
struct StartupProgram: Codable, Equatable {
    enum Action {
        case remove
        case turnOff
        case restore
    }

    /** Tells the programs apart. */
    let key: String
    let title: String
    /** Path of the app, nil when it is not installed. */
    var app: String?
    var note = ""
    var items: [StartupItem]
    /** Tells that this app has removed the program from the startup. */
    var isRemoved = false

    /** What the button of the program does, nil when only the settings can change it. */
    var action: Action? {
        if app.map({ isOwnApp(URL(fileURLWithPath: $0)) }) == true {
            return nil
        }
        if isRemoved {
            return .restore
        }
        if items.contains(where: { $0.kind == .login || $0.kind == .file }) {
            return .remove
        }
        return items.contains { $0.kind == .helper && !$0.isOff } ? .turnOff : nil
    }

    var isOff: Bool {
        items.allSatisfy(\.isOff)
    }

    var opensAtLogin: Bool {
        items.contains { ($0.kind == .login || $0.kind == .registered) && !$0.isOff }
    }
}

/** Program whose services do not tell its name or its app. */
private struct KnownProgram {
    /** Beginning of the labels of the services. */
    let prefix: String
    let title: String
    /** Identifier of the app that the services work for, nil when they work for several. */
    var app: String?
    var note = ""
}

/** Notes about the programs. The English text is saved with a removed program, so it is translated only when it is shown. */
private let startupNotes = [
    Phrase("Comes back when Google apps update", "Вернецца з абнаўленнем Google", "Вернётся с обновлением Google"),
    Phrase("App not installed", "Не ўсталявана", "Не установлено"),
]

extension StartupProgram {
    /** Note in the current language. */
    var noteText: String {
        startupNotes.first { $0.en == note }?.text ?? note
    }
}

private let knownPrograms = [
    KnownProgram(prefix: "com.google.GoogleUpdater", title: "Google Updater", note: "Comes back when Google apps update"),
    KnownProgram(prefix: "com.google.keystone", title: "Google Updater", note: "Comes back when Google apps update"),
    KnownProgram(prefix: "com.microsoft.EdgeUpdater", title: "Microsoft Edge Updater", app: "com.microsoft.edgemac"),
    KnownProgram(prefix: "org.openvpn.", title: "OpenVPN", app: "org.openvpn.client.app"),
    KnownProgram(prefix: "com.docker.", title: "Docker", app: "com.docker.docker"),
    KnownProgram(prefix: "us.zoom.", title: "Zoom", app: "us.zoom.xos"),
]

/** Returns the path of an installed app by its identifier. An app in the Trash does not count. */
private func appPath(_ identifier: String) -> String? {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)?.path.nonTrash
}

extension String {
    /** The path itself, or nil when it leads to the Trash. */
    fileprivate var nonTrash: String? {
        contains("/.Trash/") ? nil : self
    }

    /** Path of the outer app that contains this path. */
    fileprivate var outerApp: String? {
        let parts = components(separatedBy: "/")
        return parts.firstIndex { $0.hasSuffix(".app") }.map { parts[...$0].joined(separator: "/") }
    }
}

/** Returns the name of an app as Finder shows it. */
private func appTitle(_ path: String) -> String {
    let name = FileManager.default.displayName(atPath: path)
    return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
}

/**
 * Finds the program that a service belongs to.
 *
 * - knows some programs by the labels of their services
 * - otherwise takes the app that contains the executable, then the app that macOS names
 * - otherwise names the program after the record of macOS or the label
 */
private func program(of item: StartupItem, executable: String, record: BackgroundItem?) -> StartupProgram {
    let outer = executable.outerApp
    let outerFound = outer.flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil }
    if let known = knownPrograms.first(where: { item.label.hasPrefix($0.prefix) }) {
        let app = known.app.flatMap(appPath)
        let isGone = known.app != nil && app == nil
        return StartupProgram(key: known.title, title: known.title, app: known.app == nil ? outerFound : app, note: isGone ? "App not installed" : known.note, items: [item])
    }
    if let app = outerFound ?? ((record?.owners ?? []) + [record?.container].compactMap { $0 }).lazy.compactMap(appPath).first {
        return StartupProgram(key: app, title: appTitle(app), app: app, items: [item])
    }
    if let outer {
        return StartupProgram(key: outer, title: appTitle(outer), note: "App not installed", items: [item])
    }
    let label = item.label.replacingOccurrences(of: "homebrew.mxcl.", with: "")
    // A service that runs a command of macOS, such as a shell, is not named after the command.
    let isCommand = ["/bin/", "/usr/bin/"].contains { executable.hasPrefix($0) }
    let title = [isCommand ? nil : record?.name, record?.developer].compactMap { $0 }.first { !$0.isEmpty && !$0.contains(".") } ?? label
    let isGone = executable.hasPrefix("/") && !FileManager.default.fileExists(atPath: executable)
    return StartupProgram(key: item.label, title: title, note: isGone ? "App not installed" : "", items: [item])
}

/** Reads the login items, or returns nil when System Events does not answer. */
private func loginItems() -> [StartupItem]? {
    let result = run("/usr/bin/osascript", ["-e", startupScript])
    guard result.status == 0 else {
        return nil
    }
    return result.output.components(separatedBy: "\n").compactMap { line in
        let parts = line.components(separatedBy: "\t")
        return parts.count == 3 ? StartupItem(kind: .login, label: parts[0], path: parts[1] == missingPath ? "" : parts[1], isHidden: parts[2] == "true") : nil
    }
}

/** Reads the labels of the services that are turned off with launchctl. */
private func disabledLabels(_ domain: String) -> Set<String> {
    Set(
        run("/bin/launchctl", ["print-disabled", domain], timeout: 10).output.components(separatedBy: "\n").compactMap { line in
            let parts = line.components(separatedBy: "\"")
            return parts.count == 3 && (parts[2].contains("disabled") || parts[2].contains("true")) ? parts[1] : nil
        })
}

/** Everything that starts with the Mac, and what could not be read. */
struct StartupList {
    var programs: [StartupProgram] = []
    /** Tells that System Events has not told the login items. */
    var isLoginClosed = false
    /** Tells that macOS has not told its list of background items. */
    var isListClosed = false

    /**
     * Reads the programs.
     *
     * - reads the login items from System Events and the property lists from the launch folders
     * - adds the services inside apps and the state of every item from the list of macOS
     * - leaves out the services of Apple and the property lists that start nothing
     * - joins everything that belongs to one program
     * - adds the programs that this app has removed and can restore
     */
    static func read() -> StartupList {
        var list = StartupList()
        let records = readBackgroundItems()
        list.isListClosed = records == nil
        let disabled = disabledLabels("gui/\(getuid())")
        let disabledSystem = disabledLabels("system")
        var found: [StartupProgram] = []

        let logins = Access.startup.isDecided ? loginItems() : nil
        list.isLoginClosed = logins == nil
        for var item in logins ?? [] {
            let record = records?.first { $0.kind == .app && (item.path.isEmpty ? $0.name == item.label : $0.path == item.path) }
            item.isOff = record.map { !$0.isAllowed } ?? false
            let isInstalled = !item.path.isEmpty && FileManager.default.fileExists(atPath: item.path) && item.path.nonTrash != nil
            found.append(StartupProgram(key: isInstalled ? item.path : item.label, title: item.label, app: isInstalled ? item.path : nil, note: isInstalled ? "" : "App not installed", items: [item]))
        }
        // macOS writes its list to the disk late, so a removed login item stays in the file for a while.
        let removed = RemovedStartup.read().flatMap(\.items).filter { $0.kind == .login }
        for record in records ?? [] where record.kind == .app && record.isEnabled && !record.label.hasPrefix("com.apple.") {
            let isListed = (logins ?? []).contains { $0.path == record.path || $0.path.isEmpty && $0.label == record.name } || removed.contains { $0.path == record.path }
            if !isListed, record.path.nonTrash != nil, FileManager.default.fileExists(atPath: record.path) {
                let item = StartupItem(kind: .registered, label: record.label, path: record.path, isOff: !record.isAllowed)
                found.append(StartupProgram(key: record.path, title: appTitle(record.path), app: record.path, items: [item]))
            }
        }
        for folder in launchFolders {
            for file in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] where file.hasSuffix(".plist") {
                let path = folder + "/" + file
                let job = NSDictionary(contentsOfFile: path)
                let executable = job?["Program"] as? String ?? (job?["ProgramArguments"] as? [String])?.first ?? ""
                let label = job?["Label"] as? String ?? String(file.dropLast(6))
                if job != nil && executable.isEmpty && job?["BundleProgram"] == nil || label.hasPrefix("com.apple.") {
                    continue
                }
                let record = records?.first { $0.path == path }
                let isDisabled = (folder.hasSuffix("Daemons") ? disabledSystem : disabled).contains(label) || job?["Disabled"] as? Bool == true
                let item = StartupItem(kind: .file, label: label, path: path, isOff: isDisabled || record?.isAllowed == false)
                found.append(program(of: item, executable: executable, record: record))
            }
        }
        for record in records ?? [] where record.kind != .app && record.isEnabled && !record.path.hasPrefix("/") && !record.label.hasPrefix("com.apple.") {
            guard let app = record.container.flatMap(appPath) else {
                continue
            }
            let item = StartupItem(kind: .helper, label: record.label, isOff: !record.isAllowed || disabled.contains(record.label))
            found.append(StartupProgram(key: app, title: appTitle(app), app: app, items: [item]))
        }

        for program in found {
            if let index = list.programs.firstIndex(where: { $0.key == program.key || $0.app != nil && $0.app == program.app }) {
                list.programs[index].items += program.items
            } else {
                list.programs.append(program)
            }
        }
        list.addRemoved(logins: logins)
        list.programs.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        return list
    }

    /**
     * Adds the removed programs.
     *
     * - leaves out the items that are back and the items that cannot be restored
     * - takes the services that this app has turned off out of the rows of the others
     */
    private mutating func addRemoved(logins: [StartupItem]?) {
        for var removed in RemovedStartup.read() {
            let current = programs.flatMap(\.items)
            removed.items = removed.items.filter { item in
                switch item.kind {
                case .login: return logins != nil && FileManager.default.fileExists(atPath: item.path) && !current.contains { $0.isSame(item) }
                case .file: return !FileManager.default.fileExists(atPath: item.path) && FileManager.default.fileExists(atPath: RemovedStartup.keptPath(item))
                case .helper: return current.contains { $0.isSame(item) && $0.isOff }
                case .registered: return false
                }
            }
            guard !removed.items.isEmpty else {
                continue
            }
            for index in programs.indices {
                programs[index].items.removeAll { item in item.kind == .helper && removed.items.contains { $0.isSame(item) } }
            }
            programs.removeAll(where: \.items.isEmpty)
            if let app = removed.app, !FileManager.default.fileExists(atPath: app) {
                removed.app = nil
            }
            removed.isRemoved = true
            programs.append(removed)
        }
    }
}

/** Folders whose property lists start programs. */
let launchFolders = [home + "/Library/LaunchAgents", "/Library/LaunchAgents", "/Library/LaunchDaemons"]

/**
 * Collects the programs that start together with the Mac.
 *
 * - shows them in cards: those that open at login, that work in the background, that are turned off and that this app has removed
 * - counts only the programs that do start
 */
func collectStartup() -> Report {
    var report = Report()
    let list = StartupList.read()
    let active = list.programs.filter { !$0.isRemoved && !$0.isOff }
    let cards = [
        (tr("Open at login", "Адкрываюцца пры ўваходзе", "Открываются при входе"), active.filter(\.opensAtLogin)),
        (tr("Work in the background", "Працуюць у фоне", "Работают в фоне"), active.filter { !$0.opensAtLogin }),
        (tr("Turned off", "Выключаны", "Выключены"), list.programs.filter { !$0.isRemoved && $0.isOff }),
        (tr("Removed", "Прыбраны", "Убраны"), list.programs.filter(\.isRemoved)),
    ]
    report.rows = cards.filter { !$0.1.isEmpty }.map { title, programs in
        Row(
            title: title, value: String(programs.count),
            children: programs.map { Row(title: $0.title, app: $0.app, isProcess: $0.app == nil, source: $0.noteText, startup: $0) }, isCard: true)
    }
    if !Access.startup.isDecided {
        report.access = .startup
        report.gap = list.isListClosed ? nil : tr("To change startup apps, allow access.", "Каб змяняць аўтазапуск, дазвольце доступ.", "Чтобы изменять автозапуск, разрешите доступ.")
    } else if list.isListClosed {
        report.access = .disk
        report.gap = tr("To see all background apps, allow full disk access.", "Каб бачыць усе фонавыя праграмы, дазвольце поўны доступ да дыска.", "Чтобы видеть все фоновые программы, разрешите полный доступ к диску.")
    }
    if list.isLoginClosed, Access.startup.isDecided {
        report.notice = tr("Part of the list is hidden. Turn on System Events for \(appName) in the settings: \(SettingsPage.automation.path).", "Частка спіса схаваная. Уключыце System Events для \(appName) у наладах: \(SettingsPage.automation.path).", "Часть списка скрыта. Включите System Events для \(appName) в настройках: \(SettingsPage.automation.path).")
    }
    report.count = active.isEmpty && (report.notice != nil || report.access != nil) ? nil : active.count
    if active.isEmpty {
        report.verdict = report.notice == nil && report.access == nil ? tr("Nothing", "Нічога", "Ничего") : tr("Nothing found", "Не знойдзена", "Не найдено")
        report.state = .empty
    } else {
        report.verdict = tr(plural(active.count, "app", "apps"), count(active.count, "праграма", "праграмы", "праграм"), count(active.count, "программа", "программы", "программ"))
    }
    return report
}
