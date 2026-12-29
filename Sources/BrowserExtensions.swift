/**
 * @see https://github.com/AlexTkDev/MacOSCleaner/blob/05a6131d1b7007b88820e6deac017b1bf57601a7/MacOSCleaner/Features/Privacy/BrowserExtensionScanner.swift
 * @see https://github.com/iliyami/MacSai/blob/8f6b2852b094580e96ccc7394e0117bcc2667cc9/Sources/MacCleanKit/BrowserExtensions.swift
 * @see https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/extensions/common/mojom/manifest.mojom
 * @see https://developer.chrome.com/docs/extensions/reference/manifest
 */
import AppKit

/** Seconds that the user gets to answer the request of macOS to control the browser. */
private let permissionTimeout = 600.0

/** Origins of the extensions that are a part of the browser or that an organization has installed. The browser returns them. */
private let fixedLocations: Set<Int> = [5, 7, 9, 10]

/** Browser on Chromium whose extensions the app can show. */
struct ChromiumBrowser: Equatable {
    let name: String
    /** Name of the browser in the settings of macOS. */
    let fullName: String
    let identifier: String
    /** Folder with the profiles. */
    let folder: String
    /** Start of the addresses of its own pages. */
    var scheme = "chrome"
    /** Application of the browser, nil when it is not on the Mac. */
    var app: URL?
    /** Arguments of every launch, before the profile. */
    var arguments: [String] = []

    /** Browsers that keep their profiles in the same way and open the page of an extension. */
    static func all() -> [ChromiumBrowser] {
        let support = home + "/Library/Application Support/"
        return [
            ChromiumBrowser(name: "Chrome", fullName: "Google Chrome", identifier: "com.google.Chrome", folder: support + "Google/Chrome"),
            ChromiumBrowser(name: "Edge", fullName: "Microsoft Edge", identifier: "com.microsoft.edgemac", folder: support + "Microsoft Edge", scheme: "edge"),
            ChromiumBrowser(name: "Brave", fullName: "Brave Browser", identifier: "com.brave.Browser", folder: support + "BraveSoftware/Brave-Browser"),
        ].map { browser in
            var browser = browser
            browser.app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.identifier)
            return browser
        }
    }
}

/** Extension in one profile of a browser on Chromium. */
struct ChromiumExtension: Equatable {
    let browser: ChromiumBrowser
    /** Folder of the profile. */
    let profile: String
    let identifier: String
    let name: String
    /** Tells that the user cannot remove the extension. */
    let isFixed: Bool

    var folder: String {
        "\(browser.folder)/\(profile)/Extensions/\(identifier)"
    }
}

/** Reads a file with an object in JSON. */
private func readObject(_ path: String) -> [String: Any]? {
    (try? Data(contentsOf: URL(fileURLWithPath: path))).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
}

/** Reads the display name of an extension from its folder. */
private func extensionName(_ folder: URL) -> String? {
    guard let manifest = readObject(folder.path + "/manifest.json"), let name = manifest["name"] as? String else {
        return nil
    }
    guard name.hasPrefix("__MSG_"), let locale = manifest["default_locale"] as? String else {
        return name
    }
    let key = name.dropFirst(6).dropLast(2).lowercased()
    let entry = readObject(folder.path + "/_locales/\(locale)/messages.json")?.first { $0.key.lowercased() == key }?.value as? [String: Any]
    return entry?["message"] as? String ?? name
}

/** Reads where the extensions of a profile come from. */
private func extensionLocations(_ profile: String) -> [String: Int] {
    var locations: [String: Int] = [:]
    for file in ["Preferences", "Secure Preferences"] {
        let settings = (readObject("\(profile)/\(file)")?["extensions"] as? [String: Any])?["settings"] as? [String: Any]
        for (identifier, value) in settings ?? [:] {
            if let location = (value as? [String: Any])?["location"] as? Int {
                locations[identifier] = location
            }
        }
    }
    return locations
}

/** Reads the installed extensions of every profile, or returns nil when the folder of the browser cannot be read. */
func readExtensions(_ browser: ChromiumBrowser) -> [ChromiumExtension]? {
    let files = FileManager.default
    guard let profiles = try? files.contentsOfDirectory(atPath: browser.folder) else {
        return nil
    }
    return profiles.flatMap { profile -> [ChromiumExtension] in
        let root = URL(fileURLWithPath: "\(browser.folder)/\(profile)/Extensions")
        guard let folders = try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil), !folders.isEmpty else {
            return []
        }
        let locations = extensionLocations("\(browser.folder)/\(profile)")
        return folders.compactMap { folder in
            let versions = try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            let identifier = folder.lastPathComponent
            return versions?.compactMap(extensionName).first.map {
                ChromiumExtension(browser: browser, profile: profile, identifier: identifier, name: $0, isFixed: locations[identifier].map(fixedLocations.contains) ?? false)
            }
        }
    }
}

/** Makes one row for each extension of a browser, with a removal for the profiles where the user can remove it. */
private func extensionRows(_ browser: ChromiumBrowser, _ found: [ChromiumExtension]) -> [Row] {
    Dictionary(grouping: found, by: \.identifier).values.map { copies in
        let copies = copies.sorted { $0.profile < $1.profile }
        let name = copies[0].name
        let removable = browser.app == nil ? [] : copies.filter { !$0.isFixed }
        return Row(title: name, source: browser.name, removal: removable.isEmpty ? nil : Removal(kind: .chromium(removable), title: name, size: "", paths: removable.map(\.folder)))
    }.sorted { $0.title < $1.title }
}

/** Finds the applications with extensions of Safari. */
private func safariApps() -> [String] {
    var apps = Set<String>()
    for kind in ["com.apple.Safari.web-extension", "com.apple.Safari.extension"] {
        for line in run("/usr/bin/pluginkit", ["-mAv", "-p", kind], timeout: 15).output.split(separator: "\n") {
            if let path = line.split(separator: "\t").last, let end = path.range(of: ".app/") {
                apps.insert(path[..<end.lowerBound] + ".app")
            }
        }
    }
    return apps.sorted { applicationName($0) ?? "" < applicationName($1) ?? "" }
}

/**
 * Collects the installed extensions of the browsers on Chromium and of Safari.
 *
 * - gives no removal to the extensions that the browser would return
 * - gives the extensions of Safari the removal of their whole application
 */
func collectExtensions() -> Report {
    var report = Report()
    var closed: [String] = []
    for browser in ChromiumBrowser.all() where FileManager.default.fileExists(atPath: browser.folder) {
        if let found = readExtensions(browser) {
            report.rows += extensionRows(browser, found)
        } else {
            closed.append(browser.name)
        }
    }
    if !closed.isEmpty {
        let names = closed.joined(separator: ", ")
        report.notice = tr("To see \(names) extensions, full disk access is needed.", "Каб убачыць пашырэнні \(names), патрэбны поўны доступ да дыска.", "Чтобы увидеть расширения \(names), нужен полный доступ к диску.")
    }
    report.rows += safariApps().map { path in
        let url = URL(fileURLWithPath: path)
        let title = applicationName(path) ?? path
        return Row(title: title, source: "Safari", removal: isProtected(url) || isOwnApp(url) ? nil : Removal(kind: .safari, title: title, size: "", paths: [path]))
    }
    let total = report.rows.count
    report.count = total == 0 && report.notice != nil ? nil : total
    if total > 0 {
        report.verdict = tr(plural(total, "extension", "extensions"), count(total, "пашырэнне", "пашырэнні", "пашырэнняў"), count(total, "расширение", "расширения", "расширений"))
    } else {
        report.verdict = report.notice == nil ? nothing : tr("None in Safari", "У Safari няма", "В Safari нет")
    }
    return report
}

/**
 * Script that shows a page in the window that has appeared after the start, given the numbers of the earlier windows and the address.
 *
 * - tries again when the browser answers with an error, because a new window has no tab at first
 * - ends when it has seen the page in the window twice, because the empty tab can load after the page
 */
private func pageScript(_ app: String) -> String {
    """
    on run argv
      set {earlier, page} to argv
      set {chosen, seen} to {missing value, 0}
      with timeout of \(Int(permissionTimeout)) seconds
        tell application "\(app)"
          repeat 60 times
            try
              if chosen is missing value then
                set present to id of every window
                repeat with key in present
                  if earlier does not contain ("," & key & ",") then
                    set chosen to contents of key
                    exit repeat
                  end if
                end repeat
              end if
              if chosen is not missing value then
                set found to first window whose id is chosen
                set address to URL of active tab of found
                if address contains "://extensions" then
                  set seen to seen + 1
                  if seen is 2 then
                    activate
                    return
                  end if
                else
                  set seen to 0
                  if address is missing value or address is "" or address is "about:blank" or address contains "://newtab" then
                    set URL of active tab of found to page
                  else
                    tell found to make new tab at end of tabs with properties {URL:page}
                  end if
                end if
              end if
            on error reason number code
              if code is -1743 then error reason number code
            end try
            delay 0.25
          end repeat
        end tell
      end timeout
      error "No window"
    end run
    """
}

/**
 * Opens the page of an extension in its profile and returns the reason when it does not open.
 *
 * - remembers the open windows, because the page must not open in the window of another profile
 * - asks the browser for a new window of the profile, the command line does not accept the page itself
 * - waits for this window and shows the page in it
 */
func openPage(_ item: ChromiumExtension) -> RemovalFailure? {
    guard let app = item.browser.app else {
        return .unknown
    }
    let path = app.path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    func reason(_ result: ShellResult) -> RemovalFailure {
        result.error.contains("(-1743)") ? .closed : .unknown
    }
    var windows = ""
    if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleURL?.resolvingSymlinksInPath() == app.resolvingSymlinksInPath() }) {
        let script = """
            with timeout of \(Int(permissionTimeout)) seconds
              tell application "\(path)" to set found to id of every window
            end timeout
            set AppleScript's text item delimiters to ","
            return "," & (found as text) & ","
            """
        let result = run("/usr/bin/osascript", ["-e", script], timeout: permissionTimeout)
        guard result.status == 0 else {
            return reason(result)
        }
        windows = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    guard run("/usr/bin/open", ["-n", "-a", app.path, "--args"] + item.browser.arguments + ["--profile-directory=" + item.profile]).status == 0 else {
        return .unknown
    }
    let page = "\(item.browser.scheme)://extensions/?id=\(item.identifier)"
    let result = run("/usr/bin/osascript", ["-e", pageScript(path), windows, page], timeout: permissionTimeout)
    return result.status == 0 ? nil : reason(result)
}

extension Model {
    /**
     * Opens the page of an extension in the background.
     *
     * - opens it in every profile that has the extension, also when one of them fails
     * - keeps its row in the list, because the user removes the extension in the browser
     * - lets the list be collected again when the user returns to the window
     */
    func openExtension(_ removal: Removal, _ copies: [ChromiumExtension]) {
        guard removing.isEmpty else {
            return
        }
        removing = Set(removal.paths)
        DispatchQueue.global(qos: .userInitiated).async {
            let failure = copies.compactMap(openPage).first
            DispatchQueue.main.async {
                self.removing = []
                if let failure {
                    self.question = .failure(removal, failure)
                } else {
                    self.awaited.formUnion(sections.indices.filter { self.reports[$0]?.rows.contains { $0.removal?.paths == removal.paths } == true })
                }
            }
        }
    }
}
