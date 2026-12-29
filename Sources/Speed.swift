/**
 * @see https://developer.apple.com/documentation/kernel/1502863-host_statistics64
 * @see https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum
 * @see https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled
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

/** Amounts of memory in bytes. */
struct MemoryUsage {
    /** Memory that the apps can get, with the cached files that macOS gives back on demand. */
    let free: Int64
    let total: Int64
    /** Size of the swap file. */
    let swap: Int64
}

/**
 * Reads the use of the memory.
 *
 * - counts the memory of the apps, of the system and of the compressor as used, as Activity Monitor does
 * - counts the rest as free
 */
func readMemory() -> MemoryUsage? {
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let status = withUnsafeMutablePointer(to: &stats) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
        }
    }
    guard status == KERN_SUCCESS else {
        return nil
    }
    let pages = Int64(stats.internal_page_count) - Int64(stats.purgeable_count) + Int64(stats.wire_count) + Int64(stats.compressor_page_count)
    let total = Int64(ProcessInfo.processInfo.physicalMemory)
    var swap = xsw_usage()
    var size = MemoryLayout<xsw_usage>.size
    sysctlbyname("vm.swapusage", &swap, &size, nil, 0)
    return MemoryUsage(free: max(0, total - pages * Int64(getpagesize())), total: total, swap: Int64(swap.xsu_used))
}

/** Formats a number of bytes of memory for display. */
func formatMemory(_ bytes: Int64) -> String {
    formatBytes(bytes, .memory)
}

/** Returns how macOS rates the temperature of the whole Mac, because it gives no degrees, and tells whether it is too high. */
func heat() -> (state: String, isBad: Bool) {
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: (tr("Normal", "Звычайны", "Обычный"), false)
    case .fair: (tr("Slightly above normal", "Крыху вышэйшы за звычайны", "Чуть выше обычного"), false)
    case .serious: (tr("High", "Моцны", "Сильный"), true)
    case .critical: (tr("Too high", "Занадта моцны", "Слишком сильный"), true)
    @unknown default: (tr("Unknown", "Невядома", "Неизвестно"), false)
    }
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
