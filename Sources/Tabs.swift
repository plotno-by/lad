/**
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/session_service_commands.cc
 * @see https://chromium.googlesource.com/chromium/src/+/main/components/sessions/core/command_storage_backend.cc
 * @see https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/
 */
import AppKit

/** Tab from a session file of Chrome. */
struct SessionTab {
    /** Identifier that the scripts of Chrome use too. */
    let key: Int32
    /** Time when the tab was last shown. */
    let active: Date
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
}

/**
 * Reads the open tabs from a session file of Chrome.
 *
 * - checks the signature and the version of the file
 * - replays the commands for activity and closing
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
                    tabs[tab] = SessionTab(key: tab, active: Date(timeIntervalSince1970: Double(time) / 1e6 - 11_644_473_600))
                }
            }
        default:
            break
        }
    }
    return Array(tabs.values)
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
    /** Tells that its window shows this tab. */
    let isShown: Bool
    /** Tells that the tab stands in an incognito window of Chrome. Safari does not tell this about its windows. */
    let isPrivate: Bool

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
 * Reads the open tabs of a running browser, or returns nil without a permission.
 *
 * - Safari calls the title of a tab its name and has a place instead of an identifier
 * - asks for all tabs in one request and then joins them by windows
 * - names a tab without a title by its address
 * - asks Chrome which windows are incognito
 * - asks for the shown tabs separately, because a window without tabs fails the whole request
 */
func openTabs(_ browser: String, timeout: TimeInterval = 60) -> [OpenTab]? {
    let isSafari = browser == "Safari"
    let script = """
        tell application "\(browser)" to set {owners, found} to {id of every window, {URL, \(isSafari ? "name" : "title"), \(isSafari ? "index" : "id")} of every tab of every window}
        set shown to {}
        set modes to {}
        tell application "\(browser)"
          repeat with owner in owners
            try
              set end of shown to \(isSafari ? "index of current tab of window id owner" : "active tab index of (first window whose id is owner)")
            on error
              set end of shown to 0
            end try
            set end of modes to \(isSafari ? "\"\"" : "mode of (first window whose id is owner)")
          end repeat
        end tell
        set AppleScript's text item delimiters to character id 31
        set answer to {}
        repeat with place from 1 to count of owners
          set texts to {item place of owners as text, item place of item 1 of found as text, item place of item 2 of found as text, item place of item 3 of found as text, item place of shown as text, item place of modes as text}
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
        guard lists.count == 6, lists[1].count == lists[2].count, lists[1].count == lists[3].count else {
            return nil
        }
        for (place, key) in lists[3].enumerated() where !key.isEmpty && key != "missing value" {
            let address = lists[1][place]
            let name = lists[2][place].split(whereSeparator: \.isNewline).joined(separator: " ")
            let target = TabTarget(browser: browser, window: lists[0][0], key: key, address: address)
            tabs.append(OpenTab(title: name.isEmpty || name == "missing value" ? address : name, target: target, isShown: String(place + 1) == lists[4][0], isPrivate: lists[5][0] == "incognito"))
        }
    }
    return tabs
}

/** Makes the lines of the tabs with the time when each of them was last shown. */
private func tabRows(_ open: [OpenTab], dates: [Date?]) -> [Row] {
    zip(open, dates).map { tab, date in
        Row(title: tab.title, value: tab.isShown ? tr("Now", "Зараз", "Сейчас") : date.map { formatView($0) } ?? "", personal: true, source: tab.site, tab: tab.target, isShown: tab.isShown, isPrivate: tab.isPrivate)
    }
}

/** Counts the tabs that nobody opened for a long time. */
private func forgottenCount(_ open: [OpenTab], dates: [Date?]) -> Int {
    zip(open, dates).filter { tab, date in !tab.isShown && date.map { Date().timeIntervalSince($0) > idleTabAge } == true }.count
}

/** Returns the phrase with a number of tabs. */
private func tabsPhrase(_ number: Int) -> String {
    tr(plural(number, "tab", "tabs"), count(number, "укладка", "укладкі", "укладак"), count(number, "вкладка", "вкладки", "вкладок"))
}

/** Makes the row of a running browser from its tabs, or the row that asks for access without them. */
private func browserRow(_ title: String, app: NSRunningApplication, access: Access, tabs: [Row]?) -> Row {
    let isAllowed = access.isDecided
    return Row(
        title: title, detail: tabs.map { tabsPhrase($0.count) } ?? tr("No access to tabs", "Няма доступу да ўкладак", "Нет доступа к вкладкам"), value: browserMemory(app).map(formatMemory) ?? "",
        children: tabs ?? [], isCard: true, app: app.bundleURL?.path, access: isAllowed ? nil : access)
}

/** Collects the open tabs of the browsers with the memory of each browser and marks those that nobody opened for a long time. */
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
        let dates = open.map { chromeDates($0, app: app) } ?? []
        forgotten += forgottenCount(open ?? [], dates: dates)
        let tabs = open.map { tabRows($0, dates: dates) }
        report.rows.append(browserRow("Chrome", app: app, access: .chrome, tabs: tabs))
    }
    if let app = running.first(where: { $0.bundleIdentifier == "com.apple.Safari" }) {
        let isAllowed = Access.safari.isDecided
        let open = isAllowed ? openTabs("Safari") : nil
        total += open?.count ?? 0
        isHidden = isHidden || isAllowed && open == nil
        let dates = open.map(safariDates) ?? []
        forgotten += forgottenCount(open ?? [], dates: dates)
        let tabs = open.map { tabRows($0, dates: dates) }
        report.rows.append(browserRow("Safari", app: app, access: .safari, tabs: tabs))
    }
    if !report.rows.isEmpty, report.rows.allSatisfy({ $0.access != nil }) {
        report.access = report.rows[0].access
        report.rows = []
    }
    if total > 0, !hasFullAccess() {
        report.access = .disk
    }
    if report.rows.isEmpty, report.access != nil {
        report.verdict = noAccess
        report.state = .unchecked
    } else if report.rows.isEmpty {
        report.verdict = tr("Chrome and Safari are closed", "Chrome і Safari закрытыя", "Chrome и Safari закрыты")
    } else if forgotten > 0 {
        report.verdict = tr("\(forgotten) not opened for a long time", "\(forgotten) даўно не адкрывалі", "\(forgotten) давно не открывали")
        report.state = .advising
    } else if total == 0, isHidden {
        report.verdict = noAccess
        report.state = .unchecked
    } else {
        report.verdict = tabsPhrase(total)
    }
    // The tabs of a browser without the permission are unknown, so nothing is counted instead of a false zero.
    report.count = total == 0 && (isHidden || report.access != nil) ? nil : total
    if isHidden {
        notices.append(tr("To see these tabs, allow access in the settings: \(SettingsPage.automation.path).", "Каб убачыць гэтыя ўкладкі, дазвольце доступ у наладах: \(SettingsPage.automation.path).", "Чтобы увидеть эти вкладки, разрешите доступ в настройках: \(SettingsPage.automation.path)."))
    }
    report.notice = notices.isEmpty ? nil : notices.joined(separator: "\n")
    return report
}
