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
    tr("are not visible yet: press “Request access” at the top of the window.", "пакуль не відаць: націсніце «Запытаць доступ» уверсе акна.", "пока не видно: нажмите «Запросить доступ» вверху окна.")
}
/** Age after which an unopened application or an untouched project counts as abandoned. */
let abandonedAge: TimeInterval = 30 * 86400
/** Age after which an unchanged folder counts as left by a removed application. */
let leftoverAge: TimeInterval = 14 * 86400
/** Size below which leftovers are not worth the attention of the user. */
let smallLeftovers: Int64 = 1_000_000_000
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
    report.verdict = names.isEmpty
        ? tr("There are no local snapshots, they take up no space.", "Лакальных здымкаў няма, месца яны не займаюць.", "Локальных снимков нет, места они не занимают.")
        : tr("macOS keeps \(plural(names.count, "local snapshot", "local snapshots")) of the disk: temporary copies for Time Machine and updates. It usually deletes them itself when it needs space, so there is nothing to do.", "macOS захоўвае \(count(names.count, "лакальны здымак", "лакальныя здымкі", "лакальных здымкаў")) дыска: гэта часовыя копіі для Time Machine і абнаўленняў. Звычайна яна выдаляе іх сама, калі патрэбна месца, рабіць нічога не трэба.", "macOS хранит \(count(names.count, "локальный снимок", "локальных снимка", "локальных снимков")) диска: это временные копии для Time Machine и обновлений. Обычно она удаляет их сама, когда нужно место, делать ничего не нужно.")
    report.rows = names.map {
        Row(title: $0.contains("TimeMachine") ? tr("Time Machine snapshot", "Здымак Time Machine", "Снимок Time Machine") : tr("Snapshot before a macOS update", "Здымак перад абнаўленнем macOS", "Снимок перед обновлением macOS"), detail: snapshotDate(String($0)), keys: ["snapshot:" + $0])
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
 * - puts the longest unused applications first, then the running ones, then those without a date
 */
func collectApplications() -> Report {
    var report = Report()
    let running = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.resolvingSymlinksInPath().path })
    let excluded = excludedKeys()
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
            detail = tr("running now", "запушчана зараз", "запущена сейчас")
        } else if let launched {
            date = launched
            detail = describeLaunch(launched, isExact: opened != nil)
        }
        let isSite = Bundle(url: url)?.bundleIdentifier?.hasPrefix("com.google.Chrome.app.") ?? false
        if isSite {
            detail = tr("Chrome site, ", "сайт з Chrome, ", "сайт из Chrome, ") + detail
        }
        let size = diskUsage(url.path) ?? 0
        let isOld = Date().timeIntervalSince(date) > abandonedAge && protectingKeys(url.path, in: excluded).isEmpty
        let row = Row(title: url.deletingPathExtension().lastPathComponent, detail: detail, value: formatSize(size), warning: isOld, personal: isSite, size: size, keys: [url.path])
        found.append((date, size, isOld, row))
    }
    found.sort { $0.date < $1.date }
    let old = found.filter(\.isOld)
    let days = Int(abandonedAge / 86400)
    report.verdict = old.isEmpty
        ? tr("No forgotten apps: none has been unused for over \(days) days.", "Забытых праграм не знайшлі: ніводную не пакідалі без справы больш за \(days) дзён.", "Забытых программ не нашли: ни одну не оставляли без дела больше \(days) дней.")
        : tr("You have not opened \(plural(old.count, "app", "apps")) for over \(days) days. If you do not need them, \(formatSize(old.map(\.size).reduce(0, +))) will be freed.", "\(count(old.count, "праграму", "праграмы", "праграм")) вы не адкрывалі больш за \(days) дзён. Калі яны не патрэбныя, вызваліцца \(formatSize(old.map(\.size).reduce(0, +))).", "\(count(old.count, "программу", "программы", "программ")) вы не открывали больше \(days) дней. Если они не нужны, освободится \(formatSize(old.map(\.size).reduce(0, +))).")
    report.rows = found.map(\.row)
    report.size = old.map(\.size).reduce(0, +)
    report.notice = tr("“Approximately”: macOS has no exact date, \(appName) derived it from the files of the app. The size does not include your files in the app: save what you need before you remove it.", "«Прыкладна»: дакладнай даты ў macOS няма, \(appName) вызначыў яе па файлах праграмы. Вашы файлы ў праграме ў памер не ўваходзяць: перад выдаленнем захавайце патрэбнае.", "«Примерно»: точной даты у macOS нет, \(appName) определил её по файлам программы. Ваши файлы в программе в размер не входят: перед удалением сохраните нужное.")
    return report
}

/** Returns the first two parts of a bundle identifier, which name its developer. */
func developer(_ identifier: String) -> String {
    identifier.lowercased().split(separator: ".").prefix(2).joined(separator: ".")
}

/**
 * Collects the folders that removed applications probably left behind.
 *
 * - reads the identifiers of all applications that Spotlight knows
 * - selects the folders named after an identifier
 * - drops the folders of Apple and of developers with an installed application
 * - drops the folders with recent changes
 */
func collectLeftovers() -> Report {
    var report = Report()
    let list = run("/usr/bin/mdfind", ["-attr", "kMDItemCFBundleIdentifier", "kMDItemContentType == 'com.apple.application-bundle'"])
    let marker = "kMDItemCFBundleIdentifier = "
    let installed = Set(
        list.output.split(separator: "\n").compactMap { line in
            line.range(of: marker).map { developer(String(line[$0.upperBound...]).trimmingCharacters(in: .whitespaces)) }
        })
    guard !installed.isEmpty else {
        report.verdict = tr("Could not check: macOS did not return the list of apps. Try again later.", "Праверыць не ўдалося: macOS не аддала спіс праграм. Паспрабуйце пазней.", "Проверить не получилось: macOS не отдала список программ. Попробуйте позже.")
        report.state = .unchecked
        return report
    }
    let domains: Set<String> = ["com", "org", "net", "io", "dev", "app", "ai", "co", "me", "ru", "by", "pro"]
    var sizes: [String: Int64] = [:]
    var paths: [String: [String]] = [:]
    for folder in ["Application Support", "Caches", "Logs", "HTTPStorages", "WebKit"] {
        let root = home + "/Library/" + folder
        for name in (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? [] {
            let parts = name.split(separator: ".")
            guard parts.count >= 3, domains.contains(parts[0].lowercased()), !name.lowercased().hasPrefix("com.apple."),
                !installed.contains(developer(name)), NSWorkspace.shared.urlForApplication(withBundleIdentifier: name) == nil,
                Date().timeIntervalSince(lastActivity(URL(fileURLWithPath: root + "/" + name))) > leftoverAge
            else {
                continue
            }
            let title = parts.last == "ShipIt" ? parts.dropLast().joined(separator: ".") : name
            sizes[title, default: 0] += diskUsage(root + "/" + name) ?? 0
            paths[title, default: []].append(root + "/" + name)
        }
    }
    let excluded = excludedKeys()
    report.rows = sizes.sorted { $0.value > $1.value }.map { Row(title: $0.key, value: formatSize($0.value), size: $0.value, keys: paths[$0.key] ?? []) }
    let counted = report.rows.filter { !$0.isExcluded(in: excluded) }
    let leftoverTotal = counted.compactMap(\.size).reduce(0, +)
    report.verdict = counted.isEmpty
        ? tr("No leftovers of removed apps.", "Рэшткаў выдаленых праграм не знайшлі.", "Остатков удалённых программ не нашли.")
        : tr("Removed apps seem to have left \(formatSize(leftoverTotal)).\(leftoverTotal < smallLeftovers ? " It is little, you can leave it." : "") The folders may hold your data: if you are not sure, do not delete them.", "Падобна, ад выдаленых праграм засталося \(formatSize(leftoverTotal)).\(leftoverTotal < smallLeftovers ? " Гэта мала, можна не чапаць." : "") У папках могуць быць вашы даныя: не ўпэўненыя, не выдаляйце.", "Похоже, от удалённых программ осталось \(formatSize(leftoverTotal)).\(leftoverTotal < smallLeftovers ? " Это мало, можно не трогать." : "") В папках могут быть ваши данные: не уверены, не удаляйте.")
    report.size = leftoverTotal
    report.notice = tr("\(appName) judges by the name of the folder and may be wrong.", "\(appName) мяркуе па назве папкі і можа памыліцца.", "\(appName) судит по названию папки и может ошибиться.")
    return report
}

/** Collects the sizes of folders and explains which of them are closed. */
func collectFolders(_ folders: [(title: String, path: String)], empty: String, found: (String) -> String) -> Report {
    var report = Report()
    var total: Int64 = 0
    var closed: [String] = []
    let excluded = excludedKeys()
    for folder in folders {
        switch folderState(folder.path) {
        case .missing:
            continue
        case .closed:
            closed.append(folder.title)
        case .open:
            let size = diskUsage(folder.path) ?? 0
            total += protectingKeys(folder.path, in: excluded).isEmpty ? size : 0
            report.rows.append(Row(title: folder.title, value: formatSize(size), size: size, keys: [folder.path]))
        }
    }
    if !closed.isEmpty {
        report.notice = closed.joined(separator: ", ") + " " + accessNotice
    }
    report.size = total
    if report.rows.isEmpty, !closed.isEmpty {
        report.state = .closed
    }
    if total > 0 {
        report.verdict = found(formatSize(total))
    } else if closed.isEmpty {
        report.verdict = empty
    }
    return report
}

/** Collects the local backups of iPhone and iPad. */
func collectBackups() -> Report {
    collectFolders(
        [(tr("Backups", "Рэзервовыя копіі", "Резервные копии"), home + "/Library/Application Support/MobileSync/Backup")],
        empty: tr("There are no iPhone and iPad backups on this Mac.", "Рэзервовых копій iPhone і iPad на гэтым Mac няма.", "Резервных копий iPhone и iPad на этом Mac нет."),
        found: { tr("Backups take \($0). Before you delete an old one, make sure there is a newer one or a copy in iCloud.", "Копіі займаюць \($0). Перш чым выдаляць старую, пераканайцеся, што ёсць новая або копія ў iCloud.", "Копии занимают \($0). Прежде чем удалять старую, убедитесь, что есть новая или копия в iCloud.") })
}

/** Collects the simulators, the archives and the device files of Xcode. */
func collectXcode() -> Report {
    collectFolders([
        (tr("iPhone and iPad simulators", "Сімулятары iPhone і iPad", "Симуляторы iPhone и iPad"), home + "/Library/Developer/CoreSimulator"),
        (tr("iOS for simulators", "iOS для сімулятараў", "iOS для симуляторов"), "/Library/Developer/CoreSimulator"),
        (tr("Archives of released apps", "Архівы выпушчаных праграм", "Архивы выпущенных приложений"), home + "/Library/Developer/Xcode/Archives"),
        (tr("Files of connected devices", "Файлы падключаных прылад", "Файлы подключённых устройств"), home + "/Library/Developer/Xcode/iOS DeviceSupport"),
    ], empty: tr("There are no Xcode files, they take up no space.", "Файлаў Xcode няма, месца яны не займаюць.", "Файлов Xcode нет, места они не занимают."),
        found: { tr("Files for building iPhone apps take \($0). If you do not build them, you do not need the files. If you do, keep the archives: they hold released versions.", "Файлы для стварэння праграм пад iPhone займаюць \($0). Калі вы іх не ствараеце, яны не патрэбныя. Калі ствараеце, не выдаляйце архівы: у іх выпушчаныя версіі.", "Файлы для создания приложений под iPhone занимают \($0). Если вы их не создаёте, они не нужны. Если создаёте, не удаляйте архивы: в них выпущенные версии.") })
}

/** Collects the attachments of Messages and Mail. */
func collectAttachments() -> Report {
    collectFolders([
        (tr("Files from Messages", "Файлы з «Паведамленняў»", "Файлы из «Сообщений»"), home + "/Library/Messages/Attachments"),
        (tr("Letters and files from Mail", "Лісты і файлы з «Пошты»", "Письма и файлы из «Почты»"), home + "/Library/Mail"),
    ], empty: tr("There are no attachments, they take up no space.", "Укладанняў няма, месца яны не займаюць.", "Вложений нет, места они не занимают."),
        found: { tr("Letters, photos and files from your conversations take \($0). Delete the ones you do not need in Messages and Mail, but they may also disappear from your other devices.", "Лісты, фота і файлы з перапіскі займаюць \($0). Непатрэбныя выдаляйце ў саміх «Паведамленнях» і «Пошце», але яны могуць знікнуць і на іншых вашых прыладах.", "Письма, фото и файлы из переписки занимают \($0). Ненужные удаляйте в самих «Сообщениях» и «Почте», но они могут исчезнуть и на других ваших устройствах.") })
}

/** Returns the date of the last change in a project. */
func lastActivity(_ project: URL) -> Date {
    let files = FileManager.default
    let items = (try? files.contentsOfDirectory(at: project, includingPropertiesForKeys: nil)) ?? []
    let checked = items.filter { $0.lastPathComponent != "node_modules" } + ["index", "logs/HEAD"].map { project.appendingPathComponent(".git/" + $0) }
    return checked.compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }.max() ?? .distantPast
}

/** Collects the installed packages of projects without recent changes. */
func collectModules() -> Report {
    var report = Report()
    let root = home + "/Projects/"
    let list = run("/usr/bin/find", [root, "-maxdepth", "4", "-type", "d", "-name", "node_modules", "-print", "-prune"])
    let folders = list.output.split(separator: "\n").map(String.init)
    let projects = Dictionary(grouping: folders) { path in
        String(path.dropFirst(root.count).drop { $0 == "/" }.split(separator: "/").first ?? "")
    }
    var found: [(Int64, Row)] = []
    for (name, paths) in projects {
        let date = ([root + name] + paths.map { ($0 as NSString).deletingLastPathComponent })
            .map { lastActivity(URL(fileURLWithPath: $0)) }.max() ?? .distantPast
        guard Date().timeIntervalSince(date) > abandonedAge else {
            continue
        }
        let size = paths.compactMap(diskUsage).reduce(0, +)
        found.append((size, Row(title: name, detail: tr("not changed for \(formatAge(date))", "не змянялі \(formatAge(date))", "не меняли \(formatAge(date))"), value: formatSize(size), size: size, keys: paths)))
    }
    let excluded = excludedKeys()
    let total = found.filter { !$0.1.isExcluded(in: excluded) }.map(\.0).reduce(0, +)
    found.sort { $0.0 > $1.0 }
    report.verdict = total == 0
        ? tr("Nothing to clean in the Projects folder.", "У папцы Projects ачышчаць няма чаго.", "В папке Projects чистить нечего.")
        : tr("For developers: you can free \(formatSize(total)). Delete only the node_modules folder, not the project: it can be downloaded again.", "Для распрацоўшчыкаў: можна вызваліць \(formatSize(total)). Выдаляйце толькі папку node_modules, не сам праект: яна спампуецца зноў.", "Для разработчиков: можно освободить \(formatSize(total)). Удаляйте только папку node_modules, не сам проект: она скачается снова.")
    report.rows = found.map(\.1)
    report.size = total
    return report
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
        ? tr("Could not check: no access to the folders.", "Праверыць не ўдалося: няма доступу да папак.", "Проверить не удалось: нет доступа к папкам.")
        : counted.isEmpty ? tr("No duplicate files.", "Аднолькавых файлаў не знайшлі.", "Одинаковых файлов не нашли.") : tr("The same files are stored in several places. Keep one of each to free up to \(formatSize(Int64(waste))). Before you delete a copy, make sure you do not need it.", "Адны і тыя ж файлы ляжаць у некалькіх месцах. Калі пакінуць па адным, вызваліцца да \(formatSize(Int64(waste))). Перад выдаленнем праверце, што копія не патрэбная.", "Одни и те же файлы лежат в нескольких местах. Если оставить по одному, освободится до \(formatSize(Int64(waste))). Перед удалением проверьте, что копия не нужна.")
    report.size = Int64(waste)
    report.state = closed.count == folders.count ? .closed : nil
    report.rows = groups.map { group in
        Row(
            title: (group.paths[0] as NSString).lastPathComponent,
            detail: tr("\(plural(group.paths.count, "copy", "copies")): ", "\(count(group.paths.count, "копія", "копіі", "копій")): ", "\(count(group.paths.count, "копия", "копии", "копий")): ") + group.paths.map { shortPath(($0 as NSString).deletingLastPathComponent) }.joined(separator: ", "),
            value: formatSize(Int64(group.size * (group.paths.count - 1))), personal: true, size: Int64(group.size * (group.paths.count - 1)), keys: group.paths)
    }
    report.notice = tr("Checked the desktop, documents, downloads, movies, music and pictures, files over \(formatSize(Int64(duplicateFileSize))).", "Праверылі працоўны стол, дакументы, загрузкі, фільмы, музыку і выявы, файлы большыя за \(formatSize(Int64(duplicateFileSize))).", "Проверили рабочий стол, документы, загрузки, фильмы, музыку и картинки, файлы больше \(formatSize(Int64(duplicateFileSize))).")
    if !closed.isEmpty {
        report.notice! += tr("\nNo access to the folders: ", "\nНяма доступу да папак: ", "\nНет доступа к папкам: ") + closed.map { FileManager.default.displayName(atPath: $0) }.joined(separator: ", ") + "."
    }
    return report
}
