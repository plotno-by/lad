/**
 * @see https://developer.apple.com/documentation/kernel/1502863-host_statistics64
 * @see https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum
 * @see https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled
 * @see https://developer.chrome.com/docs/extensions/reference/manifest
 */
import AppKit
import Foundation

/** Processor load, in percent of one core, from which a system service counts as busy. */
let busyLoad = 15.0

/** Reads an integer kernel parameter. */
func kernelValue(_ name: String) -> Int32 {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    sysctlbyname(name, &value, &size, nil, 0)
    return value
}

/** Collects the used memory, the swap and the memory pressure. */
func collectMemory() -> Report {
    var report = Report()
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let status = withUnsafeMutablePointer(to: &stats) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
        }
    }
    let total = Int64(ProcessInfo.processInfo.physicalMemory)
    if status == KERN_SUCCESS {
        let programs = Int64(stats.internal_page_count) - Int64(stats.purgeable_count)
        let pages = programs + Int64(stats.wire_count) + Int64(stats.compressor_page_count)
        let used = pages * Int64(getpagesize())
        report.rows.append(
            Row(title: tr("Used", "Занята", "Занято"), detail: tr("\(formatMemory(used)) of \(formatMemory(total))", "\(formatMemory(used)) з \(formatMemory(total))", "\(formatMemory(used)) из \(formatMemory(total))"), value: formatPercent(Int(used * 100 / total))))
    }
    var swap = xsw_usage()
    var size = MemoryLayout<xsw_usage>.size
    sysctlbyname("vm.swapusage", &swap, &size, nil, 0)
    report.rows.append(
        Row(
            title: tr("Swap file", "Файл падпампоўкі", "Файл подкачки"), detail: tr("What did not fit in memory and is kept on the disk. The larger it is, the slower the Mac", "Тое, што не змясцілася ў памяць і ляжыць на дыску. Чым ён большы, тым павольней працуе Mac", "То, что не поместилось в память и лежит на диске. Чем он больше, тем медленнее Mac"),
            value: formatMemory(Int64(swap.xsu_used)), warning: Int64(swap.xsu_used) > total / 4))
    let pressure = kernelValue("kern.memorystatus_vm_pressure_level")
    report.isBad = pressure >= 2
    if pressure >= 4 {
        report.verdict = tr("There is not enough memory, so the Mac is slow. Close the apps and tabs that you do not need.", "Памяці не хапае, таму Mac тармозіць. Закрыйце праграмы і ўкладкі, якія не патрэбныя.", "Памяти не хватает, поэтому Mac тормозит. Закройте программы и вкладки, которые не нужны.")
    } else {
        report.verdict = report.isBad ? tr("Memory is almost full. Close what you do not use.", "Памяць амаль скончылася. Закрыйце тое, чым не карыстаецеся.", "Память почти закончилась. Закройте то, чем не пользуетесь.") : Int64(swap.xsu_used) > total / 4
            ? tr("There is enough memory now, but some apps may open slower.", "Зараз памяці хапае, але частка праграм можа адкрывацца павольней.", "Сейчас памяти хватает, но часть программ может открываться медленнее.") : tr("There is enough memory, no need to close apps.", "Памяці хапае, закрываць праграмы не трэба.", "Памяти хватает, закрывать программы не нужно.")
    }
    return report
}

/** Formats a number of bytes of memory for display. */
func formatMemory(_ bytes: Int64) -> String {
    formatBytes(bytes, .memory)
}

/** Collects the thermal state and the low power mode. */
func collectHeat() -> Report {
    var report = Report()
    let heat: (String, Bool)
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: heat = (tr("normal", "звычайны", "обычный"), false)
    case .fair: heat = (tr("slightly above normal", "крыху вышэйшы за звычайны", "чуть выше обычного"), false)
    case .serious: heat = (tr("high", "моцны", "сильный"), true)
    case .critical: heat = (tr("too high", "занадта моцны", "слишком сильный"), true)
    @unknown default: heat = (tr("unknown", "невядома", "неизвестно"), false)
    }
    let saving = ProcessInfo.processInfo.isLowPowerModeEnabled
    report.rows = [
        Row(title: tr("Heat", "Нагрэў", "Нагрев"), value: heat.0, warning: heat.1),
        Row(title: tr("Low Power Mode", "Рэжым энергазберажэння", "Режим энергосбережения"), value: saving ? tr("on", "уключаны", "включён") : tr("off", "выключаны", "выключен"), warning: saving),
    ]
    report.isBad = heat.1 || saving
    if heat.1 {
        report.verdict = tr("The Mac is very hot and may slow down. Take it off the blanket and out of the sun, close heavy apps.", "Mac моцна нагрэўся і можа працаваць павольней. Прыбярыце яго з коўдры і сонца, закрыйце цяжкія праграмы.", "Mac сильно нагрелся и может работать медленнее. Уберите его с одеяла и солнца, закройте тяжёлые программы.")
    } else {
        report.verdict = saving ? tr("The Mac saves power and therefore works slower. You can turn this off in the settings: \(SettingsPage.battery.path).", "Mac беражэ зарад і таму працуе павольней. Гэта можна выключыць у наладах: \(SettingsPage.battery.path).", "Mac бережёт заряд и поэтому работает медленнее. Это можно выключить в Настройках: \(SettingsPage.battery.path).") : tr("The Mac is not overheated and does not limit its speed.", "Mac не перагрэты і не абмяжоўвае хуткасць.", "Mac не перегрет и не ограничивает скорость.")
    }
    return report
}

/**
 * Collects the background work of macOS.
 *
 * - adds up the processor load of the services of Spotlight and iCloud
 * - reads the state of Time Machine
 */
func collectBackground() -> Report {
    var report = Report()
    let all = readProcesses()
    let load: ([String]) -> Double = { names in
        all.filter { names.contains($0.name) }.map(\.load).reduce(0, +)
    }
    let services = [
        (tr("File search", "Пошук па файлах", "Поиск по файлам"), ["mds", "mds_stores", "mdworker", "mdworker_shared", "mdsync"]),
        ("iCloud", ["bird", "cloudd", "fileproviderd", "cloudphotod"]),
    ]
    for (title, names) in services {
        let value = load(names)
        report.rows.append(
            Row(title: title, detail: tr("load \(Int(value))%", "нагрузка \(Int(value)) %", "нагрузка \(Int(value)) %"), value: value >= busyLoad ? tr("may slow the Mac down", "можа запавольваць Mac", "может замедлять Mac") : tr("does not slow the Mac down", "не запавольвае Mac", "не замедляет Mac"), warning: value >= busyLoad))
    }
    let backup = run("/usr/bin/tmutil", ["status"], timeout: 10).output
    let hasDisk = run("/usr/bin/tmutil", ["destinationinfo"], timeout: 10).output.contains("ID")
    let isRunning = backup.contains("Running = 1")
    report.rows.insert(
        Row(
            title: tr("Time Machine backup", "Рэзервовая копія Time Machine", "Резервная копия Time Machine"), detail: hasDisk ? "" : tr("If the Mac breaks, you may lose your files. Connect an external disk and turn on the backup in the settings", "Калі Mac зламаецца, файлы можна страціць. Падключыце знешні дыск і ўключыце копію ў наладах", "Если Mac сломается, файлы можно потерять. Подключите внешний диск и включите копию в Настройках"),
            value: isRunning ? tr("in progress", "ствараецца", "создаётся") : hasDisk ? tr("set up", "наладжана", "настроена") : tr("not set up", "не наладжана", "не настроена"), warning: isRunning), at: 1)
    let isBusy = report.rows.contains(where: \.warning)
    report.state = isBusy ? .informing : nil
    report.verdict = isBusy
        ? tr("macOS is busy with its own work and may slow the Mac down. It usually passes by itself.", "macOS занятая сваёй працай і можа запавольваць Mac. Звычайна гэта праходзіць само.", "macOS занята своей работой и может замедлять Mac. Обычно это проходит само.") : tr("macOS is not doing anything heavy and does not slow the Mac down.", "macOS не занятая нічым цяжкім і Mac не запавольвае.", "macOS не занята ничем тяжёлым и Mac не замедляет.")
    return report
}

/** Finds the name of the application that contains a path. */
func applicationName(_ path: String) -> String? {
    path.components(separatedBy: "/").first { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) }
}

/** Script that reads the login items. */
let startupScript = "tell application \"System Events\" to get the name of every login item"

/**
 * Collects the programs that start together with the Mac.
 *
 * - reads the login items from System Events
 * - reads the property lists of the launch folders
 * - joins the services that start the same program
 */
func collectStartup() -> Report {
    var report = Report()
    let items = Access.startup.isDecided ? run("/usr/bin/osascript", ["-e", startupScript]) : nil
    if items == nil {
        report.access = .startup
    }
    if let items, items.status == 0 {
        let names = items.output.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        report.rows += names.filter { !$0.isEmpty }.sorted().map { Row(title: $0, detail: tr("opens with the Mac", "адкрываецца разам з Mac", "открывается вместе с Mac")) }
    } else if items != nil {
        report.notice = tr("Part of the list is hidden. Turn on System Events for \(appName) in the settings: \(SettingsPage.automation.path).\n", "Частка спіса схаваная. Уключыце System Events для \(appName) у наладах: \(SettingsPage.automation.path).\n", "Часть списка скрыта. Включите System Events для \(appName) в Настройках: \(SettingsPage.automation.path).\n")
    }
    var services: [String: Set<String>] = [:]
    let folders = [
        (home + "/Library/LaunchAgents", tr("background service of an app", "фонавая служба праграмы", "фоновая служба программы")), ("/Library/LaunchAgents", tr("background service of an app", "фонавая служба праграмы", "фоновая служба программы")),
        ("/Library/LaunchDaemons", tr("background service of an app", "фонавая служба праграмы", "фоновая служба программы")),
    ]
    for (folder, kind) in folders {
        for file in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] where file.hasSuffix(".plist") {
            let job = NSDictionary(contentsOfFile: folder + "/" + file)
            let program = job?["Program"] as? String ?? (job?["ProgramArguments"] as? [String])?.first ?? ""
            let title = applicationName(program) ?? String(file.dropLast(6))
            services[title, default: []].insert(kind)
        }
    }
    report.rows += services.sorted { $0.key.lowercased() < $1.key.lowercased() }.map {
        Row(title: $0.key, detail: $0.value.sorted().joined(separator: ", "))
    }
    report.verdict = report.rows.isEmpty
        ? report.notice == nil ? tr("Nothing starts with the Mac.", "Разам з Mac нічога не запускаецца.", "Вместе с Mac ничего не запускается.") : tr("Nothing found, but part of the list is hidden.", "Нічога не знайшлі, але частка спіса схаваная.", "Ничего не нашли, но часть списка скрыта.")
        : tr("Starts with the Mac: \(report.rows.count). Turn off only what you know and do not use: the rest may handle updates and the VPN.", "Разам з Mac запускаецца: \(report.rows.count). Адключайце толькі тое, што ведаеце і чым не карыстаецеся: астатняе можа адказваць за абнаўленні і VPN.", "Вместе с Mac запускается: \(report.rows.count). Отключайте только то, что знаете и чем не пользуетесь: остальное может отвечать за обновления и VPN.")
    report.notice = (report.notice ?? "") + tr("You can turn items off in the settings: \(SettingsPage.login.path). The rest is listed there too.", "Адключыць можна ў наладах: \(SettingsPage.login.path). Там жа відаць астатняе.", "Отключить можно в Настройках: \(SettingsPage.login.path). Там же видно остальное.")
    return report
}

/** Reads the display name of an extension from its folder. */
func extensionName(_ folder: URL) -> String? {
    guard let data = try? Data(contentsOf: folder.appendingPathComponent("manifest.json")),
        let manifest = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let name = manifest["name"] as? String
    else {
        return nil
    }
    guard name.hasPrefix("__MSG_"), let locale = manifest["default_locale"] as? String else {
        return name
    }
    let key = name.dropFirst(6).dropLast(2).lowercased()
    let path = folder.appendingPathComponent("_locales/\(locale)/messages.json")
    let messages = (try? Data(contentsOf: path)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
    let entry = messages?.first { $0.key.lowercased() == key }?.value as? [String: Any]
    return entry?["message"] as? String ?? name
}

/** Collects the installed extensions of Chrome and Safari. */
func collectExtensions() -> Report {
    var report = Report()
    let files = FileManager.default
    let root = URL(fileURLWithPath: home + "/Library/Application Support/Google/Chrome")
    var total = 0
    if files.fileExists(atPath: root.path) {
        if let profiles = try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
            var names = Set<String>()
            for profile in profiles {
                let folder = profile.appendingPathComponent("Extensions")
                for item in (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                    let versions = try? files.contentsOfDirectory(at: item, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
                    if let name = versions?.compactMap(extensionName).first {
                        names.insert(name)
                    }
                }
            }
            total += names.count
            report.rows += names.sorted().map { Row(title: $0, value: "Chrome") }
        } else {
            report.notice = tr("Chrome extensions ", "Пашырэнні Chrome ", "Расширения Chrome ") + accessNotice
        }
    }
    var safari = Set<String>()
    for kind in ["com.apple.Safari.web-extension", "com.apple.Safari.extension"] {
        for line in run("/usr/bin/pluginkit", ["-mAv", "-p", kind], timeout: 15).output.split(separator: "\n") {
            if let path = line.split(separator: "\t").last, let name = applicationName(String(path)) {
                safari.insert(name)
            }
        }
    }
    total += safari.count
    report.rows += safari.sorted().map { Row(title: $0, value: "Safari") }
    if total > 0 {
        report.verdict = tr("\(plural(total, "extension is", "extensions are")) installed. Many can see the pages you open. If you do not remember why you have one, turn it off first, and remove it if nothing breaks.", "Усталявана \(count(total, "пашырэнне", "пашырэнні", "пашырэнняў")). Многія бачаць старонкі, якія вы адкрываеце. Не памятаеце, навошта пашырэнне: спачатку адключыце яго, і калі нічога не зламалася, выдаліце.", "Установлено \(count(total, "расширение", "расширения", "расширений")). Многие видят страницы, которые вы открываете. Не помните, зачем расширение: сначала отключите его, и если ничего не сломалось, удалите.")
    } else {
        report.verdict = report.notice == nil ? tr("There are no extensions in Chrome and Safari.", "У Chrome і Safari пашырэнняў няма.", "В Chrome и Safari расширений нет.") : tr("There are no Safari extensions.", "Пашырэнняў Safari няма.", "Расширений Safari нет.")
    }
    return report
}
