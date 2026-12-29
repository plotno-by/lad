/**
 * @see https://github.com/TuguiDragos/Peel/blob/47e72e825aaaafa2d7cc26364a010e62cfaef47c/Packages/PeelCore/Sources/PeelCore/Apps/WebApp.swift
 * @see https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/apps/app_shim/app_shim_host_mac.cc
 */
import AppKit

/** Start of the bundle identifiers of the apps that Safari makes from sites. */
private let safariTemplate = "com.apple.Safari.WebApp"

/** App that a browser has made from a site. */
enum WebApp {
    /** App of Safari with its identifier, which also names its data. */
    case safari(String)
    /** App of a browser on Chromium with the identifier of the browser. */
    case chromium(String)

    /**
     * Recognizes the app of a browser, or returns nil for any other application.
     *
     * - takes for Safari only the template of Safari with the identifier of this one app
     * - takes for Chromium only an identifier that starts with the browser named in the file
     */
    static func read(_ path: String) -> WebApp? {
        guard let info = Bundle(url: URL(fileURLWithPath: path))?.infoDictionary, let identifier = info["CFBundleIdentifier"] as? String else {
            return nil
        }
        if info["LSTemplateApplication"] as? Bool == true, identifier.hasPrefix(safariTemplate + "."), UUID(uuidString: String(identifier.dropFirst(safariTemplate.count + 1))) != nil {
            return .safari(identifier)
        }
        guard let browser = info["CrBundleIdentifier"] as? String, !browser.isEmpty, info["CrAppModeShortcutID"] is String, identifier.hasPrefix(browser + ".app.") else {
            return nil
        }
        return .chromium(browser)
    }

    /** Name of the browser, or nil when a browser on Chromium is not on the Mac. */
    var browser: String? {
        switch self {
        case .safari: return "Safari"
        case .chromium("com.google.Chrome"): return "Chrome"
        case .chromium(let identifier): return NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)?.deletingPathExtension().lastPathComponent
        }
    }

    /** Page of the browser that lists its apps. */
    var page: String {
        if case .chromium(let identifier) = self, identifier.hasPrefix("com.microsoft.edgemac") {
            return "edge://apps"
        }
        return "chrome://apps"
    }

    /** Existing files and folders that hold only the data of an app of Safari. */
    var data: [String] {
        guard case .safari(let identifier) = self else {
            return []
        }
        let folders = ["Containers/\(safariTemplate)/Data/Library/Containers", "Containers", "Application Scripts", "Caches", "HTTPStorages", "WebKit"]
        let paths = folders.map { "\($0)/\(identifier)" } + ["HTTPStorages/\(identifier).binarycookies", "Preferences/\(identifier).plist", "Saved Application State/\(identifier).savedState"]
        return paths.map { home + "/Library/" + $0 }.filter(isDeletable)
    }
}
