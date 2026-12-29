/**
 * @see https://developer.apple.com/documentation/corewlan/cwinterface
 * @see https://developer.apple.com/documentation/coreservices/file_metadata/mditem
 * @see https://docs.docker.com/reference/cli/docker/image/ls/
 * @see https://developer.apple.com/documentation/networkextension/neondemandruleconnect
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/session_service_commands.cc
 */
import CoreWLAN
import Foundation

/** One line of a section. */
struct Row: Identifiable {
    let id = UUID()
    var title: String
    var detail: String = ""
    var value: String = ""
    /** Addresses shown one under another instead of the value. */
    var addresses: [String] = []
    /** Marks a value that needs attention. */
    var warning = false
    /** Marks personal text that a snapshot hides. */
    var personal = false
    /** Bytes that the row takes on the disk, drawn as a bar. */
    var size: Int64?
    /** Paths or names of the items that the user can exclude from the cleaning. */
    var keys: [String] = []
    /** Items that the row sums up. */
    var children: [Row] = []
    /** Description of the process of macOS that the row shows. */
    var process: SystemProcess?
    /** Draws the row as the head of a card and its items as the lines of the card. */
    var isCard = false
    /** Path of the app whose icon stands before the title. */
    var app: String?
    /** Draws the icon of a process without an app. */
    var isProcess = false
    /** Muted text before the value: the site of a tab or the app of a process. */
    var source = ""
    /** Permission without which the row is empty. */
    var access: Access?
    /** Item that the row can move to the Trash. */
    var removal: Removal?
    /** Process that the user can end. */
    var target: ProcessTarget?
    /** Shows the button that opens Activity Monitor in the head of the card. */
    var hasMonitor = false
    /** Tab of a browser that the user can close. */
    var tab: TabTarget?
}

/** State of a section that its kind and its verdict do not tell. */
enum ReportState {
    /** The app may not read the data. */
    case closed
    /** Nothing was checked. */
    case unchecked
    /** Nothing was found. */
    case empty
    /** The result only informs. */
    case informing
    /** The result calls for attention, but nothing is broken. */
    case advising
    /** Something works worse than usual. Unlike an advice, it does not move the section up. */
    case limited
}

/** Collected contents of a section. */
struct Report {
    /** State in a few words that do not repeat the title of the section. */
    var verdict = ""
    /** Tells that the rows show the verdict too, so the open section leaves it out of its title. */
    var isVerdictInRows = false
    /** Tells what to do. The open section shows it with a mark above the rows. */
    var tip: String?
    /** Tells what the state means. The open section shows it above the rows. */
    var note: String?
    /** Marks a verdict that needs attention. */
    var isBad = false
    var rows: [Row] = []
    /** Explains missing data, for example a permission that is not granted. */
    var notice: String?
    /** Marks a report that is collected again when the user returns to the window. */
    var isIncomplete = false
    var state: ReportState?
    /** Bytes that the section takes on the disk. */
    var size: Int64?
    /** Free and total bytes of the disk. */
    var disk: (free: Int64, total: Int64)?
    /** Button that changes something on the Mac, after which the section is collected again. */
    var action: ReportAction?
    /** Permission without which the report is incomplete. */
    var access: Access?
}

/** Button of a report. */
struct ReportAction {
    let label: String
    /** Verdict after an action that did not help. */
    let failure: String
    /** Tip after an action that did not help. */
    let failureTip: String
    let run: () -> Void
}

/** Age after which Docker images count as old. */
let oldImageAge: TimeInterval = 30 * 86400
/** Age after which an open tab counts as idle. */
let idleTabAge: TimeInterval = 7 * 86400
/** Size from which a file counts as large. */
let largeFileSize: Int64 = 500_000_000
/** Processor load, in percent of one core, from which a process counts as greedy. */
let greedyLoad = 50.0
/** Memory use from which a process counts as greedy. */
let greedyMemory: Int64 = 1_000_000_000
/** Part of the original battery capacity, in percent, that Apple expects at the end of the battery life. */
let wornBattery = 80
/** Longest wait for the start of Docker in seconds. */
let dockerStartTime = 90
/** Number of rows shown in long lists. */
let rowLimit = 12

let home = NSHomeDirectory()

/** Replaces the home folder in a path with a tilde. */
func shortPath(_ path: String) -> String {
    path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
}

/** Collects the model, system, memory, disk, battery, low power mode and temperature of the Mac. */
func collectMac() -> Report {
    var report = Report()
    let profile = run("/usr/sbin/system_profiler", ["SPHardwareDataType", "SPPowerDataType", "-json"])
    let json = (try? JSONSerialization.jsonObject(with: Data(profile.output.utf8))) as? [String: Any]
    if let hardware = (json?["SPHardwareDataType"] as? [[String: Any]])?.first {
        report.rows.append(Row(title: tr("Model", "Мадэль", "Модель"), value: hardware["machine_name"] as? String ?? "Mac"))
        report.rows.append(Row(title: tr("Chip", "Чып", "Чип"), value: hardware["chip_type"] as? String ?? ""))
        report.rows.append(Row(title: tr("Memory", "Аператыўная памяць", "Оперативная память"), value: formatBytes(Int64(ProcessInfo.processInfo.physicalMemory), .memory)))
    }
    let version = ProcessInfo.processInfo.operatingSystemVersion
    report.rows.append(
        Row(title: "macOS", value: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"))
    let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
    if let disk = try? URL(fileURLWithPath: home).resourceValues(forKeys: keys),
        let total = disk.volumeTotalCapacity, let free = disk.volumeAvailableCapacityForImportantUsage
    {
        report.disk = (free, Int64(total))
    }
    var started = timeval()
    var size = MemoryLayout<timeval>.size
    sysctlbyname("kern.boottime", &started, &size, nil, 0)
    let minutes = (Int(Date().timeIntervalSince1970) - started.tv_sec) / 60
    report.rows.append(Row(title: tr("Time since restart", "Без перазагрузкі", "Без перезагрузки"), value: formatDuration(minutes)))
    for power in json?["SPPowerDataType"] as? [[String: Any]] ?? [] {
        if let health = power["sppower_battery_health_info"] as? [String: Any] {
            let capacity = health["sppower_battery_health_maximum_capacity"] as? String ?? ""
            let percent = Int(capacity.filter(\.isNumber))
            let isWorn = percent.map { $0 < wornBattery } ?? false
            let state = isWorn ? tr("Worn out", "Знасілася", "Износилась") : tr("Almost like new", "Амаль як новая", "Почти как новая")
            report.rows.append(
                Row(
                    title: tr("Battery", "Батарэя", "Батарея"),
                    value: percent.map { "\(state), \(formatPercent($0))" } ?? tr("no data", "няма даных", "нет данных"), warning: isWorn))
        }
    }
    let saving = ProcessInfo.processInfo.isLowPowerModeEnabled
    report.rows.append(
        Row(title: tr("Low Power Mode", "Рэжым энергазберажэння", "Режим энергосбережения"), value: saving ? tr("On", "Уключаны", "Включён") : tr("Off", "Выключаны", "Выключен"), warning: saving))
    let heat = heat()
    report.rows.append(Row(title: tr("Mac temperature", "Нагрэў", "Нагрев"), value: heat.state, warning: heat.isBad))
    return report
}

/** Formats a number of minutes with its two largest units. */
func formatDuration(_ minutes: Int) -> String {
    if minutes < 60 {
        return tr("\(minutes) min", "\(minutes) хв", "\(minutes) мин.")
    }
    return minutes < 1440 ? tr("\(minutes / 60) h \(minutes % 60) min", "\(minutes / 60) гадз \(minutes % 60) хв", "\(minutes / 60) ч. \(minutes % 60) мин.") : tr("\(plural(minutes / 1440, "day", "days")) \(minutes / 60 % 24) h", "\(count(minutes / 1440, "дзень", "дні", "дзён")) \(minutes / 60 % 24) гадз", "\(count(minutes / 1440, "день", "дня", "дней")) \(minutes / 60 % 24) ч.")
}

/**
 * Collects the VPN profiles and the interface of the default route.
 *
 * - lists the profiles with their states
 * - tells whether the internet goes through a VPN
 * - adds a tip when the internet goes past the VPN or there are several profiles
 */
func collectVpn() -> Report {
    var report = Report()
    var connected = false
    for line in run("/usr/sbin/scutil", ["--nc", "list"]).output.split(separator: "\n") {
        let parts = line.split(separator: "\"")
        guard line.contains("VPN"), parts.count > 1 else {
            continue
        }
        let isOn = line.contains("(Connected)")
        connected = connected || isOn
        report.rows.append(Row(title: String(parts[1]), value: isOn ? tr("On", "Уключаны", "Включён") : tr("Off", "Выключаны", "Выключен")))
    }
    if report.rows.count > 1 {
        report.tip = tr("VPN profiles can connect automatically and change routes and DNS. Remove unused ones.", "VPN-профілі могуць падключацца самі і мяняць маршруты і DNS. Выдаліце лішнія.", "VPN-профили могут подключаться сами и менять маршруты и DNS. Удалите лишние.")
    }
    if isVpnActive() {
        report.verdict = tr("On", "Уключаны", "Включён")
        report.isVerdictInRows = connected
    } else if connected {
        report.verdict = tr("On, your address may be visible", "Уключаны, ваш адрас можа быць бачны", "Включён, ваш адрес может быть виден")
        report.isVerdictInRows = true
        report.tip = tr("Your address may be visible. For a work VPN this is normal.", "Ваш адрас можа быць бачны. Для працоўнага VPN гэта нармальна.", "Ваш адрес может быть виден. Для рабочего VPN это нормально.")
        report.state = .advising
    } else {
        report.verdict = tr("Off", "Выключаны", "Выключен")
        report.isVerdictInRows = !report.rows.isEmpty
    }
    return report
}

/** Pages that return the address from which a request came, in the order of use. */
let addressPages = ["https://1.1.1.1/cdn-cgi/trace", "https://www.cloudflare.com/cdn-cgi/trace"]

/**
 * Finds the external IP address of the Mac.
 *
 * - requests each page until one answers
 * - reads the address from the answer
 */
func externalAddress() -> String? {
    for page in addressPages {
        let output = run("/usr/bin/curl", ["-s", "-m", "4", "-A", "Mozilla/5.0", page], timeout: 5).output
        if let line = output.split(separator: "\n").first(where: { $0.hasPrefix("ip=") }) {
            return String(line.dropFirst(3))
        }
    }
    return nil
}

/** Lists the addresses of all DNS servers of the system without repeats. */
func dnsServers() -> [String] {
    var servers: [String] = []
    for line in run("/usr/sbin/scutil", ["--dns"]).output.split(separator: "\n") where line.contains("nameserver[") {
        if let range = line.range(of: " : "), !servers.contains(String(line[range.upperBound...])) {
            servers.append(String(line[range.upperBound...]))
        }
    }
    return servers
}

/** Collects the external IP address and the DNS servers. */
func collectNetwork() -> Report {
    var report = Report()
    if let address = externalAddress() {
        report.rows = [Row(title: tr("External IP address", "Знешні IP-адрас", "Внешний IP-адрес"), addresses: [address], personal: !isVpnActive())]
    } else {
        report.isBad = !hasInternet()
        report.verdict = tr("Address not found", "Адрас не вызначаны", "Адрес не определён")
        report.tip = report.isBad ? tr("Check your internet connection.", "Праверце інтэрнэт.", "Проверьте интернет.") : nil
        report.note = report.isBad ? nil : tr("The internet works.", "Інтэрнэт працуе.", "Интернет работает.")
    }
    let servers = dnsServers()
    if !servers.isEmpty {
        report.rows.append(Row(title: "DNS", addresses: servers))
    }
    return report
}

/** Collects the parameters of the connected Wi-Fi network. */
func collectWifi() -> Report {
    var report = Report()
    guard let wifi = CWWiFiClient.shared().interface(), wifi.powerOn() else {
        report.verdict = tr("Off", "Выключаны", "Выключен")
        report.state = .unchecked
        return report
    }
    guard let channel = wifi.wlanChannel(), wifi.rssiValue() != 0 else {
        report.verdict = tr("Not connected", "Не падключаны", "Не подключён")
        report.state = .unchecked
        return report
    }
    if let name = wifi.ssid() {
        report.rows.append(Row(title: tr("Network", "Сетка", "Сеть"), value: name, personal: true))
    } else if !Access.location.isDecided {
        report.access = .location
    } else {
        report.notice = tr("To see the network name, turn on \(appName) in the settings: \(SettingsPage.location.path).", "Каб убачыць імя сеткі, уключыце \(appName) у наладах: \(SettingsPage.location.path).", "Чтобы увидеть имя сети, включите \(appName) в настройках: \(SettingsPage.location.path).")
    }
    let signal = wifi.rssiValue()
    report.isBad = signal <= -75
    if signal > -60 {
        report.verdict = tr("Good signal", "Добры сігнал", "Хороший сигнал")
    } else if report.isBad {
        report.verdict = tr("Weak signal", "Слабы сігнал", "Слабый сигнал")
        report.tip = tr("The internet may drop. Move closer to the router.", "Інтэрнэт можа прападаць. Сядзьце бліжэй да роўтара.", "Интернет может пропадать. Сядьте ближе к роутеру.")
    } else {
        report.verdict = tr("Fair signal", "Сярэдні сігнал", "Средний сигнал")
        report.tip = tr("It may be faster closer to the router.", "Бліжэй да роўтара можа быць хутчэй.", "Ближе к роутеру может быть быстрее.")
        report.state = .informing
    }
    let bands: [CWChannelBand: String] = [
        .band2GHz: tr("2.4 GHz", "2,4 ГГц", "2,4 ГГц"), .band5GHz: tr("5 GHz", "5 ГГц", "5 ГГц"),
        .band6GHz: tr("6 GHz", "6 ГГц", "6 ГГц"),
    ]
    if let band = bands[channel.channelBand] {
        report.rows.append(Row(title: tr("Band", "Дыяпазон", "Диапазон"), value: band))
    }
    report.rows.append(
        Row(title: tr("Speed", "Хуткасць", "Скорость"), value: tr("\(Int(wifi.transmitRate())) Mbps", "\(Int(wifi.transmitRate())) Мбіт/с", "\(Int(wifi.transmitRate())) Мбит/с")))
    return report
}

/** Personal folders that macOS opens only with a permission. */
private let guardedFolders = ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures"].map { home + "/" + $0 }

/** Text for a search that skips the personal folders, nil with full disk access. */
var searchNotice: String? {
    let text = "Desktop, Documents, Downloads and other personal folders are not searched without full disk access."
    return hasFullAccess() ? nil : tr(text, text, text)
}

/**
 * Finds folders of projects by name anywhere in the home folder.
 *
 * - skips the Library folder, hidden folders, installed packages, applications and photo libraries
 * - skips the personal folders without full disk access, so that macOS shows no requests
 * - stays on the disk of the home folder and does not follow links
 */
func projectFolders(_ names: [String]) -> [String] {
    let names = names.flatMap { ["-o", "-name", $0] }.dropFirst()
    let closed = [home + "/Library"] + (hasFullAccess() ? [] : guardedFolders)
    let skipped = closed.flatMap { ["-path", $0, "-o"] } + ["-name", "*.app", "-o", "-name", "*.photoslibrary", "-o", "-name", ".*", "-o", "-name", "node_modules"]
    let result = run(
        "/usr/bin/find", ["-x", home, "-mindepth", "1", "-type", "d", "("] + names + [")", "-print", "-prune", "-o", "-type", "d", "("] + skipped + [")", "-prune"], timeout: 120)
    return result.output.split(separator: "\n").map(String.init)
}

/** Collects the sizes of the files that can be deleted without loss. */
func collectCleanable() -> Report {
    var report = Report()
    let excluded = excludedKeys()
    report.rows = usable(commonKinds()).compactMap { kind in
        let sizes = diskUsage(kind.paths)
        let children = kind.paths.map { path in
            Row(title: path.hasPrefix(home + "/Library/") ? (path as NSString).lastPathComponent : shortPath(path), value: formatSize(sizes[path] ?? 0), size: sizes[path] ?? 0, keys: [path])
        }.sorted { $0.size! > $1.size! }
        let size = sizes.values.reduce(0, +)
        return size > 0 ? Row(title: kind.title, value: formatSize(size), size: size, keys: [kind.key], children: children) : nil
    }.sorted { $0.size! > $1.size! }
    let total = report.rows.map { cleanableSize($0, excluding: excluded) }.reduce(0, +)
    report.size = total
    report.verdict = total == 0 ? tr("Nothing", "Нічога", "Ничего") : formatSize(total)
    return report
}

/** Collects the old builds of projects, which the cleaning deletes too. */
func collectBuilds() -> Report {
    var report = Report()
    let excluded = excludedKeys()
    let paths = usable([buildsKind()]).flatMap(\.paths)
    let sizes = diskUsage(paths)
    if excluded.contains(buildsKey) {
        let size = sizes.values.reduce(0, +)
        report.rows = size > 0 ? [Row(title: tr("All builds", "Усе зборкі", "Все сборки"), value: formatSize(size), size: size, keys: [buildsKey])] : []
    } else {
        report.rows = paths.map { Row(title: shortPath($0), value: formatSize(sizes[$0] ?? 0), size: sizes[$0] ?? 0, keys: [$0]) }.sorted { $0.size! > $1.size! }
    }
    let total = report.rows.filter { !$0.isExcluded(in: excluded) }.compactMap(\.size).reduce(0, +)
    report.size = total
    report.verdict = total == 0 ? nothing : formatSize(total)
    let tip = "“Clean now” deletes these builds too. Builds with finished programs or running sites are not listed and are kept."
    report.tip = report.rows.isEmpty ? nil : tr(tip, tip, tip)
    report.notice = searchNotice
    return report
}

/** Returns the bytes that the cleaning deletes from a kind. */
func cleanableSize(_ kind: Row, excluding excluded: Set<String>) -> Int64 {
    kind.isExcluded(in: excluded) ? 0 : kind.children.filter { !$0.isExcluded(in: excluded) }.compactMap(\.size).reduce(0, +)
}

/** File with its size and the date of its last use. */
struct FoundFile {
    let path: String
    let size: Int64
    let used: Date
}

/** Returns the date when a file was last opened or added to its folder. */
func lastUse(_ url: URL) -> Date {
    let opened = NSMetadataItem(url: url)?.value(forAttribute: "kMDItemLastUsedDate") as? Date
    let added = try? url.resourceValues(forKeys: [.addedToDirectoryDateKey, .contentModificationDateKey])
    return [opened, added?.addedToDirectoryDate ?? added?.contentModificationDate].compactMap { $0 }.max() ?? Date()
}

/**
 * Measures the Downloads folder and the files and folders in it.
 *
 * - shows the largest items and every excluded one
 * - counts the excluded items in the size of the folder
 */
func collectDownloads() -> Report {
    var report = Report()
    guard Access.downloads.isDecided else {
        report.verdict = noAccess
        report.state = .unchecked
        report.access = .downloads
        return report
    }
    let folder = home + "/Downloads"
    guard folderState(folder) == .open else {
        report.verdict = noAccess
        report.tip = tr("Turn on \(appName) in the settings: \(SettingsPage.files.path).", "Уключыце \(appName) у наладах: \(SettingsPage.files.path).", "Включите \(appName) в настройках: \(SettingsPage.files.path).")
        report.state = .closed
        return report
    }
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { !$0.hasPrefix(".") }
    let sizes = diskUsage(names.map { folder + "/" + $0 })
    let items = sizes.sorted { $0.value > $1.value }.map { Row(title: ($0.key as NSString).lastPathComponent, value: formatSize($0.value), size: $0.value, keys: [$0.key]) }
    let excluded = excludedKeys()
    report.rows = items.filter { $0.isExcluded(in: excluded) } + items.filter { !$0.isExcluded(in: excluded) }.prefix(rowLimit)
    report.size = diskUsage(folder)
    report.verdict = report.size.map(formatSize) ?? tr("no data", "няма даных", "нет данных")
    return report
}

/** Collects the largest files of the home folder from the Spotlight index. */
func collectLargeFiles() -> Report {
    var report = Report()
    let found = run("/usr/bin/mdfind", ["-onlyin", home, "kMDItemFSSize > \(largeFileSize)"])
    let files = found.output.split(separator: "\n").compactMap { line -> FoundFile? in
        let url = URL(fileURLWithPath: String(line))
        let values = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey])
        guard values?.isRegularFile == true, let size = values?.totalFileAllocatedSize, Int64(size) > largeFileSize else {
            return nil
        }
        return FoundFile(path: url.path, size: Int64(size), used: lastUse(url))
    }.sorted { $0.size > $1.size }
    let excluded = excludedKeys()
    let counted = files.filter { protectingKeys($0.path, in: excluded).isEmpty }
    report.verdict = counted.isEmpty
        ? tr("None over \(formatSize(largeFileSize))", "Няма большых за \(formatSize(largeFileSize))", "Нет больше \(formatSize(largeFileSize))") : formatSize(counted.map(\.size).reduce(0, +))
    report.tip = files.isEmpty ? nil : tr("The Library folder holds app data. Delete only your own files.", "У папцы Library даныя праграм. Выдаляйце толькі свае файлы.", "В папке Library данные программ. Удаляйте только свои файлы.")
    report.rows = files.map {
        Row(
            title: ($0.path as NSString).lastPathComponent,
            detail: shortPath(($0.path as NSString).deletingLastPathComponent), value: formatSize($0.size), size: $0.size, keys: [$0.path])
    }
    report.size = counted.map(\.size).reduce(0, +)
    return report
}

/** Location of the Docker app. */
let dockerPath = "/Applications/Docker.app"

/** First release of Docker. Some images carry an earlier date in place of the real one. */
let dockerRelease = Date(timeIntervalSince1970: 1_363_737_600)

/** Translates a size that Docker prints. */
func formatImageSize(_ size: String) -> String {
    let units = tr("GB MB kB", "ГБ МБ КБ", "ГБ МБ КБ").split(separator: " ").map(String.init)
    let translated = zip(["GB", "MB", "kB"], units).reduce(size) { $0.replacingOccurrences(of: $1.0, with: " " + $1.1) }
    return translated.replacingOccurrences(of: ".", with: tr(".", ",", ","))
}

/** Starts the Docker app behind the other windows and waits until it answers. */
func startDocker(_ docker: String) {
    let deadline = Date().addingTimeInterval(TimeInterval(dockerStartTime))
    _ = run("/usr/bin/open", ["-g", "-a", dockerPath], timeout: 20)
    while Date() < deadline, run(docker, ["info"], timeout: 10).status != 0 {
        Thread.sleep(forTimeInterval: 2)
    }
}

/** Collects the Docker images that were created long ago. */
func collectDocker() -> Report {
    var report = Report()
    let paths = ["/usr/local/bin/docker", "/opt/homebrew/bin/docker"]
    guard let docker = paths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
        report.verdict = tr("Docker is not installed", "Docker не ўсталяваны", "Docker не установлен")
        return report
    }
    let list = run(docker, ["image", "ls", "--format", "json"], timeout: 20)
    guard list.status == 0 else {
        report.verdict = tr("Docker is closed", "Docker закрыты", "Docker закрыт")
        report.isIncomplete = true
        report.state = .unchecked
        if FileManager.default.fileExists(atPath: dockerPath) {
            report.action = ReportAction(
                label: tr("Start Docker", "Запусціць Docker", "Запустить Docker"), failure: tr("Docker has not answered yet", "Docker пакуль не адказаў", "Docker пока не ответил"),
                failureTip: tr("Wait a minute or open it yourself.", "Пачакайце хвіліну або адкрыйце яго самі.", "Подождите минуту или откройте его сами.")) { startDocker(docker) }
        }
        return report
    }
    let used = Set(run(docker, ["ps", "-a", "--format", "{{.Image}}"], timeout: 20).output.split(separator: "\n").map { $0.split(separator: "/").last?.contains(":") == false ? $0 + ":latest" : String($0) })
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
    var total = 0
    var images: [(Date, Row)] = []
    for line in list.output.split(separator: "\n") {
        guard let image = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any] else {
            continue
        }
        total += 1
        let created = (image["CreatedAt"] as? String ?? "").split(separator: " ").prefix(3).joined(separator: " ")
        guard let date = format.date(from: created), date > dockerRelease, Date().timeIntervalSince(date) > oldImageAge else {
            continue
        }
        let name = "\(image["Repository"] ?? ""):\(image["Tag"] ?? "")"
        let inUse = used.contains(name) || used.contains(image["ID"] as? String ?? "")
        images.append(
            (date, Row(
                title: name, detail: tr("Created \(formatAge(date)) ago, \(inUse ? "in use" : "not in use")", "Створаны \(formatAge(date)) таму, \(inUse ? "выкарыстоўваецца" : "не выкарыстоўваецца")", "Создан \(formatAge(date)) назад, \(inUse ? "используется" : "не используется")"),
                value: formatImageSize(image["Size"] as? String ?? ""), keys: ["docker:" + name])))
    }
    images.sort { $0.0 < $1.0 }
    report.verdict = images.isEmpty ? nothing : tr(plural(images.count, "image", "images"), count(images.count, "вобраз", "вобразы", "вобразаў"), count(images.count, "образ", "образа", "образов"))
    report.tip = images.isEmpty
        ? nil
        : tr("Older than \(Int(oldImageAge / 86400)) days. Delete the unused ones only if you can download or build them again.", "Старэйшыя за \(Int(oldImageAge / 86400)) дзён. Выдаляйце тыя, што не выкарыстоўваюцца, толькі калі зможаце спампаваць або сабраць іх зноў.", "Старше \(Int(oldImageAge / 86400)) дней. Удаляйте неиспользуемые, только если сможете скачать или собрать их снова.")
    report.rows = images.map(\.1)
    return report
}

/** Running process from the process table. */
struct ProcessEntry {
    let pid: Int
    let parent: Int
    let user: Int
    let state: String
    var load: Double
    var memory: Int64
    let elapsed: String
    let path: String

    var name: String { (path as NSString).lastPathComponent }
}

/** Reads the process table. */
func readProcesses() -> [ProcessEntry] {
    run("/bin/ps", ["-axo", "pid=,ppid=,uid=,stat=,%cpu=,rss=,etime=,comm="]).output.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: " ", maxSplits: 7, omittingEmptySubsequences: true)
        guard parts.count == 8, let pid = Int(parts[0]), let parent = Int(parts[1]), let user = Int(parts[2]) else {
            return nil
        }
        return ProcessEntry(
            pid: pid, parent: parent, user: user, state: String(parts[3]),
            load: Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0,
            memory: (Int64(parts[5]) ?? 0) * 1024, elapsed: String(parts[6]),
            path: parts[7].trimmingCharacters(in: .whitespaces))
    }
}

/** Seconds over which the current load of the processes is measured, long enough to pass over short bursts. */
let loadPeriod = 10.0

/** Turns a size of the top command, such as 811M+, into bytes. */
private func topBytes(_ text: Substring) -> Int64 {
    let size = text.trimmingCharacters(in: CharacterSet(charactersIn: "+-"))
    let units: [Character: Double] = ["B": 1, "K": 1024, "M": 1_048_576, "G": 1_073_741_824]
    guard let unit = size.last, let factor = units[unit], let number = Double(size.dropLast().replacingOccurrences(of: ",", with: ".")) else {
        return 0
    }
    return Int64(number * factor)
}

/**
 * Reads the process table with the load at this moment and the memory as Activity Monitor counts it.
 *
 * - measures with the top command, which also sees the processes of macOS and of other users
 * - reads the exact memory of the processes of the user from the kernel
 * - adds the kernel, which the process table leaves out
 */
private func readCurrentLoad() -> [ProcessEntry] {
    let output = run("/usr/bin/top", ["-l", "2", "-s", String(Int(loadPeriod)), "-stats", "pid,cpu,mem"]).output
    let sample = output.components(separatedBy: "\nPID ").last ?? ""
    var measured: [Int: (load: Double, memory: Int64)] = [:]
    for line in sample.split(separator: "\n").dropFirst() {
        let parts = line.split(separator: " ")
        if parts.count >= 3, let pid = Int(parts[0]), let load = Double(parts[1].replacingOccurrences(of: ",", with: ".")) {
            measured[pid] = (load, topBytes(parts[2]))
        }
    }
    var processes = readProcesses().filter { $0.pid != 0 }.map { process in
        var process = process
        if let new = measured[process.pid] {
            process.load = new.load
            process.memory = memoryFootprint(pid_t(process.pid)) ?? new.memory
        }
        return process
    }
    if let kernel = measured[0] {
        processes.append(ProcessEntry(pid: 0, parent: 0, user: 0, state: "", load: kernel.load, memory: kernel.memory, elapsed: "", path: "kernel_task"))
    }
    return processes
}

/**
 * Collects the frozen apps, the processes with the greatest load and memory, and the dead and orphaned processes.
 *
 * - selects zombies by the process state
 * - selects greedy processes by processor load and memory
 * - selects processes of the user that lost their parent and do not belong to launchd
 * - joins orphaned processes with the same name
 * - names in the verdict the app with the greatest load, or a frozen app
 */
func collectProcesses() -> Report {
    var report = Report()
    let all = readCurrentLoad()
    let dead = all.filter { $0.state.hasPrefix("Z") }
    let greedy = all.filter { $0.load >= greedyLoad || $0.memory >= greedyMemory }.sorted { $0.memory > $1.memory }
    let system = ["/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/Library/", "/Applications/"]
    let managed = Set(run("/bin/launchctl", ["list"]).output.split(separator: "\n").compactMap { Int($0.split(separator: "\t")[0]) })
    let orphaned = all.filter { process in
        process.parent == 1 && process.user == Int(getuid()) && !process.path.contains(".app/")
            && !managed.contains(process.pid) && !system.contains { process.path.hasPrefix($0) }
    }
    let memory: ([ProcessEntry]) -> Int64 = { processes in
        processes.map(\.memory).reduce(0, +)
    }
    let load: ([ProcessEntry]) -> String = { processes in
        tr("CPU \(Int(processes.map(\.load).reduce(0, +)))%, memory \(formatSize(memory(processes)))", "Працэсар \(Int(processes.map(\.load).reduce(0, +))) %, памяць \(formatSize(memory(processes)))", "Процессор \(Int(processes.map(\.load).reduce(0, +))) %, память \(formatSize(memory(processes)))")
    }
    let named = Dictionary(grouping: greedy) { (process: ProcessEntry) -> String in applicationName(process.path) ?? process.name }
    let busy = named.sorted { memory($0.value) > memory($1.value) }
    let described = named.compactMapValues { processes -> SystemProcess? in
        let found = processes.map { systemProcess($0.pid) }
        return found.contains { $0 == nil } ? nil : found.first ?? nil
    }
    let apps = busy.filter { described[$0.key] == nil }
    let loudest = apps.filter { $0.value.contains { $0.load >= greedyLoad } }
        .max { $0.value.map(\.load).reduce(0, +) < $1.value.map(\.load).reduce(0, +) }
    let frozen = frozenApps()
    report.rows = processCards(all, frozen: frozen)
    let small = orphaned + dead
    if !small.isEmpty {
        let names = Set(orphaned.map(\.name)).sorted().prefix(3).joined(separator: ", ")
        report.rows.append(Row(title: tr("Processes of closed apps: \(small.count)", "Працэсы закрытых праграм: \(small.count)", "Процессы закрытых программ: \(small.count)"), detail: (names.isEmpty ? "" : names + ", ") + (names.isEmpty ? tr("Can be left alone", "Можна не чапаць", "Можно не трогать") : tr("can be left alone", "можна не чапаць", "можно не трогать")), value: load(small)))
    }
    if let first = frozen?.first {
        let text = frozen!.count == 1 ? "\(first.name) is not responding" : "\(frozen!.count) apps are not responding"
        report.verdict = tr(text, text, text)
        report.state = .advising
        return report
    }
    guard let first = loudest?.key ?? apps.first?.key else {
        report.verdict = busy.isEmpty ? tr("Nothing", "Нічога", "Ничего") : tr("macOS itself is busy", "Занятая сама macOS", "Занята сама macOS")
        report.note = busy.isEmpty ? nil : passingNote
        report.state = busy.isEmpty ? .empty : .informing
        return report
    }
    report.verdict = busy.count == 1 ? first : tr("\(first) and \(busy.count - 1) more", "\(first) і яшчэ \(busy.count - 1)", "\(first) и ещё \(busy.count - 1)")
    report.tip = tr("If the Mac is slow, close the apps you do not need, but leave unfamiliar ones alone.", "Калі Mac тармозіць, закрыйце лішняе, незнаёмае не чапайце.", "Если Mac тормозит, закройте лишнее, незнакомое не трогайте.")
    report.state = loudest == nil ? .informing : .advising
    return report
}
