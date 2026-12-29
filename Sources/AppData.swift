/**
 * @see https://github.com/alienator88/Pearcleaner/blob/7724df7111bff82ae243301cf701992ef05ecf19/Pearcleaner/Logic/AppPathsFetch.swift
 * @see https://developer.apple.com/library/archive/documentation/FileManagement/Conceptual/FileSystemProgrammingGuide/FileSystemOverview/FileSystemOverview.html
 */
import Foundation
import Security

/** Folders in the library of the user where every item is named after the identifier of an app. */
private let identifierFolders = ["Application Scripts", "Containers", "Cookies", "HTTPStorages", "Preferences", "Preferences/ByHost", "Saved Application State", "WebKit"]

/** Folders in the library of the user where an item is named after the identifier or after the name of an app. */
private let namedFolders = ["Application Support", "Caches", "Logs"]

/** Folders that several apps of one developer share. */
private let sharedNames: Set<String> = ["adobe", "apple", "google", "jetbrains", "microsoft", "mozilla"]

/** Last parts of identifiers that mark another version of an app, which has its own data. */
private let versionNames: Set<String> = ["alpha", "beta", "canary", "debug", "dev", "insiders", "next", "nightly", "preview", "staging"]

/** Finds the programs inside an app. */
private func innerPrograms(_ app: URL) -> [URL] {
    let files = FileManager.default.enumerator(at: app.appendingPathComponent("Contents"), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
    return (files?.compactMap { $0 as? URL } ?? []).filter { ["app", "appex", "xpc"].contains($0.pathExtension) }
}

/** Reads from the signatures of an app and of the programs inside it the names of the folders that they may share. */
private func groups(_ app: URL) -> Set<String> {
    Set(([app] + innerPrograms(app)).flatMap { url -> [String] in
        var code: SecStaticCode?
        var details: CFDictionary?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
            SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &details) == errSecSuccess,
            let rights = (details as? [String: Any])?[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        else {
            return []
        }
        return rights["com.apple.security.application-groups"] as? [String] ?? []
    })
}

/** Reads the names of the shared folders of several apps at once. */
private func allGroups(_ apps: [String]) -> Set<String> {
    let lock = NSLock()
    var found = Set<String>()
    DispatchQueue.concurrentPerform(iterations: apps.count) { index in
        let names = groups(URL(fileURLWithPath: apps[index]))
        lock.withLock { found.formUnion(names) }
    }
    return found
}

/** Returns the first two parts of an identifier, which name the developer. */
private func developerPrefix(_ identifier: String) -> String {
    identifier.split(separator: ".").prefix(2).joined(separator: ".") + "."
}

/** Identifier and names by which an app names its files, in lowercase. */
private struct AppIdentity {
    let path: String
    let identifier: String
    let names: Set<String>

    init?(_ url: URL) {
        guard let info = Bundle(url: url)?.infoDictionary, let identifier = info["CFBundleIdentifier"] as? String else {
            return nil
        }
        path = url.resolvingSymlinksInPath().path
        self.identifier = identifier.lowercased()
        names = Set([url.deletingPathExtension().lastPathComponent, info["CFBundleName"] as? String, info["CFBundleDisplayName"] as? String].compactMap { $0?.lowercased() }.filter { $0.count > 2 })
    }

    /** Tells whether a name is the identifier of the app or adds one part to it, but not the part that names another version. */
    func covers(_ name: String) -> Bool {
        var parts = name.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        if let last = parts.last, UUID(uuidString: last) != nil {
            parts.removeLast()
        }
        let added = parts.dropFirst(identifier.split(separator: ".", omittingEmptySubsequences: false).count)
        return (parts.joined(separator: ".") + ".").hasPrefix(identifier + ".") && added.count < 2 && versionNames.isDisjoint(with: added)
    }
}

/** Finds the other apps on the Mac, without those inside the given app, in the Trash and on other disks. */
private func otherApps(_ app: AppIdentity) -> [AppIdentity] {
    let known = run("/usr/bin/mdfind", ["kMDItemContentType == 'com.apple.application-bundle'"]).output.split(separator: "\n").map { URL(fileURLWithPath: String($0)) }
    let folders = ["/Applications", home + "/Applications"].flatMap { applications(in: URL(fileURLWithPath: $0)) }
    return Set(known + folders).compactMap(AppIdentity.init).filter {
        $0.path != app.path && !$0.path.hasPrefix(app.path + "/") && !$0.path.hasPrefix(home + "/.Trash/") && !$0.path.hasPrefix("/Volumes/")
    }
}

/** Tells whether an app keeps documents of the user in a folder, also when the folder cannot be read. */
private func holdsDocuments(_ folder: String) -> Bool {
    guard let items = try? FileManager.default.contentsOfDirectory(atPath: folder) else {
        return FileManager.default.fileExists(atPath: folder)
    }
    return items.contains { !$0.hasPrefix(".") }
}

/** Data that belongs only to one app. */
struct AppData {
    /** Files and folders to move to the Trash. */
    var paths: [String] = []
    /** Tells that another copy of the app is on the Mac and uses the same data. */
    var hasCopy = false
    /** Tells that some data stays, because it holds documents of the user. */
    var hasDocuments = false

    /**
     * Finds the data of an app in the library of the user.
     *
     * - takes for an app of Safari only the data named after it
     * - finds nothing when another copy of the app is on the Mac
     * - takes the items named after the identifier of the app, but not those of another app whose identifier continues it
     * - takes the items named after the programs inside the app, those with other identifiers only when the developer has no other app here
     * - takes the folders shared by groups only when the signatures of the other apps do not name the same group
     * - takes the items named exactly like the app, also in the folder of its developer, unless another app has this name or files inside
     * - leaves the containers with documents of the user and the excluded items
     * - leaves all containers without full access to the disk, because macOS keeps them closed
     */
    static func find(_ path: String) -> AppData {
        if case .safari = WebApp.read(path) {
            return AppData(paths: WebApp.read(path)?.data ?? [])
        }
        guard let app = AppIdentity(URL(fileURLWithPath: path)), app.identifier.contains(".") else {
            return AppData()
        }
        let others = otherApps(app)
        if others.contains(where: { $0.identifier == app.identifier }) {
            return AppData(hasCopy: true)
        }
        let isOnlyApp = !others.contains { developerPrefix($0.identifier) == developerPrefix(app.identifier) }
        let inner = Set(innerPrograms(URL(fileURLWithPath: path)).compactMap { Bundle(url: $0)?.bundleIdentifier?.lowercased() }.filter {
            isOnlyApp ? $0.hasPrefix(developerPrefix(app.identifier)) : $0.hasPrefix(app.identifier + ".")
        }).subtracting(others.map(\.identifier))
        let parts = others.filter { app.covers($0.identifier) }
        let names = app.names.subtracting(sharedNames).subtracting(others.flatMap(\.names))
        let excluded = excludedKeys()
        func items(_ folder: String) -> [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        }
        func isShared(_ folder: String) -> Bool {
            items(folder).map { $0.lowercased() }.contains { item in others.contains { $0.names.contains(item) || $0.identifier == item } }
        }
        func isOwn(_ name: String, in folder: String) -> Bool {
            var name = name.lowercased()
            for suffix in [".plist", ".savedstate", ".binarycookies"] where name.hasSuffix(suffix) {
                name = String(name.dropLast(suffix.count))
            }
            if app.covers(name) {
                return !parts.contains { $0.covers(name) }
            }
            return inner.contains(name) || namedFolders.contains(folder) && names.contains(name)
        }
        let isOpen = hasFullAccess()
        let developer = app.identifier.split(separator: ".")[1]
        var hasDocuments = false
        let paths = (identifierFolders + namedFolders).flatMap { folder -> [String] in
            let root = home + "/Library/" + folder
            let isNamed = namedFolders.contains(folder)
            guard folder == "Containers" else {
                let vendors = isNamed ? items(root).filter { $0.lowercased() == developer && !names.contains($0.lowercased()) } : []
                let nested = vendors.flatMap { vendor in items(root + "/" + vendor).filter { names.contains($0.lowercased()) }.map { vendor + "/" + $0 } }
                return (items(root).filter { isOwn($0, in: folder) } + nested).map { root + "/" + $0 }.filter { !isNamed || !isShared($0) }
            }
            return items(root).filter { isOpen && isOwn($0, in: folder) }.map { root + "/" + $0 }.filter { path in
                let isKept = holdsDocuments(path + "/Data/Documents")
                hasDocuments = hasDocuments || isKept
                return !isKept
            }
        }
        let own = isOpen ? groups(URL(fileURLWithPath: path)) : []
        let used = own.isEmpty ? [] : allGroups(others.filter { !$0.path.hasPrefix("/System/") }.map(\.path))
        let shared = own.subtracting(used).map { home + "/Library/Group Containers/" + $0 }.filter { path in
            let isKept = holdsDocuments(path + "/Documents")
            hasDocuments = hasDocuments || isKept
            return !isKept
        }
        return AppData(paths: (paths + shared).filter { isDeletable($0) && protectingKeys($0, in: excluded).isEmpty }, hasDocuments: hasDocuments)
    }
}
