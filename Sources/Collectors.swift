/**
 * @see https://developer.apple.com/documentation/corewlan/cwinterface
 * @see https://developer.apple.com/documentation/coreservices/file_metadata/mditem
 * @see https://docs.docker.com/reference/cli/docker/image/ls/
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
}

/** State of a section that its kind and its verdict do not tell. */
enum ReportState {
    /** The app may not read the data. */
    case closed
    /** Nothing was checked. */
    case unchecked
    /** The result only informs. */
    case informing
}

/** Collected contents of a section. */
struct Report {
    /** Tells in words what the result means for the user. */
    var verdict = ""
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
    let run: () -> Void
}

/** Age after which Docker images count as old. */
let oldImageAge: TimeInterval = 30 * 86400
/** Age after which unopened items of the Downloads folder count as old. */
let oldDownloadAge: TimeInterval = 14 * 86400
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

/** Collects the model, system, memory, disk and battery of the Mac. */
func collectMac() -> Report {
    var report = Report()
    let profile = run("/usr/sbin/system_profiler", ["SPHardwareDataType", "SPPowerDataType", "-json"])
    let json = (try? JSONSerialization.jsonObject(with: Data(profile.output.utf8))) as? [String: Any]
    if let hardware = (json?["SPHardwareDataType"] as? [[String: Any]])?.first {
        report.rows.append(Row(title: tr("Model", "Мадэль", "Модель"), value: hardware["machine_name"] as? String ?? "Mac"))
        report.rows.append(Row(title: tr("Chip", "Чып", "Чип"), value: hardware["chip_type"] as? String ?? ""))
        report.rows.append(Row(title: tr("Memory", "Аператыўная памяць", "Оперативная память"), detail: tr("For open apps", "Для адкрытых праграм", "Для открытых программ"), value: formatBytes(Int64(ProcessInfo.processInfo.physicalMemory), .memory)))
    }
    let version = ProcessInfo.processInfo.operatingSystemVersion
    report.rows.append(
        Row(title: "macOS", value: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"))
    let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
    if let disk = try? URL(fileURLWithPath: home).resourceValues(forKeys: keys),
        let total = disk.volumeTotalCapacity, let free = disk.volumeAvailableCapacityForImportantUsage
    {
        report.disk = (free, Int64(total))
        report.isBad = free * 10 < Int64(total)
        report.verdict = report.isBad
            ? tr("The disk is almost full. Free some space, or the Mac may slow down.", "Месца на дыску мала. Вызваліце яго, інакш Mac можа тармазіць.", "Места на диске мало. Освободите его, иначе Mac может тормозить.") : tr("There is enough disk space.", "Месца на дыску дастаткова.", "Места на диске достаточно.")
    }
    var started = timeval()
    var size = MemoryLayout<timeval>.size
    sysctlbyname("kern.boottime", &started, &size, nil, 0)
    let minutes = (Int(Date().timeIntervalSince1970) - started.tv_sec) / 60
    report.rows.append(Row(title: tr("Time since restart", "Працуе без перазагрузкі", "Работает без перезагрузки"), value: formatDuration(minutes)))
    for power in json?["SPPowerDataType"] as? [[String: Any]] ?? [] {
        if let health = power["sppower_battery_health_info"] as? [String: Any] {
            let capacity = health["sppower_battery_health_maximum_capacity"] as? String ?? ""
            let percent = Int(capacity.filter(\.isNumber))
            let isWorn = percent.map { $0 < wornBattery } ?? false
            let state = isWorn ? tr("Drains faster than a new one", "Разраджаецца хутчэй за новую", "Разряжается быстрее новой") : tr("Holds almost like new", "Трымае амаль як новая", "Держит почти как новая")
            report.rows.append(
                Row(
                    title: tr("Battery", "Батарэя", "Батарея"), detail: percent.map { "\(state): \(formatPercent($0))" } ?? "",
                    value: percent == nil ? tr("no data", "няма даных", "нет данных") : isWorn ? tr("worn out", "знасілася", "износилась") : tr("fine", "у парадку", "в порядке"), warning: isWorn))
        }
    }
    return report
}

/** Formats a number of minutes with its two largest units. */
func formatDuration(_ minutes: Int) -> String {
    if minutes < 60 {
        return tr("\(minutes) min", "\(minutes) хв", "\(minutes) мин.")
    }
    return minutes < 1440 ? tr("\(minutes / 60) h \(minutes % 60) min", "\(minutes / 60) гадз \(minutes % 60) хв", "\(minutes / 60) ч. \(minutes % 60) мин.") : tr("\(plural(minutes / 1440, "day", "days")) \(minutes / 60 % 24) h", "\(count(minutes / 1440, "дзень", "дні", "дзён")) \(minutes / 60 % 24) гадз", "\(count(minutes / 1440, "день", "дня", "дней")) \(minutes / 60 % 24) ч.")
}

/** Collects the VPN services and the interface of the default route. */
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
        report.rows.append(Row(title: String(parts[1]), value: isOn ? tr("on", "уключаны", "включён") : tr("off", "выключаны", "выключен")))
    }
    if isVpnActive() {
        report.verdict = tr("The VPN is on: sites see the address of the VPN, not yours.", "VPN уключаны: сайты бачаць адрас VPN, а не ваш.", "VPN включён: сайты видят адрес VPN, а не ваш.")
    } else {
        report.verdict = connected ? tr("The VPN is on, but sites may see where you are. For a work VPN this is normal.", "VPN уключаны, але сайты могуць бачыць, адкуль вы. Для працоўнага VPN гэта нармальна.", "VPN включён, но сайты могут видеть, откуда вы. Для рабочего VPN это нормально.") : tr("The VPN is off: sites see your country and roughly your city.", "VPN выключаны: сайты бачаць вашу краіну і прыкладна горад.", "VPN выключен: сайты видят вашу страну и примерно город.")
        report.isBad = connected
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
        report.rows = [Row(title: tr("External IP address", "Знешні IP-адрас", "Внешний IP-адрес"), value: address, personal: !isVpnActive())]
    } else {
        report.isBad = !hasInternet()
        report.verdict = report.isBad
            ? tr("Could not get the external IP address. Check your internet connection.", "Знешні IP-адрас даведацца не ўдалося. Праверце інтэрнэт.", "Внешний IP-адрес узнать не получилось. Проверьте интернет.")
            : tr("Could not get the external IP address. The internet works.", "Знешні IP-адрас даведацца не ўдалося. Інтэрнэт працуе.", "Внешний IP-адрес узнать не получилось. Интернет работает.")
    }
    let servers = dnsServers()
    if !servers.isEmpty {
        report.rows.append(Row(title: "DNS", value: servers.joined(separator: "\n")))
    }
    return report
}

/** Collects the parameters of the connected Wi-Fi network. */
func collectWifi() -> Report {
    var report = Report()
    guard let wifi = CWWiFiClient.shared().interface(), wifi.powerOn() else {
        report.verdict = tr("Wi-Fi is off.", "Wi-Fi выключаны.", "Wi-Fi выключен.")
        report.state = .unchecked
        return report
    }
    guard let channel = wifi.wlanChannel(), wifi.rssiValue() != 0 else {
        report.verdict = tr("The Mac is not connected to Wi-Fi.", "Mac не падключаны да Wi-Fi.", "Mac не подключён к Wi-Fi.")
        report.state = .unchecked
        return report
    }
    if let name = wifi.ssid() {
        report.rows.append(Row(title: tr("Network", "Сетка", "Сеть"), value: name, personal: true))
    } else if !Access.location.isDecided {
        report.access = .location
    } else {
        report.notice = tr("To see the network name, turn on \(appName) in the settings: \(SettingsPage.location.path).", "Каб убачыць імя сеткі, уключыце \(appName) у наладах: \(SettingsPage.location.path).", "Чтобы увидеть имя сети, включите \(appName) в Настройках: \(SettingsPage.location.path).")
    }
    let signal = wifi.rssiValue()
    report.isBad = signal <= -75
    if signal > -60 {
        report.verdict = tr("The signal is good.", "Сігнал добры.", "Сигнал хороший.")
    } else {
        report.verdict = report.isBad ? tr("The signal is weak, the internet may drop. Move closer to the router.", "Сігнал слабы, інтэрнэт можа прападаць. Сядзьце бліжэй да роўтара.", "Сигнал слабый, интернет может пропадать. Сядьте ближе к роутеру.") : tr("The signal is fair. It may be faster closer to the router.", "Сігнал сярэдні. Бліжэй да роўтара можа быць хутчэй.", "Сигнал средний. Ближе к роутеру может быть быстрее.")
    }
    report.rows.append(
        Row(title: tr("Signal", "Сігнал", "Сигнал"), value: signal > -60 ? tr("good", "добры", "хороший") : signal > -75 ? tr("fair", "сярэдні", "средний") : tr("weak", "слабы", "слабый"), warning: report.isBad))
    let bands: [CWChannelBand: (String, String)] = [
        .band2GHz: (tr("2.4 GHz", "2,4 ГГц", "2,4 ГГц"), tr("reaches farther but slower", "ловіць далей, але павольней", "ловит дальше, но медленнее")), .band5GHz: (tr("5 GHz", "5 ГГц", "5 ГГц"), tr("fast but only near the router", "хуткі, але толькі недалёка ад роўтара", "быстрый, но только недалеко от роутера")),
        .band6GHz: (tr("6 GHz", "6 ГГц", "6 ГГц"), tr("the fastest but only next to the router", "самы хуткі, але толькі побач з роўтарам", "самый быстрый, но только рядом с роутером")),
    ]
    if let band = bands[channel.channelBand] {
        report.rows.append(Row(title: tr("Wi-Fi band", "Дыяпазон Wi-Fi", "Диапазон Wi-Fi"), detail: band.1, value: band.0))
    }
    report.rows.append(
        Row(title: tr("Wi-Fi speed", "Хуткасць Wi-Fi", "Скорость Wi-Fi"), detail: tr("Between the Mac and the router", "Паміж Mac і роўтарам", "Между Mac и роутером"), value: tr("\(Int(wifi.transmitRate())) Mbps", "\(Int(wifi.transmitRate())) Мбіт/с", "\(Int(wifi.transmitRate())) Мбит/с")))
    return report
}

/** Finds build folders of projects in the Projects folder. */
func buildFolders() -> [String] {
    let result = run(
        "/usr/bin/find",
        [
            home + "/Projects", "-maxdepth", "4", "-type", "d", "(", "-name", "node_modules", "-prune", "-o", "(",
            "-name", "target", "-o", "-name", ".next", ")", "-print", "-prune", ")",
        ])
    return result.output.split(separator: "\n").map(String.init)
}

/** Collects the sizes of the files that can be deleted without loss. */
func collectCleanable() -> Report {
    var report = Report()
    let excluded = excludedKeys()
    report.rows = cleanableKinds().compactMap { kind in
        let sizes = diskUsage(kind.paths)
        let children = kind.paths.map { path in
            Row(title: path.hasPrefix(home + "/Library/") ? (path as NSString).lastPathComponent : shortPath(path), value: formatSize(sizes[path] ?? 0), size: sizes[path] ?? 0, keys: [path])
        }.sorted { $0.size! > $1.size! }
        let size = sizes.values.reduce(0, +)
        return size > 0 ? Row(title: kind.title, detail: kind.detail, value: formatSize(size), size: size, keys: [kind.key], children: children) : nil
    }.sorted { $0.size! > $1.size! }
    let total = report.rows.map { cleanableSize($0, excluding: excluded) }.reduce(0, +)
    report.size = total
    report.verdict = total == 0 ? tr("Nothing to clean.", "Ачышчаць няма чаго.", "Чистить нечего.") : tr("You can free up to \(formatSize(total)).", "Можна вызваліць да \(formatSize(total)).", "Можно освободить до \(formatSize(total)).")
    report.notice = tr("Caches of open apps are not included.", "Кэш адкрытых праграм не ўлічаны.", "Кэш открытых программ не учтён.")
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

/** Collects the items of the Downloads folder that nobody opened for a long time. */
func collectDownloads() -> Report {
    var report = Report()
    guard Access.downloads.isDecided else {
        report.verdict = Access.downloads.gap
        report.state = .unchecked
        report.access = .downloads
        return report
    }
    let folder = URL(fileURLWithPath: home + "/Downloads")
    guard let items = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) else {
        report.verdict = tr("\(appName) cannot see the Downloads folder.", "\(appName) не бачыць папку «Загрузкі».", "\(appName) не видит папку «Загрузки».")
        report.notice = tr("Turn on \(appName) in the settings: \(SettingsPage.files.path).", "Уключыце \(appName) у наладах: \(SettingsPage.files.path).", "Включите \(appName) в Настройках: \(SettingsPage.files.path).")
        report.state = .closed
        return report
    }
    let old = items.compactMap { url -> FoundFile? in
        let used = lastUse(url)
        guard Date().timeIntervalSince(used) > oldDownloadAge else {
            return nil
        }
        return FoundFile(path: url.path, size: diskUsage(url.path) ?? 0, used: used)
    }.sorted { $0.size > $1.size }
    let excluded = excludedKeys()
    let counted = old.filter { protectingKeys($0.path, in: excluded).isEmpty }
    let days = Int(oldDownloadAge / 86400)
    report.verdict = counted.isEmpty
        ? tr("There are no old files.", "Старых файлаў няма.", "Старых файлов нет.")
        : tr("You have not opened \(plural(counted.count, "file", "files")) for over \(days) days. You can free up to \(formatSize(counted.map(\.size).reduce(0, +))).", "\(count(counted.count, "файл", "файлы", "файлаў")) вы не адкрывалі больш за \(days) дзён. Можна вызваліць да \(formatSize(counted.map(\.size).reduce(0, +))).", "\(count(counted.count, "файл", "файла", "файлов")) вы не открывали больше \(days) дней. Можно освободить до \(formatSize(counted.map(\.size).reduce(0, +))).")
    report.rows = old.map {
        Row(
            title: ($0.path as NSString).lastPathComponent, detail: tr("not opened for \(formatAge($0.used))", "не адкрывалі \(formatAge($0.used))", "не открывали \(formatAge($0.used))"),
            value: formatSize($0.size), personal: true, size: $0.size, keys: [$0.path])
    }
    report.size = counted.map(\.size).reduce(0, +)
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
        ? tr("There are no very large files.", "Вельмі вялікіх файлаў няма.", "Очень больших файлов нет.")
        : tr("\(plural(counted.count, "file takes", "files take")) \(formatSize(counted.map(\.size).reduce(0, +))). Delete only your own and leave the Library folder alone.", "\(count(counted.count, "файл займае", "файлы займаюць", "файлаў займаюць")) \(formatSize(counted.map(\.size).reduce(0, +))). Выдаляйце толькі свае, папку Library не чапайце.", "\(count(counted.count, "файл занимает", "файла занимают", "файлов занимают")) \(formatSize(counted.map(\.size).reduce(0, +))). Удаляйте только свои, папку Library не трогайте.")
    report.rows = files.map {
        Row(
            title: ($0.path as NSString).lastPathComponent,
            detail: shortPath(($0.path as NSString).deletingLastPathComponent), value: formatSize($0.size), size: $0.size, keys: [$0.path])
    }
    report.size = counted.map(\.size).reduce(0, +)
    report.notice = tr("Only files over \(formatSize(largeFileSize)) are shown. Hidden folders are not checked.", "Паказаны толькі файлы большыя за \(formatSize(largeFileSize)). Схаваныя папкі не правяраюцца.", "Показаны только файлы больше \(formatSize(largeFileSize)). Скрытые папки не проверяются.")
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
        report.verdict = tr("Docker is not installed.", "Docker не ўсталяваны.", "Docker не установлен.")
        return report
    }
    let list = run(docker, ["image", "ls", "--format", "json"], timeout: 20)
    guard list.status == 0 else {
        report.verdict = tr("Docker is closed. Start it to see old images.", "Docker закрыты. Запусціце яго, каб убачыць старыя вобразы.", "Docker закрыт. Запустите его, чтобы увидеть старые образы.")
        report.isIncomplete = true
        report.state = .unchecked
        if FileManager.default.fileExists(atPath: dockerPath) {
            report.action = ReportAction(label: tr("Start Docker", "Запусціць Docker", "Запустить Docker"), failure: tr("Docker has not answered yet. Wait a minute or open it yourself.", "Docker пакуль не адказаў. Пачакайце хвіліну або адкрыйце яго самі.", "Docker пока не ответил. Подождите минуту или откройте его сами.")) { startDocker(docker) }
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
                title: name, detail: tr("created \(formatAge(date)) ago, \(inUse ? "in use" : "not in use")", "створаны \(formatAge(date)) таму, \(inUse ? "выкарыстоўваецца" : "не выкарыстоўваецца")", "создан \(formatAge(date)) назад, \(inUse ? "используется" : "не используется")"),
                value: formatImageSize(image["Size"] as? String ?? ""), keys: ["docker:" + name])))
    }
    images.sort { $0.0 < $1.0 }
    report.verdict = images.isEmpty
        ? tr("There are no old images.", "Старых вобразаў няма.", "Старых образов нет.")
        : tr("\(plural(images.count, "image is", "images are")) older than \(Int(oldImageAge / 86400)) days. Delete the unused ones only if you can download or build them again.", "\(count(images.count, "вобраз старэйшы", "вобразы старэйшыя", "вобразаў старэйшыя")) за \(Int(oldImageAge / 86400)) дзён. Выдаляйце тыя, што не выкарыстоўваюцца, толькі калі зможаце спампаваць або сабраць іх зноў.", "\(count(images.count, "образ старше", "образа старше", "образов старше")) \(Int(oldImageAge / 86400)) дней. Удаляйте неиспользуемые, только если сможете скачать или собрать их снова.")
    report.rows = images.map(\.1)
    return report
}

/** Running process from the process table. */
struct ProcessEntry {
    let pid: Int
    let parent: Int
    let user: Int
    let state: String
    let load: Double
    let memory: Int64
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

/**
 * Collects dead, greedy and orphaned processes.
 *
 * - selects zombies by the process state
 * - selects greedy processes by processor load and memory
 * - selects processes of the user that lost their parent and do not belong to launchd
 * - joins orphaned processes with the same name
 */
func collectProcesses() -> Report {
    var report = Report()
    let all = readProcesses()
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
        tr("CPU \(Int(processes.map(\.load).reduce(0, +)))%, memory \(formatSize(memory(processes)))", "працэсар \(Int(processes.map(\.load).reduce(0, +))) %, памяць \(formatSize(memory(processes)))", "процессор \(Int(processes.map(\.load).reduce(0, +))) %, память \(formatSize(memory(processes)))")
    }
    let named = Dictionary(grouping: greedy) { (process: ProcessEntry) -> String in applicationName(process.path) ?? process.name }
    let busy = named.sorted { memory($0.value) > memory($1.value) }
    report.rows = busy.prefix(rowLimit).map { name, processes in
        let isLoading = processes.contains { $0.load >= greedyLoad }
        let isLarge = processes.contains { $0.memory >= greedyMemory }
        let value = isLoading && isLarge ? tr("heavy load, uses a lot of memory", "нагружае і займае памяць", "нагружает и занимает память") : isLoading ? tr("heavy load", "моцна нагружае", "сильно нагружает") : tr("uses a lot of memory", "займае шмат памяці", "занимает много памяти")
        return Row(title: name, detail: load(processes), value: value, warning: true)
    }
    let small = orphaned + dead
    if !small.isEmpty {
        let names = Set(small.map(\.name)).sorted().prefix(3).joined(separator: ", ")
        report.rows.append(Row(title: tr("Background processes of closed apps: \(small.count)", "Фонавыя працэсы закрытых праграм: \(small.count)", "Фоновые процессы закрытых программ: \(small.count)"), detail: "\(names), \(load(small))", value: tr("can be left alone", "можна не чапаць", "можно не трогать")))
    }
    let loudest = busy.filter { $0.value.contains { $0.load >= greedyLoad } }
        .max { $0.value.map(\.load).reduce(0, +) < $1.value.map(\.load).reduce(0, +) }
    report.verdict = busy.isEmpty
        ? tr("There is no heavy load right now.", "Зараз моцнай нагрузкі няма.", "Сейчас сильной нагрузки нет.")
        : tr("\(loudest.map { "\($0.key) loads the processor the most" } ?? "\(busy[0].key) uses the most memory"). If the Mac is slow, close the apps you do not need, but leave unfamiliar ones alone.", "\(loudest.map { "Найбольш працэсар нагружае \($0.key)" } ?? "Найбольш памяці займае \(busy[0].key)"). Калі Mac тармозіць, закрыйце лішняе, незнаёмае не чапайце.", "\(loudest.map { "Сильнее всего процессор нагружает \($0.key)" } ?? "Больше всего памяти занимает \(busy[0].key)"). Если Mac тормозит, закройте лишнее, незнакомое не трогайте.")
    return report
}
