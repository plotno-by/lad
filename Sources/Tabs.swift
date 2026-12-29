/**
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/session_service_commands.cc
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/command_storage_backend.cc
 * @see https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/
 */
import AppKit

/** Tab from a session file of Chrome. */
struct SessionTab {
    var title = ""
    var address = ""
    var active: Date?
    var selected = -1
    var titles: [Int: String] = [:]
    var addresses: [Int: String] = [:]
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
            tabs[tab, default: SessionTab()].addresses[Int(index)] = String(decoding: url, as: UTF8.self)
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
        let current = tab.titles[tab.selected] == nil ? tab.titles.keys.max() ?? 0 : tab.selected
        tab.title = tab.titles[current] ?? ""
        tab.address = tab.addresses[current] ?? ""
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

/** Tab that is open in a browser now. */
struct OpenTab {
    let title: String
    let target: TabTarget

    var address: String { target.address }

    /** Site of the address without the prefix, or the kind of an address without a site. */
    var site: String {
        guard let url = URLComponents(string: address), let scheme = url.scheme else {
            return ""
        }
        guard let host = url.host, !host.isEmpty else {
            return scheme
        }
        let name = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return name + (url.port.map { ":\($0)" } ?? "")
    }
}

/**
 * Reads the processes of the open tabs of Safari in their order, or returns nil when Safari does not tell them.
 *
 * - Safari hides this property from its dictionary, so a separate script asks for it and may fail
 */
private func safariProcesses() -> [pid_t?]? {
    let script = """
        tell application "Safari" to set found to pid of every tab of every window
        set AppleScript's text item delimiters to linefeed
        return found as text
        """
    let result = run("/usr/bin/osascript", ["-e", script], timeout: 60)
    guard result.status == 0 else {
        return nil
    }
    return result.output.trimmingCharacters(in: .newlines).components(separatedBy: "\n").map { pid_t($0).flatMap { $0 > 0 ? $0 : nil } }
}

/**
 * Reads the open tabs of a running browser, or returns nil without a permission.
 *
 * - Safari calls the title of a tab its name and has a place instead of an identifier
 * - asks for all tabs in one request and then joins them by windows
 * - names a tab without a title by its address
 */
func openTabs(_ browser: String, timeout: TimeInterval = 60) -> [OpenTab]? {
    let isSafari = browser == "Safari"
    let script = """
        tell application "\(browser)" to set {owners, found} to {id of every window, {URL, \(isSafari ? "name" : "title"), \(isSafari ? "index" : "id")} of every tab of every window}
        set AppleScript's text item delimiters to character id 31
        set answer to {}
        repeat with place from 1 to count of owners
          set texts to {item place of owners as text, item place of item 1 of found as text, item place of item 2 of found as text, item place of item 3 of found as text}
          set AppleScript's text item delimiters to character id 30
          set end of answer to texts as text
          set AppleScript's text item delimiters to character id 31
        end repeat
        set AppleScript's text item delimiters to character id 29
        return answer as text
        """
    let result = run("/usr/bin/osascript", ["-e", script], timeout: timeout)
    guard result.status == 0 else {
        return nil
    }
    var tabs: [OpenTab] = []
    for window in result.output.trimmingCharacters(in: .newlines).components(separatedBy: "\u{1D}") where !window.isEmpty {
        let lists = window.components(separatedBy: "\u{1E}").map { $0.components(separatedBy: "\u{1F}") }
        guard lists.count == 4, lists[1].count == lists[2].count, lists[1].count == lists[3].count else {
            return nil
        }
        for (place, key) in lists[3].enumerated() where !key.isEmpty && key != "missing value" {
            let address = lists[1][place]
            let name = lists[2][place].split(whereSeparator: \.isNewline).joined(separator: " ")
            let target = TabTarget(browser: browser, window: lists[0][0], key: key, address: address)
            tabs.append(OpenTab(title: name.isEmpty || name == "missing value" ? address : name, target: target))
        }
    }
    return tabs
}

/**
 * Returns the last use of each open tab, nil when it is unknown.
 *
 * - a session file also keeps the tabs of closed profiles and windows, so only the open addresses count
 * - starts with the tabs used last
 */
func lastUses(_ open: [OpenTab], in saved: [SessionTab]) -> [Date?] {
    var left = Dictionary(grouping: saved, by: \.address).mapValues { $0.map(\.active).sorted { ($0 ?? .distantPast) > ($1 ?? .distantPast) } }
    return open.map { tab in
        guard let first = left[tab.address]?.first else {
            return nil
        }
        left[tab.address]?.removeFirst()
        return first
    }
}

/** Returns the phrase with a number of tabs. */
private func tabsPhrase(_ number: Int) -> String {
    tr(plural(number, "tab", "tabs"), count(number, "укладка", "укладкі", "укладак"), count(number, "вкладка", "вкладки", "вкладок"))
}

/** Makes the row of a running browser from its tabs, or the row that asks for access without them. */
private func browserRow(_ title: String, app: NSRunningApplication, access: Access, tabs: [Row]?) -> Row {
    let isAllowed = access.isDecided
    let gap = "No access to tabs"
    return Row(
        title: title, detail: tabs.map { tabsPhrase($0.count) } ?? tr(gap, gap, gap), value: browserMemory(app).map(formatMemory) ?? "",
        children: tabs ?? [], isCard: true, app: app.bundleURL?.path, access: isAllowed ? nil : access)
}

/** Collects the open tabs of the browsers with their memory and marks those that nobody opened for a long time. */
func collectTabs() -> Report {
    var report = Report()
    var notices: [String] = []
    var total = 0
    var forgotten = 0
    var isHidden = false
    let running = NSWorkspace.shared.runningApplications
    if let app = running.first(where: { $0.bundleIdentifier == "com.google.Chrome" }) {
        let isAllowed = Access.chrome.isDecided
        let open = isAllowed ? openTabs("Google Chrome") : nil
        total += open?.count ?? 0
        isHidden = isAllowed && open == nil
        let files = sessionFiles()
        let parsed = files?.map { try? parseSession(Data(contentsOf: $0)) }
        if files == nil || files?.isEmpty == true {
            notices.append(tr("To find forgotten tabs, full disk access is needed.", "Каб знайсці забытыя ўкладкі, патрэбны поўны доступ да дыска.", "Чтобы найти забытые вкладки, нужен полный доступ к диску."))
        } else if parsed?.contains(where: { $0 == nil }) == true {
            notices.append(tr("Chrome does not show forgotten tabs.", "Забытыя ўкладкі Chrome не паказвае.", "Забытые вкладки Chrome не показывает."))
        }
        let excluded = excludedKeys()
        let tabs = open.map { open in
            zip(open, lastUses(open, in: (parsed ?? []).compactMap { $0 }.flatMap { $0 })).map { tab, active in
                guard let active, Date().timeIntervalSince(active) > idleTabAge else {
                    return Row(title: tab.title, personal: true, source: tab.site, tab: tab.target)
                }
                let key = "tab:" + tab.title
                forgotten += excluded.contains(key) ? 0 : 1
                return Row(title: tab.title, detail: tr("not opened for \(formatAge(active))", "не адкрывалі \(formatAge(active))", "не открывали \(formatAge(active))"), personal: true, keys: [key], source: tab.site, tab: tab.target)
            }
        }
        report.rows.append(browserRow("Chrome", app: app, access: .chrome, tabs: tabs))
    }
    if let app = running.first(where: { $0.bundleIdentifier == "com.apple.Safari" }) {
        let isAllowed = Access.safari.isDecided
        let open = isAllowed ? openTabs("Safari") : nil
        total += open?.count ?? 0
        isHidden = isHidden || isAllowed && open == nil
        let tabs = open.map { open in
            let processes = open.isEmpty ? nil : safariProcesses()
            let known = processes?.count == open.count ? processes! : open.map { _ in nil }
            return tabMemories(known).map { Row(title: open[$0.index].title, value: $0.memory?.text ?? "", personal: true, source: open[$0.index].site, tab: open[$0.index].target) }
        }
        report.rows.append(browserRow("Safari", app: app, access: .safari, tabs: tabs))
    }
    if !report.rows.isEmpty, report.rows.allSatisfy({ $0.access != nil }) {
        report.access = report.rows[0].access
        report.rows = []
    }
    if report.rows.isEmpty, report.access != nil {
        report.verdict = noAccess
        report.state = .unchecked
    } else if report.rows.isEmpty {
        report.verdict = tr("Chrome and Safari are closed", "Chrome і Safari закрытыя", "Chrome и Safari закрыты")
    } else if forgotten > 0 {
        report.verdict = tr("\(forgotten) not opened for a long time", "\(forgotten) даўно не адкрывалі", "\(forgotten) давно не открывали")
        report.tip = tr("Open tabs use memory. Close the ones you do not need.", "Адкрытыя ўкладкі займаюць памяць. Закрыйце непатрэбныя.", "Открытые вкладки занимают память. Закройте ненужные.")
        report.state = .advising
    } else if total == 0, isHidden {
        report.verdict = noAccess
        report.state = .unchecked
    } else {
        report.verdict = tabsPhrase(total)
    }
    if isHidden {
        notices.append(tr("To see these tabs, allow access in the settings: \(SettingsPage.automation.path).", "Дазвольце ў наладах: \(SettingsPage.automation.path).", "Разрешите в настройках: \(SettingsPage.automation.path)."))
    }
    report.notice = notices.isEmpty ? nil : notices.joined(separator: "\n")
    return report
}
