/**
 * @see https://developer.apple.com/documentation/appkit/nsworkspace/urlforapplication(withbundleidentifier:)
 * @see https://developer.apple.com/documentation/cryptokit/sha256
 * @see https://developer.apple.com/documentation/foundation/filemanager/enumerator(at:includingpropertiesforkeys:options:errorhandler:)
 */
import AppKit
import CryptoKit
import Foundation

/** Explains that the section needs full disk access. */
var accessNotice: String {
    tr("Full disk access is needed.", "Патрэбны поўны доступ да дыска.", "Нужен полный доступ к диску.")
}

/** State of a section whose data the app may not read. */
var noAccess: String {
    tr("No access", "Няма доступу", "Нет доступа")
}

/** State of a section that found nothing. */
var nothing: String {
    tr("None", "Няма", "Нет")
}

/** Age after which an unopened application or an untouched project counts as abandoned. */
let abandonedAge: TimeInterval = 30 * 86400
/** Age after which an unchanged folder counts as left by a removed application. */
let leftoverAge: TimeInterval = 14 * 86400
/** Size from which files are compared with each other. */
let duplicateFileSize = 1_000_000

/** State of a folder that macOS can protect. */
enum FolderState {
    case missing
    case closed
    case open
}

/** Tells whether a folder exists and can be read. */
func folderState(_ path: String) -> FolderState {
    guard let folder = opendir(path) else {
        return errno == ENOENT ? .missing : .closed
    }
    closedir(folder)
    return .open
}

/** Tells whether the app has full disk access. */
func hasFullAccess() -> Bool {
    guard let file = fopen("/Library/Application Support/com.apple.TCC/TCC.db", "r") else {
        return false
    }
    fclose(file)
    return true
}

/** Reads the date from the name of a snapshot. */
func snapshotDate(_ name: String) -> String {
    guard let range = name.range(of: "[0-9]{4}-[0-9]{2}-[0-9]{2}", options: .regularExpression) else {
        return ""
    }
    return name[range].split(separator: "-").reversed().joined(separator: ".")
}

/** Collects the local snapshots of Time Machine. */
func collectSnapshots() -> Report {
    var report = Report()
    let names = run("/usr/bin/tmutil", ["listlocalsnapshots", "/"], timeout: 15).output.split(separator: "\n")
        .filter { $0.hasPrefix("com.apple.") }
    report.verdict = names.isEmpty ? nothing : tr(plural(names.count, "snapshot", "snapshots"), count(names.count, "здымак", "здымкі", "здымкаў"), count(names.count, "снимок", "снимка", "снимков"))
    report.count = names.count
    report.rows = names.map { name in
        let date = name.range(of: "[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}", options: .regularExpression).map { String(name[$0]) }
        let isBackup = name.contains("TimeMachine")
        // macOS lets nobody delete the snapshot that it keeps before an update.
        let removal = isBackup ? date.map { Removal(kind: .file(.snapshot($0)), title: tr("the snapshot of \(snapshotDate(String(name)))", "здымак ад \(snapshotDate(String(name)))", "снимок от \(snapshotDate(String(name)))"), isPhrase: true, size: "", paths: ["snapshot:" + name]) } : nil
        return Row(title: isBackup ? tr("Time Machine snapshot", "Здымак Time Machine", "Снимок Time Machine") : tr("Snapshot before a macOS update", "Здымак перад абнаўленнем macOS", "Снимок перед обновлением macOS"), detail: snapshotDate(String(name)), keys: ["snapshot:" + name], removal: removal)
    }
    return report
}

/** Time after the installation in which an access to the program file does not count as a launch. */
let installationTime: TimeInterval = 120

/** Finds the applications of a folder and of its subfolders, without looking inside the applications. */
func applications(in folder: URL, depth: Int = 1) -> [URL] {
    let items = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
    return items.flatMap { url -> [URL] in
        if url.pathExtension == "app" {
            return [url]
        }
        let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
        return isFolder && depth > 0 ? applications(in: url, depth: depth - 1) : []
    }
}

/** Tells whether macOS protects an application from removal. */
func isProtected(_ url: URL) -> Bool {
    var info = stat()
    let isRestricted = lstat(url.path, &info) == 0 && info.st_flags & UInt32(SF_RESTRICTED) != 0
    return isRestricted || Bundle(url: url)?.bundleIdentifier == "com.apple.Safari"
}

/**
 * Estimates the last launch of an application from the files that it changes while it runs.
 *
 * - reads the dates of the support folder and of the files directly inside it
 * - reads the dates of the settings, also in the container of the application
 * - reads the access date of the program file if it is later than the installation
 * - returns the latest date, or nil without any traces
 */
func launchTrace(_ url: URL, added: Date?) -> Date? {
    let bundle = Bundle(url: url)
    let library = home + "/Library/"
    var dates: [Date] = []
    func modified(_ path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
    let names = Set([url.deletingPathExtension().lastPathComponent, bundle?.bundleIdentifier].compactMap { $0 })
    for folder in names.map({ library + "Application Support/" + $0 }) {
        let children = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        dates += ([folder] + children.map { folder + "/" + $0 }).compactMap(modified)
    }
    if let identifier = bundle?.bundleIdentifier {
        let settings = "Preferences/\(identifier).plist"
        dates += [library + settings, library + "Containers/\(identifier)/Data/Library/" + settings].compactMap(modified)
    }
    var info = stat()
    if let program = bundle?.executableURL?.path, lstat(program, &info) == 0 {
        let accessed = Date(timeIntervalSince1970: TimeInterval(info.st_atimespec.tv_sec))
        let changed = Date(timeIntervalSince1970: TimeInterval(max(info.st_mtimespec.tv_sec, info.st_birthtimespec.tv_sec)))
        if accessed.timeIntervalSince(max(changed, added ?? changed)) > installationTime {
            dates.append(accessed)
        }
    }
    return dates.max()
}

/** Describes the date of the last launch. */
func describeLaunch(_ date: Date, isExact: Bool) -> String {
    let calendar = Calendar.current
    let prefix = isExact ? "" : tr("approximately: ", "прыкладна: ", "примерно: ")
    if calendar.isDateInToday(date) {
        return prefix + tr("opened today", "адкрывалі сёння", "открывали сегодня")
    }
    if calendar.isDateInYesterday(date) {
        return prefix + tr("opened yesterday", "адкрывалі ўчора", "открывали вчера")
    }
    return isExact ? tr("not opened for \(formatAge(date))", "не адкрывалі \(formatAge(date))", "не открывали \(formatAge(date))") : tr("opened approximately \(formatAge(date)) ago", "адкрывалі прыкладна \(formatAge(date)) таму", "открывали примерно \(formatAge(date)) назад")
}

/**
 * Collects the applications that the user can remove.
 *
 * - finds the applications in the shared folder and in the folder of the user
 * - drops the applications that macOS protects
 * - takes the launch date from Spotlight, or estimates it from the traces of the application
 * - sorts them by name in the order of Finder, without regard to the case
 * - gives the rows no keys, because the cleaning never deletes applications and has nothing to exclude
 */
func collectApplications() -> Report {
    var report = Report()
    let running = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.resolvingSymlinksInPath().path })
    var found: [(date: Date, size: Int64, isOld: Bool, row: Row)] = []
    for url in ["/Applications", home + "/Applications"].flatMap({ applications(in: URL(fileURLWithPath: $0)) }) where !isProtected(url) {
        let item = NSMetadataItem(url: url)
        let opened = item?.value(forAttribute: "kMDItemLastUsedDate") as? Date
        let added = item?.value(forAttribute: "kMDItemDateAdded") as? Date
        let isRunning = running.contains(url.resolvingSymlinksInPath().path)
        let launched = isRunning ? nil : opened ?? launchTrace(url, added: added)
        var date = Date.distantFuture
        var detail = tr("last opening unknown", "невядома, калі адкрывалі", "неизвестно, когда открывали")
        if isRunning {
            date = Date()
            detail = tr("running now", "працуе зараз", "работает сейчас")
        } else if let launched {
            date = launched
            detail = describeLaunch(launched, isExact: opened != nil)
        }
        var isSite = false
        if let webApp = WebApp.read(url.path), case .chromium = webApp, let browser = webApp.browser {
            isSite = true
            detail = tr("\(browser) site, ", "сайт з \(browser), ", "сайт из \(browser), ") + detail
        }
        let size = diskUsage(url.path) ?? 0
        let isOld = Date().timeIntervalSince(date) > abandonedAge
        let title = url.deletingPathExtension().lastPathComponent
        let removal = isOwnApp(url) ? nil : Removal(kind: .app, title: title, size: formatSize(size), paths: [url.path])
        let row = Row(title: title, detail: detail.prefix(1).uppercased() + detail.dropFirst(), value: formatSize(size), warning: isOld, personal: isSite, size: size, app: url.path, removal: removal)
        found.append((date, size, isOld, row))
    }
    found.sort { $0.row.title.localizedStandardCompare($1.row.title) == .orderedAscending }
    let old = found.filter(\.isOld)
    report.verdict = old.isEmpty ? tr("None found", "Не знойдзена", "Не найдено") : formatSize(old.map(\.size).reduce(0, +))
    report.rows = found.map(\.row)
    report.size = old.map(\.size).reduce(0, +)
    return report
}

/** Returns the first two parts of a bundle identifier, which name its developer. */
func developer(_ identifier: String) -> String {
    identifier.lowercased().split(separator: ".").prefix(2).joined(separator: ".")
}

/** Folders in the home folder that tools for the terminal fill with their commands, apart from the hidden folders with a bin folder. */
private let commandFolders = ["bin", "go/bin", "Library/pnpm", "Library/pnpm/bin", ".asdf/shims", ".local/share/mise/shims", ".nix-profile/bin", ".volta/bin"]

/** Programs that are on the Mac. */
struct InstalledPrograms {
    /** Developers of the applications. */
    let developers: Set<String>
    /** Names of the commands for the terminal. */
    let commands: Set<String>

    /**
     * Finds the programs, or returns nil when Spotlight does not answer.
     *
     * - reads the identifiers of all applications that Spotlight knows
     * - reads the commands of Homebrew, MacPorts and the package managers in the home folder
     */
    static func read() -> InstalledPrograms? {
        let list = run("/usr/bin/mdfind", ["-attr", "kMDItemCFBundleIdentifier", "kMDItemContentType == 'com.apple.application-bundle'"])
        let marker = "kMDItemCFBundleIdentifier = "
        let developers = Set(
            list.output.split(separator: "\n").compactMap { line in
                line.range(of: marker).map { developer(String(line[$0.upperBound...]).trimmingCharacters(in: .whitespaces)) }
            })
        guard !developers.isEmpty else {
            return nil
        }
        func names(_ folder: String) -> [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        }
        let versions = home + "/.nvm/versions/node/"
        let folders = ["/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin", "/usr/local/sbin", "/opt/local/bin"]
            + commandFolders.map { home + "/" + $0 }
            + names(home).filter { $0.hasPrefix(".") && $0 != ".Trash" }.map { home + "/" + $0 + "/bin" }
            + names(versions).map { versions + $0 + "/bin" }
        return InstalledPrograms(developers: developers, commands: Set(folders.flatMap(names).map { $0.lowercased() }))
    }
}

/**
 * Tells whether a folder named after an identifier probably belongs to a removed program.
 *
 * - keeps the folders of Apple and of developers with an installed application
 * - keeps the folders whose identifier contains the name of a command, because a wrong match only hides a folder
 * - keeps the folders with recent changes
 */
func isLeftover(_ path: String, installed: InstalledPrograms) -> Bool {
    let name = (path as NSString).lastPathComponent
    let parts = name.lowercased().split(separator: ".").map(String.init)
    let domains: Set<String> = ["com", "org", "net", "io", "dev", "app", "ai", "co", "me", "ru", "by", "pro"]
    return parts.count >= 3 && domains.contains(parts[0]) && !name.lowercased().hasPrefix("com.apple.")
        && !installed.developers.contains(developer(name)) && installed.commands.isDisjoint(with: parts.dropFirst())
        && NSWorkspace.shared.urlForApplication(withBundleIdentifier: name) == nil
        && Date().timeIntervalSince(lastActivity(URL(fileURLWithPath: path))) > leftoverAge
}

/**
 * Collects the folders that removed applications probably left behind.
 *
 * - finds the installed programs
 * - selects the folders named after the identifier of another program
 * - joins the folders of one program
 */
func collectLeftovers() -> Report {
    var report = Report()
    guard let installed = InstalledPrograms.read() else {
        report.verdict = tr("Could not check", "Не ўдалося праверыць", "Не удалось проверить")
        report.state = .unchecked
        return report
    }
    var sizes: [String: Int64] = [:]
    var paths: [String: [String]] = [:]
    for folder in ["Application Support", "Caches", "Logs", "HTTPStorages", "WebKit"] {
        let root = home + "/Library/" + folder
        for name in (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? [] {
            guard isLeftover(root + "/" + name, installed: installed) else {
                continue
            }
            let parts = name.split(separator: ".")
            let title = parts.last == "ShipIt" ? parts.dropLast().joined(separator: ".") : name
            sizes[title, default: 0] += diskUsage(root + "/" + name) ?? 0
            paths[title, default: []].append(root + "/" + name)
        }
    }
    let excluded = excludedKeys()
    report.rows = sizes.sorted { $0.value > $1.value }.map { title, size in
        let folders = paths[title] ?? []
        return Row(title: title, value: formatSize(size), size: size, keys: folders, removal: Removal(kind: .leftover, title: title, size: formatSize(size), paths: folders))
    }
    let counted = report.rows.filter { !$0.isExcluded(in: excluded) }
    let leftoverTotal = counted.compactMap(\.size).reduce(0, +)
    report.verdict = counted.isEmpty ? nothing : formatSize(leftoverTotal)
    report.size = leftoverTotal
    return report
}

/** Collects the sizes of folders and tells when some of them are closed. */
func collectFolders(_ folders: [(title: String, path: String, origin: FileOrigin, app: String?)]) -> Report {
    var report = Report()
    var total: Int64 = 0
    var isClosed = false
    let excluded = excludedKeys()
    for folder in folders {
        switch folderState(folder.path) {
        case .missing:
            continue
        case .closed:
            isClosed = true
        case .open:
            let size = diskUsage(folder.path) ?? 0
            total += protectingKeys(folder.path, in: excluded).isEmpty ? size : 0
            report.rows.append(Row(title: folder.title, value: formatSize(size), size: size, keys: [folder.path], removal: folder.path.hasPrefix(home + "/") ? .item(folder.path, folder.origin, size: size, title: folder.title.prefix(1).lowercased() + folder.title.dropFirst(), isPhrase: true, app: folder.app) : nil))
        }
    }
    if isClosed, !report.rows.isEmpty {
        report.notice = accessNotice
    }
    report.size = total
    if report.rows.isEmpty, isClosed {
        report.state = .closed
    }
    report.verdict = total > 0 ? formatSize(total) : isClosed ? noAccess : nothing
    return report
}

/**
 * Collects the local backups of iPhone and iPad.
 *
 * - shows every device apart, because each backup lies in its own folder
 * - names a backup by the device and the day when it was made
 */
func collectBackups() -> Report {
    var report = Report()
    let root = home + "/Library/Application Support/MobileSync/Backup"
    guard folderState(root) == .open else {
        let isClosed = folderState(root) == .closed
        report.state = isClosed ? .closed : nil
        report.verdict = isClosed ? noAccess : nothing
        report.size = 0
        return report
    }
    let excluded = excludedKeys()
    let paths = ((try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []).filter { !$0.hasPrefix(".") }.map { root + "/" + $0 }
    let sizes = diskUsage(paths)
    report.rows = paths.map { path in
        let info = NSDictionary(contentsOfFile: path + "/Info.plist")
        let day = (info?["Last Backup Date"] as? Date)?.formatted(.dateTime.day().month().year().locale(Language.current.locale))
        let title = info?["Device Name"] as? String ?? (path as NSString).lastPathComponent
        let size = sizes[path] ?? 0
        return Row(title: title, detail: day ?? "", value: formatSize(size), size: size, keys: [path], removal: .item(path, .deviceBackup, size: size, title: tr("the backup of \(title)", "рэзервовую копію \(title)", "резервную копию \(title)"), isPhrase: true))
    }.sorted { $0.size! > $1.size! }
    let total = report.rows.filter { !$0.isExcluded(in: excluded) }.compactMap(\.size).reduce(0, +)
    report.size = total
    report.verdict = total == 0 ? nothing : formatSize(total)
    return report
}

/** App that shows the simulators. */
private let simulatorApp = "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app"

/** Collects the simulators, the archives and the device files of Xcode. */
func collectXcode() -> Report {
    collectFolders([
        (tr("iPhone and iPad simulators", "Сімулятары iPhone і iPad", "Симуляторы iPhone и iPad"), home + "/Library/Developer/CoreSimulator", .simulators, simulatorApp),
        (tr("iOS for simulators", "iOS для сімулятараў", "iOS для симуляторов"), "/Library/Developer/CoreSimulator", .simulators, nil),
        (tr("App archives", "Архівы праграм", "Архивы программ"), home + "/Library/Developer/Xcode/Archives", .archives, nil),
        (tr("Device files", "Файлы прылад", "Файлы устройств"), home + "/Library/Developer/Xcode/iOS DeviceSupport", .deviceFiles, nil),
    ])
}

/** Collects the attachments of Messages and Mail. */
func collectAttachments() -> Report {
    collectFolders([
        (tr("Files from Messages", "Файлы з «Паведамленняў»", "Файлы из «Сообщений»"), home + "/Library/Messages/Attachments", .messages, "/System/Applications/Messages.app"),
        (tr("Letters and files from Mail", "Лісты і файлы з «Пошты»", "Письма и файлы из «Почты»"), home + "/Library/Mail", .mail, "/System/Applications/Mail.app"),
    ])
}

/** Returns the date of the last change in a project. */
func lastActivity(_ project: URL) -> Date {
    let files = FileManager.default
    let items = (try? files.contentsOfDirectory(at: project, includingPropertiesForKeys: nil)) ?? []
    let checked = items.filter { $0.lastPathComponent != "node_modules" } + ["index", "logs/HEAD"].map { project.appendingPathComponent(".git/" + $0) }
    return checked.compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }.max() ?? .distantPast
}

/** Returns the folder of the repository that contains a path, or the path itself outside a repository. */
func projectRoot(_ path: String) -> String {
    var folder = path
    while folder.hasPrefix(home + "/") {
        if FileManager.default.fileExists(atPath: folder + "/.git") {
            return folder
        }
        folder = (folder as NSString).deletingLastPathComponent
    }
    return path
}

/** Lists the installed packages of projects without recent changes. */
func oldModules() -> [Row] {
    let projects = Dictionary(grouping: projectFolders(["node_modules"])) { projectRoot(($0 as NSString).deletingLastPathComponent) }
    return projects.compactMap { root, paths in
        let date = ([root] + paths.map { ($0 as NSString).deletingLastPathComponent }).map { lastActivity(URL(fileURLWithPath: $0)) }.max() ?? .distantPast
        guard Date().timeIntervalSince(date) > abandonedAge else {
            return nil
        }
        let size = paths.compactMap(diskUsage).reduce(0, +)
        return Row(title: shortPath(root), detail: tr("Dependencies, not changed for \(formatAge(date))", "Залежнасці, не мянялі \(formatAge(date))", "Зависимости, не меняли \(formatAge(date))"), value: formatSize(size), size: size, isKept: true, erasure: Erasure(kind: .dependencies(project: shortPath(root)), size: size, paths: paths))
    }
}

/** Calculates the hash of a file, or of its beginning when a limit is given. */
func fileHash(_ path: String, limit: Int? = nil) -> SHA256.Digest? {
    guard let file = FileHandle(forReadingAtPath: path) else {
        return nil
    }
    defer { try? file.close() }
    _ = fcntl(file.fileDescriptor, F_NOCACHE, 1)
    var hash = SHA256()
    if let limit {
        guard let data = try? file.read(upToCount: limit) else {
            return nil
        }
        hash.update(data: data)
        return hash.finalize()
    }
    while true {
        let size: Int? = autoreleasepool {
            do {
                let data = try file.read(upToCount: 1 << 20) ?? Data()
                hash.update(data: data)
                return data.count
            } catch {
                return nil
            }
        }
        guard let size else {
            return nil
        }
        if size == 0 {
            return hash.finalize()
        }
    }
}

/**
 * Finds files with the same contents.
 *
 * - lists regular files, without packages and files that are only in iCloud
 * - groups them by size, then by the hash of the beginning, then by the full hash
 * - returns the groups, the largest waste first
 */
func findDuplicates(_ folders: [String]) -> [(size: Int, paths: [String])] {
    let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
    var sizes: [Int: [String]] = [:]
    var seen = Set<UInt64>()
    for folder in folders {
        let files = FileManager.default.enumerator(
            at: URL(fileURLWithPath: folder), includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants])
        while let url = files?.nextObject() as? URL {
            var info = stat()
            guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG, Int(info.st_size) >= duplicateFileSize,
                info.st_flags & UInt32(SF_DATALESS) == 0, seen.insert(info.st_ino).inserted
            else {
                continue
            }
            sizes[Int(info.st_size), default: []].append(url.path)
        }
    }
    var groups: [(size: Int, paths: [String])] = []
    for (size, paths) in sizes where paths.count > 1 {
        let starts = Dictionary(grouping: paths) { fileHash($0, limit: 65536) }
        for (start, similar) in starts where start != nil && similar.count > 1 {
            let equal = Dictionary(grouping: similar) { fileHash($0) }
            groups += equal.filter { $0.key != nil && $0.value.count > 1 }.map { (size, $0.value.sorted()) }
        }
    }
    return groups.sorted { $0.size * ($0.paths.count - 1) > $1.size * ($1.paths.count - 1) }
}

/** Makes the removal of the extra copies. The excluded copies stay, and without them the first one does. */
private func copiesRemoval(_ group: (size: Int, paths: [String]), excluded: Set<String>) -> Removal? {
    let protected = group.paths.filter { !protectingKeys($0, in: excluded).isEmpty }
    let kept = protected.first ?? group.paths[0]
    let extra = group.paths.filter { $0 != kept && !protected.contains($0) }
    return extra.isEmpty ? nil : Removal(kind: .file(.copies(of: kept)), title: (kept as NSString).lastPathComponent, size: formatSize(Int64(group.size * extra.count)), paths: extra)
}

/** Collects the files with the same contents from the personal folders. */
func collectDuplicates() -> Report {
    var report = Report()
    let names = ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures"]
    let folders = names.map { home + "/" + $0 }
    let closed = folders.filter { folderState($0) == .closed }
    let groups = findDuplicates(folders.filter { folderState($0) == .open })
    let excluded = excludedKeys()
    let counted = groups.filter { group in group.paths.contains { protectingKeys($0, in: excluded).isEmpty } }
    let waste = counted.map { $0.size * ($0.paths.count - 1) }.reduce(0, +)
    report.verdict = closed.count == folders.count
        ? tr("Could not check", "Не ўдалося праверыць", "Не удалось проверить")
        : counted.isEmpty ? tr("None over \(formatSize(Int64(duplicateFileSize)))", "Няма большых за \(formatSize(Int64(duplicateFileSize)))", "Нет больше \(formatSize(Int64(duplicateFileSize)))") : formatSize(Int64(waste))
    report.size = Int64(waste)
    report.state = closed.count == folders.count ? .closed : nil
    report.rows = groups.map { group in
        Row(
            title: (group.paths[0] as NSString).lastPathComponent,
            detail: tr("\(plural(group.paths.count, "copy", "copies")): ", "\(count(group.paths.count, "копія", "копіі", "копій")): ", "\(count(group.paths.count, "копия", "копии", "копий")): ") + group.paths.map { shortPath(($0 as NSString).deletingLastPathComponent) }.joined(separator: ", "),
            value: formatSize(Int64(group.size * (group.paths.count - 1))), personal: true, size: Int64(group.size * (group.paths.count - 1)), keys: group.paths, removal: copiesRemoval(group, excluded: excluded))
    }
    if !closed.isEmpty {
        report.notice = tr("No access to the folders: ", "Няма доступу да папак: ", "Нет доступа к папкам: ") + closed.map { FileManager.default.displayName(atPath: $0) }.joined(separator: ", ") + "."
    }
    return report
}
