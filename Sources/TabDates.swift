/**
 * @see https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/ui/sessions/session_service_browser_helper.cc#L193-L205
 * @see https://github.com/abrignoni/DLEAPP/blob/19bbd05496f1dc3aeb9fa282d62946b9dee64651/scripts/artifacts/safaribrowsing.py
 * @see https://www.sqlite.org/c3ref/open.html
 */
import AppKit
import SQLite3

/**
 * Reads when each open tab of Chrome was last shown, nil when it is unknown.
 *
 * - finds a tab by its identifier, which is the same in the session file and in the scripts until Chrome quits
 * - leaves out the files that this start of Chrome has not written, because their identifiers belong to other tabs
 */
func chromeDates(_ open: [OpenTab], app: NSRunningApplication) -> [Date?] {
    guard let start = startTime(app.processIdentifier) else {
        return open.map { _ in nil }
    }
    let files = (sessionFiles() ?? []).filter { file in
        let changed = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return changed.map { $0.timeIntervalSince1970 * 1_000_000 >= Double(start) } ?? false
    }
    var dates: [String: Date] = [:]
    for file in files {
        for tab in (try? Data(contentsOf: file)).flatMap(parseSession) ?? [] {
            dates[String(tab.key)] = tab.active
        }
    }
    return open.map { dates[$0.target.key] }
}

/** Tab from the database of Safari. */
private struct SafariTab {
    let address: String
    /** Place in the window, counted from zero. */
    let place: Int?
    let viewed: Date
}

/** Reads the tabs from the database of Safari without changing it, or returns nothing when the database is closed or unknown. */
private func safariTabs() -> [SafariTab] {
    var database: OpaquePointer?
    var query: OpaquePointer?
    defer {
        sqlite3_finalize(query)
        sqlite3_close(database)
    }
    let path = home + "/Library/Containers/com.apple.Safari/Data/Library/Safari/SafariTabs.db"
    guard sqlite3_open_v2(path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
        sqlite3_prepare_v2(database, "SELECT url, extra_attributes, local_attributes FROM bookmarks WHERE type = 0 AND url IS NOT NULL", -1, &query, nil) == SQLITE_OK
    else {
        return []
    }
    sqlite3_busy_timeout(database, 1000)
    func attributes(_ column: Int32) -> [String: Any] {
        guard let bytes = sqlite3_column_blob(query, column) else {
            return [:]
        }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(query, column)))
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any] ?? [:]
    }
    var tabs: [SafariTab] = []
    while sqlite3_step(query) == SQLITE_ROW {
        if let address = sqlite3_column_text(query, 0), let viewed = attributes(1)["DateLastViewed"] as? Date {
            tabs.append(SafariTab(address: String(cString: address), place: attributes(2)["TabIndex"] as? Int, viewed: viewed))
        }
    }
    return tabs
}

/**
 * Reads when each open tab of Safari was last shown, nil when it is unknown.
 *
 * - finds a tab by its address, and tells the tabs with the same address apart by their places
 * - gives no date when several tabs still fit
 */
func safariDates(_ open: [OpenTab]) -> [Date?] {
    let saved = Dictionary(grouping: safariTabs(), by: \.address)
    return open.map { tab in
        let found = saved[tab.address] ?? []
        let exact = found.count == 1 ? found : found.filter { $0.place.map { String($0 + 1) } == tab.target.key }
        return exact.count == 1 ? exact[0].viewed : nil
    }
}

/** Formats when a tab was last shown. */
func formatView(_ date: Date, now: Date = Date()) -> String {
    let minutes = max(1, Int(now.timeIntervalSince(date) / 60))
    let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date), to: Calendar.current.startOfDay(for: now)).day ?? 0
    if minutes < 60 {
        return tr("\(minutes) min ago", "\(minutes) хв. таму", "\(minutes) мин. назад")
    }
    if minutes < 24 * 60 {
        return tr("\(minutes / 60) h ago", "\(minutes / 60) гадз. таму", "\(minutes / 60) ч. назад")
    }
    return days == 1 ? tr("Yesterday", "Учора", "Вчера") : tr("\(days) days ago", count(days, "дзень", "дні", "дзён") + " таму", count(days, "день", "дня", "дней") + " назад")
}
