/**
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/session_service_commands.cc
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/command_storage_backend.cc
 * @see https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/
 */
import AppKit

/** Tab from a session file of Chrome. */
struct SessionTab {
    var title = ""
    var active: Date?
    var selected = -1
    var titles: [Int: String] = [:]
}

/** Little-endian reader of a session file. */
struct ByteReader {
    let bytes: [UInt8]
    var offset = 0

    /** Reads an integer and moves forward, or returns nil at the end of the data. */
    mutating func read<T: FixedWidthInteger>(_ type: T.Type) -> T? {
        let size = MemoryLayout<T>.size
        guard offset + size <= bytes.count else {
            return nil
        }
        var value: T = 0
        for index in 0..<size {
            value |= T(truncatingIfNeeded: bytes[offset + index]) << (8 * index)
        }
        offset += size
        return value
    }

    /** Reads a block of bytes that is padded to four bytes. */
    mutating func readPadded(_ size: Int) -> [UInt8]? {
        guard size >= 0, size <= bytes.count - offset else {
            return nil
        }
        let block = Array(bytes[offset..<offset + size])
        offset += (size + 3) / 4 * 4
        return block
    }
}

/**
 * Reads the open tabs from a session file of Chrome.
 *
 * - checks the signature and the version of the file
 * - replays the commands for titles, selection, activity and closing
 * - returns nil for an encrypted or unknown file
 */
func parseSession(_ data: Data) -> [SessionTab]? {
    var reader = ByteReader(bytes: [UInt8](data))
    guard reader.read(Int32.self) == 0x5353_4E53, reader.read(Int32.self) == 3 else {
        return nil
    }
    var tabs: [Int32: SessionTab] = [:]
    var windows: [Int32: Int32] = [:]
    while let size = reader.read(UInt16.self), size > 0, reader.offset + Int(size) <= reader.bytes.count {
        let command = reader.bytes[reader.offset]
        var body = ByteReader(bytes: Array(reader.bytes[reader.offset + 1..<reader.offset + Int(size)]))
        reader.offset += Int(size)
        switch command {
        case 0:
            if let window = body.read(Int32.self), let tab = body.read(Int32.self) {
                windows[tab] = window
            }
        case 6:
            body.offset = 4
            guard let tab = body.read(Int32.self), let index = body.read(Int32.self),
                let urlSize = body.read(Int32.self), let url = body.readPadded(Int(urlSize)),
                let titleSize = body.read(Int32.self), titleSize >= 0, let title = body.readPadded(Int(titleSize) * 2)
            else {
                continue
            }
            let text = String(decoding: title, as: UTF8.self)
            let units = stride(from: 0, to: title.count - 1, by: 2).map { UInt16(title[$0]) | UInt16(title[$0 + 1]) << 8 }
            let name = text.isEmpty ? String(decoding: url, as: UTF8.self) : String(decoding: units, as: UTF16.self)
            tabs[tab, default: SessionTab()].titles[Int(index)] = name
        case 7:
            if let tab = body.read(Int32.self), let index = body.read(Int32.self) {
                tabs[tab, default: SessionTab()].selected = Int(index)
            }
        case 16:
            if let tab = body.read(Int32.self) {
                tabs[tab] = nil
            }
        case 17:
            if let window = body.read(Int32.self) {
                for (tab, owner) in windows where owner == window {
                    tabs[tab] = nil
                }
            }
        case 21:
            if let tab = body.read(Int32.self) {
                body.offset = 8
                if let time = body.read(Int64.self) {
                    tabs[tab, default: SessionTab()].active = Date(timeIntervalSince1970: Double(time) / 1e6 - 11_644_473_600)
                }
            }
        default:
            break
        }
    }
    return tabs.values.filter { !$0.titles.isEmpty }.map { tab in
        var tab = tab
        tab.title = tab.titles[tab.selected] ?? tab.titles.max { $0.key < $1.key }?.value ?? ""
        return tab
    }
}

/** Returns the newest session file of every Chrome profile, or nil when the folder cannot be read. */
func sessionFiles() -> [URL]? {
    let root = URL(fileURLWithPath: home + "/Library/Application Support/Google/Chrome")
    let files = FileManager.default
    guard let profiles = try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else {
        return nil
    }
    return profiles.compactMap { profile in
        (try? files.contentsOfDirectory(at: profile.appendingPathComponent("Sessions"), includingPropertiesForKeys: nil))?
            .filter { $0.lastPathComponent.hasPrefix("Session_") }
            .max { $0.lastPathComponent < $1.lastPathComponent }
    }
}

/** Counts the open tabs of a running browser, or returns nil without a permission. */
func countTabs(_ browser: String, timeout: TimeInterval = 60) -> Int? {
    let script = "tell application \"\(browser)\" to count tabs of every window"
    let result = run("/usr/bin/osascript", ["-e", script], timeout: timeout)
    guard result.status == 0 else {
        return nil
    }
    return result.output.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }.reduce(0, +)
}

/** Collects the browser tabs that nobody opened for a long time. */
func collectTabs() -> Report {
    var report = Report()
    var notices: [String] = []
    var total = 0
    var forgotten = 0
    var isHidden = false
    let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    if running.contains("com.google.Chrome") {
        let isAllowed = Access.chrome.isDecided
        let open = isAllowed ? countTabs("Google Chrome") : nil
        total += open ?? 0
        if !isAllowed {
            report.access = .chrome
        } else {
            report.rows.append(Row(title: "Chrome", value: open.map { tr(plural($0, "tab", "tabs"), count($0, "укладка", "укладкі", "укладак"), count($0, "вкладка", "вкладки", "вкладок")) } ?? tr("not visible", "не відаць", "не видно")))
            isHidden = isHidden || open == nil
        }
        let files = sessionFiles()
        let parsed = files?.map { try? parseSession(Data(contentsOf: $0)) }
        if files == nil || files?.isEmpty == true {
            notices.append(tr("Tabs you have not opened for a long time ", "Укладкі, якія даўно не адкрывалі, ", "Вкладки, которые давно не открывали, ") + accessNotice)
        } else if parsed?.contains(where: { $0 == nil }) == true {
            notices.append(tr("Chrome does not show which tabs you have not opened for a long time.", "Якія ўкладкі даўно не адкрывалі, Chrome не паказвае.", "Какие вкладки давно не открывали, Chrome не показывает."))
        }
        let idle = (parsed ?? []).compactMap { $0 }.flatMap { $0 }
            .filter { $0.active.map { Date().timeIntervalSince($0) > idleTabAge } ?? false }
            .sorted { $0.active! < $1.active! }
        report.rows += idle.map {
            Row(title: $0.title, detail: tr("Chrome, not opened for \(formatAge($0.active!))", "Chrome, не адкрывалі \(formatAge($0.active!))", "Chrome, не открывали \(formatAge($0.active!))"), personal: true, keys: ["tab:" + $0.title])
        }
        if parsed?.contains(where: { $0 != nil }) == true {
            let excluded = excludedKeys()
            forgotten = idle.filter { !excluded.contains("tab:" + $0.title) }.count
        }
    }
    if running.contains("com.apple.Safari") {
        let isAllowed = Access.safari.isDecided
        let open = isAllowed ? countTabs("Safari") : nil
        total += open ?? 0
        if isAllowed {
            isHidden = isHidden || open == nil
            report.rows.append(Row(title: "Safari", value: open.map { tr(plural($0, "tab", "tabs"), count($0, "укладка", "укладкі", "укладак"), count($0, "вкладка", "вкладки", "вкладок")) } ?? tr("not visible", "не відаць", "не видно")))
        } else {
            report.access = report.access ?? .safari
        }
    }
    if report.rows.isEmpty, let access = report.access {
        report.verdict = access.gap
        report.state = .unchecked
    } else if report.rows.isEmpty {
        report.verdict = tr("Chrome and Safari are closed.", "Chrome і Safari закрытыя.", "Chrome и Safari закрыты.")
    } else if forgotten > 0 {
        report.verdict = tr("You have not opened \(plural(forgotten, "tab", "tabs")) for a long time. Close the ones you do not need to free memory.", "\(count(forgotten, "укладку", "укладкі", "укладак")) вы даўно не адкрывалі. Закрыйце непатрэбныя, каб вызваліць памяць.", "\(count(forgotten, "вкладку", "вкладки", "вкладок")) вы давно не открывали. Закройте ненужные, чтобы освободить память.")
    } else if total > 0 {
        report.verdict = tr("\(plural(total, "tab is", "tabs are")) open. Each takes memory, you can close the ones you do not need.", "Адкрыта \(count(total, "укладка", "укладкі", "укладак")). Кожная займае памяць, непатрэбныя можна закрыць.", "\(total % 10 == 1 && total % 100 != 11 ? "Открыта" : "Открыто") \(count(total, "вкладка", "вкладки", "вкладок")). Каждая занимает память, ненужные можно закрыть.")
    } else if isHidden {
        report.verdict = tr("\(appName) cannot see the tabs. Allow it in the settings: \(SettingsPage.automation.path).", "\(appName) не бачыць укладкі. Дазвольце ў наладах: \(SettingsPage.automation.path).", "\(appName) не видит вкладки. Разрешите в Настройках: \(SettingsPage.automation.path).")
    }
    report.notice = notices.isEmpty ? nil : notices.joined(separator: "\n")
    return report
}
