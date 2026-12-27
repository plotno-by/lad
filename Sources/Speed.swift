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

/** Text for a load that macOS itself creates. */
var passingNote: String {
    tr("It usually passes by itself.", "Звычайна гэта праходзіць само.", "Обычно это проходит само.")
}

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
            title: tr("Swap file", "Файл падпампоўкі", "Файл подкачки"),
            value: formatMemory(Int64(swap.xsu_used)), warning: Int64(swap.xsu_used) > total / 4))
    let pressure = kernelValue("kern.memorystatus_vm_pressure_level")
    report.isBad = pressure >= 2
    if pressure >= 4 {
        report.verdict = tr("Not enough", "Не хапае", "Не хватает")
        report.tip = tr("This slows the Mac down. Close the apps and tabs you do not need.", "Праз гэта Mac тармозіць. Закрыйце непатрэбныя праграмы і ўкладкі.", "Из-за этого Mac тормозит. Закройте ненужные программы и вкладки.")
    } else if report.isBad {
        report.verdict = tr("Almost full", "Амаль скончылася", "Почти закончилась")
        report.tip = tr("Close what you do not need.", "Закрыйце лішняе.", "Закройте лишнее.")
    } else if Int64(swap.xsu_used) > total / 4 {
        report.verdict = tr("Enough for now", "Пакуль хапае", "Пока хватает")
        report.note = tr("Some apps may open slower.", "Частка праграм можа адкрывацца павольней.", "Часть программ может открываться медленнее.")
        report.state = .limited
    } else {
        report.verdict = tr("Enough", "Хапае", "Хватает")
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
    case .nominal: heat = (tr("Normal", "Звычайны", "Обычный"), false)
    case .fair: heat = (tr("Slightly above normal", "Крыху вышэйшы за звычайны", "Чуть выше обычного"), false)
    case .serious: heat = (tr("High", "Моцны", "Сильный"), true)
    case .critical: heat = (tr("Too high", "Занадта моцны", "Слишком сильный"), true)
    @unknown default: heat = (tr("Unknown", "Невядома", "Неизвестно"), false)
    }
    let saving = ProcessInfo.processInfo.isLowPowerModeEnabled
    report.rows = [
        Row(title: tr("Heat", "Нагрэў", "Нагрев"), value: heat.0, warning: heat.1),
        Row(title: tr("Low Power Mode", "Рэжым энергазберажэння", "Режим энергосбережения"), value: saving ? tr("On", "Уключаны", "Включён") : tr("Off", "Выключаны", "Выключен"), warning: saving),
    ]
    report.isBad = heat.1
    if heat.1 {
        report.verdict = tr("Very hot", "Моцна нагрэўся", "Сильно нагрелся")
        report.tip = tr("The Mac may slow down. Take it out of the sun and close heavy apps.", "Mac можа тармазіць. Прыбярыце яго з сонца, закрыйце цяжкія праграмы.", "Mac может тормозить. Уберите его с солнца, закройте тяжёлые программы.")
    } else if saving {
        report.verdict = tr("Works slower to save power", "Беражэ зарад, працуе павольней", "Бережёт заряд, работает медленнее")
        report.tip = tr("You can turn this off in the settings: \(SettingsPage.battery.path).", "Гэта можна выключыць у наладах: \(SettingsPage.battery.path).", "Это можно выключить в настройках: \(SettingsPage.battery.path).")
        report.state = .advising
    } else {
        report.verdict = tr("Normal", "У норме", "В норме")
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
        report.rows.append(Row(title: title, value: tr("Load \(Int(value))%", "Нагрузка \(Int(value)) %", "Нагрузка \(Int(value)) %"), warning: value >= busyLoad))
    }
    let backup = run("/usr/bin/tmutil", ["status"], timeout: 10).output
    let hasDisk = run("/usr/bin/tmutil", ["destinationinfo"], timeout: 10).output.contains("ID")
    let isRunning = backup.contains("Running = 1")
    report.rows.insert(
        Row(
            title: tr("Time Machine backup", "Рэзервовая копія Time Machine", "Резервная копия Time Machine"),
            value: isRunning ? tr("In progress", "Ствараецца", "Создаётся") : hasDisk ? tr("Set up", "Наладжана", "Настроена") : tr("Not set up", "Не наладжана", "Не настроена"), warning: isRunning), at: 1)
    let isBusy = report.rows.contains(where: \.warning)
    report.state = isBusy ? .limited : nil
    report.verdict = isBusy ? tr("May slow the Mac down", "Можа запавольваць Mac", "Может замедлять Mac") : tr("No heavy load", "Не нагружае", "Не нагружает")
    report.note = isBusy ? passingNote : nil
    report.tip = hasDisk ? nil : tr("There is no backup, so you may lose your files. Connect an external disk and turn on Time Machine in the settings.", "Рэзервовай копіі няма, файлы можна страціць. Падключыце знешні дыск і ўключыце Time Machine у наладах.", "Резервной копии нет, файлы можно потерять. Подключите внешний диск и включите Time Machine в настройках.")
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
        report.rows += names.filter { !$0.isEmpty }.sorted().map { Row(title: $0) }
    } else if items != nil {
        report.notice = tr("Part of the list is hidden. Turn on System Events for \(appName) in the settings: \(SettingsPage.automation.path).\n", "Частка спіса схаваная. Уключыце System Events для \(appName) у наладах: \(SettingsPage.automation.path).\n", "Часть списка скрыта. Включите System Events для \(appName) в настройках: \(SettingsPage.automation.path).\n")
    }
    var services = Set<String>()
    for folder in [home + "/Library/LaunchAgents", "/Library/LaunchAgents", "/Library/LaunchDaemons"] {
        for file in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] where file.hasSuffix(".plist") {
            let job = NSDictionary(contentsOfFile: folder + "/" + file)
            let program = job?["Program"] as? String ?? (job?["ProgramArguments"] as? [String])?.first ?? ""
            services.insert(applicationName(program) ?? String(file.dropLast(6)))
        }
    }
    report.rows += services.sorted { $0.lowercased() < $1.lowercased() }.map { Row(title: $0) }
    if report.rows.isEmpty {
        report.verdict = report.notice == nil && report.access == nil ? tr("Nothing", "Нічога", "Ничего") : tr("Nothing found", "Нічога не знайшлі", "Ничего не нашли")
        report.state = .empty
    } else {
        report.verdict = tr(plural(report.rows.count, "app", "apps"), count(report.rows.count, "праграма", "праграмы", "праграм"), count(report.rows.count, "программа", "программы", "программ"))
        report.tip = tr("Some apps may not work without their services. Turn off only what you know.", "Без некаторых служб праграмы могуць не працаваць. Адключайце толькі тое, што ведаеце.", "Без некоторых служб программы могут не работать. Отключайте только то, что знаете.")
    }
    report.notice = (report.notice ?? "") + tr("See the full list and turn items off in the settings.", "Паглядзець увесь спіс і адключыць лішняе можна ў наладах.", "Посмотреть весь список и отключить лишнее можно в настройках.")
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
            report.notice = tr("To see Chrome extensions, full disk access is needed.", "Каб убачыць пашырэнні Chrome, патрэбны поўны доступ да дыска.", "Чтобы увидеть расширения Chrome, нужен полный доступ к диску.")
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
        report.verdict = tr(plural(total, "extension", "extensions"), count(total, "пашырэнне", "пашырэнні", "пашырэнняў"), count(total, "расширение", "расширения", "расширений"))
    } else {
        report.verdict = report.notice == nil ? nothing : tr("None in Safari", "У Safari няма", "В Safari нет")
    }
    return report
}
