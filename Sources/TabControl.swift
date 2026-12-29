/**
 * @see https://github.com/andrewbakercloudscale/system-sentinel/blob/ceee7ae3d3dba30b6c561d051b4d5fc129039034/Sources/SystemSentinel/ChromeTabs.swift
 * @see https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/reference/ASLR_reference_forms.html
 */
import AppKit

/** Seconds between two looks at the open tabs while their list is on the screen. */
let tabInterval = 5.0

/** Seconds after which the list tells again how long ago the tabs were shown. */
private let dateInterval = 60.0

/** Tab of a browser that is open now. */
struct TabTarget: Equatable {
    /** Name of the browser for its scripts. */
    let browser: String
    /** Identifier of the window. */
    let window: String
    /** Identifier of the tab in Chrome, or the place of the tab in its window in Safari, which has no identifiers. */
    let key: String
    let address: String
}

/**
 * Closes one tab and tells whether it was closed.
 *
 * - finds the tab by its key and its address together, in one request to the browser, so a tab that has moved or shows another page stays
 * - in Safari takes a moved tab only when no other tab of the window has the same address
 */
private func closeTab(_ tab: TabTarget) -> Bool {
    let script: String
    if tab.browser == "Safari" {
        script = """
            on run argv
              set {windowKey, tabPlace, tabAddress} to {(item 1 of argv) as integer, (item 2 of argv) as integer, item 3 of argv}
              tell application "Safari"
                if tabAddress is "missing value" then
                  if URL of tab tabPlace of window id windowKey is not missing value then error "changed"
                  close tab tabPlace of window id windowKey
                else if (count of (every tab of window id windowKey whose index is tabPlace and URL is tabAddress)) is 1 then
                  close (first tab of window id windowKey whose index is tabPlace and URL is tabAddress)
                else if (count of (every tab of window id windowKey whose URL is tabAddress)) is 1 then
                  close (first tab of window id windowKey whose URL is tabAddress)
                else
                  error "changed"
                end if
              end tell
            end run
            """
    } else {
        script = """
            on run argv
              set {tabKey, tabAddress} to {item 1 of argv, item 2 of argv}
              tell application "\(tab.browser)"
                set windowKeys to id of every window
                repeat with place from 1 to count of windowKeys
                  tell (first window whose id is (item place of windowKeys))
                    if (count of (every tab whose id is tabKey and URL is tabAddress)) is 1 then
                      close (first tab whose id is tabKey and URL is tabAddress)
                      return
                    end if
                  end tell
                end repeat
              end tell
              error "changed"
            end run
            """
    }
    let values = tab.browser == "Safari" ? [tab.window, tab.key, tab.address] : [tab.key, tab.address]
    return run("/usr/bin/osascript", ["-e", script] + values, timeout: 60).status == 0
}

extension Model {
    /** Place of the section with the open tabs. */
    var tabSection: Int? {
        sections.firstIndex { $0.name.en == Access.safari.section }
    }

    /** Closes a tab in the background, takes its line out of the list at once and reads the tabs again. */
    func startClosing(_ tab: TabTarget) {
        guard !closing.contains(tab) else {
            return
        }
        closing.append(tab)
        DispatchQueue.global(qos: .userInitiated).async {
            let isClosed = closeTab(tab)
            DispatchQueue.main.async {
                self.closing.removeAll { $0 == tab }
                if isClosed {
                    self.removeLines { $0.tab == tab }
                }
                self.tabSection.map(self.reload)
            }
        }
    }

    /**
     * Compares the open tabs with the list.
     *
     * - works only while the list is on the screen and the browser may be asked
     * - collects the list again when a tab was opened, closed, moved, came to the front or shows another page, and once a minute for the times
     * - only renames the lines when nothing but the titles has changed
     */
    @objc func compareTabs() {
        guard let index = tabSection, opened.contains(index), let report = reports[index], !isComparingTabs, closing.isEmpty, NSApp.occlusionState.contains(.visible), NSApp.windows.contains(where: { $0.isVisible && !$0.isMiniaturized }) else {
            return
        }
        isComparingTabs = true
        let known = report.rows.filter { $0.access == nil }.map { ($0.title, $0.children.filter { $0.tab != nil }) }
        let isOld = checked[index].map { Date().timeIntervalSince($0) > dateInterval } ?? false
        DispatchQueue.global(qos: .utility).async {
            var titles: [(TabTarget, String)] = []
            var isChanged = isOld
            for (name, lines) in known {
                let isSafari = name == "Safari"
                guard (isSafari ? Access.safari : .chrome).isAvailable, let open = openTabs(isSafari ? "Safari" : "Google Chrome") else {
                    continue
                }
                titles += open.map { ($0.target, $0.title) }
                isChanged = isChanged || open.count != lines.count || !open.allSatisfy { tab in lines.contains { $0.tab == tab.target && $0.isShown == tab.isShown } }
            }
            DispatchQueue.main.async {
                self.isComparingTabs = false
                if isChanged {
                    self.reload(index)
                } else {
                    self.renameTabs(titles, in: index)
                }
            }
        }
    }

    /** Writes the new titles into the lines of the tabs. */
    private func renameTabs(_ titles: [(target: TabTarget, title: String)], in index: Int) {
        guard var report = reports[index] else {
            return
        }
        var isChanged = false
        for card in report.rows.indices {
            for line in report.rows[card].children.indices {
                let row = report.rows[card].children[line]
                if let title = titles.first(where: { $0.target == row.tab })?.title, title != row.title {
                    report.rows[card].children[line].title = title
                    isChanged = true
                }
            }
        }
        if isChanged {
            reports[index] = report
        }
    }
}
