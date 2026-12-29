/**
 * @see https://github.com/tw93/Mole/blob/main/lib/clean/dev.sh
 * @see https://github.com/tw93/Mole/blob/main/lib/clean/user.sh
 * @see https://github.com/bleachbit/bleachbit/blob/master/cleaners/google_chrome.xml
 * @see https://doc.rust-lang.org/cargo/guide/cargo-home.html
 */
import AppKit

/** Size under which the caches of apps are summed up in one row. */
private let smallCacheSize: Int64 = 1_000_000

/** Folders that Chromium fills again by itself. The other folders next to them hold the data of the app. */
private let chromiumCaches = ["Cache", "Code Cache", "GPUCache", "DawnCache", "DawnGraphiteCache", "DawnWebGPUCache", "GrShaderCache", "GraphiteDawnCache", "CachedData", "CachedExtensionVSIXs"]

/** Names of the apps whose data folder is called differently. */
private let appNames = ["Code": "Visual Studio Code", "RealtimeBoard": "Miro", "obsidian": "Obsidian"]

/** Caches of the browsers and the tools, with the names of the processes that use them. */
private let programCaches: [(title: String, folders: [String], users: Set<String>, isApp: Bool)] = [
    ("Google Chrome", ["Library/Caches/Google/Chrome"], ["Google Chrome"], true),
    ("Firefox", ["Library/Caches/Firefox"], ["firefox"], true),
    ("Homebrew", ["Library/Caches/Homebrew"], ["brew", "ruby"], false),
    ("pip", ["Library/Caches/pip"], ["pip", "pip3", "python", "python3", "Python"], false),
    ("TypeScript", ["Library/Caches/typescript"], ["node"], false),
    ("Go", ["Library/Caches/go-build"], ["go"], false),
    ("Cargo", [".cargo/registry/cache"], ["cargo", "rustc"], false),
]

/** Caches of the package managers, which use them only while they install something. */
private let packageCaches: [(title: String, folders: [String], commands: Set<String>)] = [
    ("npm", [".npm/_cacache"], ["npm", "npx"]),
    ("bun", [".bun/install/cache", "Library/Caches/bun"], ["bun", "bunx"]),
    ("Yarn", ["Library/Caches/Yarn"], ["yarn", "yarnpkg"]),
]

/** Folder with the unpacked sources, without which the projects need the internet to build. */
private let cargoSources = home + "/.cargo/registry/src"

/** Commands of the package managers that change the installed packages. Without a command Yarn installs them too. */
private let installCommands: Set<String> = ["install", "i", "ci", "add", "update", "upgrade", "up", "remove", "create", "init", "exec", "x", "dlx"]

/** Caches of one program. */
struct CacheItem {
    let title: String
    var paths: [String]
    /** Program that uses the caches now. */
    var user: String?
    /** Tells that the user can quit this program. */
    var isApp = true
    /** Path of the app. */
    var app: String?

    /** Tells how to make the caches free for the cleaning. */
    var hint: String {
        guard let user else {
            return ""
        }
        guard user != title else {
            return isApp ? tr("Quit to clean", "Закрыйце, каб ачысціць", "Закройте, чтобы очистить") : tr("In use", "Выкарыстоўваецца", "Используется")
        }
        return isApp ? tr("Quit \(user) to clean", "Закрыйце \(user), каб ачысціць", "Закройте \(user), чтобы очистить") : tr("In use by \(user)", "Выкарыстоўвае \(user)", "Использует \(user)")
    }
}

/** Lists the names of the items in a folder. */
private func names(_ folder: String) -> [String] {
    (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
}

/** Tells whether a package manager installs something now. */
private func isInstalling(_ commands: Set<String>, _ activity: Activity) -> Bool {
    activity.commands.contains { command in
        guard let name = command.first, commands.contains(name) else {
            return false
        }
        return name == "npx" || name == "bunx" || (command.count == 1 && name.hasPrefix("yarn")) || command.dropFirst().contains(where: installCommands.contains)
    }
}

/**
 * Lists the caches that can be deleted without a loss, by program.
 *
 * - takes the known caches, the caches named after the identifier of an app and the caches of the apps on Chromium
 * - leaves out macOS, this app and the updates that wait for an installation
 * - puts the caches of one app together
 * - names the program that uses the caches now
 */
func cacheItems(_ activity: Activity) -> [CacheItem] {
    var found: [String: CacheItem] = [:]
    func add(_ title: String, _ paths: [String], user: String?, isApp: Bool = true, app: String? = nil) {
        let paths = paths.filter(isDeletable)
        guard !paths.isEmpty else {
            return
        }
        found[title, default: CacheItem(title: title, paths: [], isApp: isApp)].paths += paths
        if let user {
            found[title]?.user = user
        }
        if let app {
            found[title]?.app = app
        }
    }
    for cache in programCaches {
        let paths = cache.folders.map { home + "/" + $0 }
        add(cache.title, paths, user: activity.runs(cache.users) || paths.contains(where: activity.uses) ? cache.title : nil, isApp: cache.isApp)
    }
    for cache in packageCaches {
        let paths = cache.folders.map { home + "/" + $0 }
        add(cache.title, paths, user: isInstalling(cache.commands, activity) || paths.contains(where: activity.uses) ? cache.title : nil, isApp: false)
    }
    let caches = home + "/Library/Caches"
    for name in names(caches) where isAppCache(name) {
        let identifier = name.lowercased()
        let path = caches + "/" + name
        let running = activity.applications[identifier]
        guard running != nil || (!activity.words.contains(where: identifier.contains) && !activity.uses(path)) else {
            continue
        }
        let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: name)
        add(app?.deletingPathExtension().lastPathComponent ?? name, [path], user: running, app: app?.path)
    }
    let support = home + "/Library/Application Support"
    for name in names(support) {
        let folder = support + "/" + name
        guard FileManager.default.fileExists(atPath: folder + "/Code Cache") else {
            continue
        }
        add(appNames[name] ?? name, chromiumCaches.map { folder + "/" + $0 }, user: activity.owner(of: folder))
    }
    return found.values.map { item in
        var item = item
        item.app = item.app ?? (item.isApp ? installedApp(item.title) : nil)
        return item
    }
}

/** Finds an app in the folders of the apps by its name. */
private func installedApp(_ name: String) -> String? {
    ["/Applications", home + "/Applications"].map { $0 + "/" + name + ".app" }.first(where: FileManager.default.fileExists)
}

/** Tells whether a cache is named after the identifier of another app. */
private func isAppCache(_ name: String) -> Bool {
    let name = name.lowercased()
    return name.range(of: identifierPattern, options: .regularExpression) != nil && !name.hasPrefix("com.apple.") && !name.hasPrefix("by.plotno.lad") && !name.hasSuffix(".shipit")
}

/** Lists the caches as a kind of files that the cleaning deletes. */
func cachesKind() -> CleanableKind {
    CleanableKind(
        key: "kind:allCaches", title: cachesPhrase.text, paths: cacheItems(.read()).filter { $0.user == nil }.flatMap(\.paths),
        isUnused: { path, activity in cacheItems(activity).contains { $0.user == nil && $0.paths.contains(path) } })
}

/**
 * Collects the caches of the programs with their sizes.
 *
 * - shows the caches that are in use too, but does not count them for the cleaning
 * - sums up the small ones
 * - adds the sources of Cargo, which only their own button deletes
 */
func collectCaches() -> Report {
    var report = Report()
    let activity = Activity.read()
    let excluded = excludedKeys()
    var small: [(paths: [String], size: Int64)] = []
    for item in cacheItems(activity) {
        let size = diskUsage(item.paths).values.reduce(0, +)
        let row = Row(title: item.title, detail: item.hint, value: formatSize(size), size: size, keys: item.paths, app: item.app, isProcess: item.app == nil, removal: Removal(kind: .file(.cache), title: item.title, size: formatSize(size), paths: item.paths, app: item.app), isKept: item.user != nil)
        if size >= smallCacheSize || row.isExcluded(in: excluded) {
            report.rows.append(row)
        } else if item.user == nil, size > 0 {
            small.append((item.paths, size))
        }
    }
    if let size = diskUsage(cargoSources), size > 0, isDeletable(cargoSources) {
        let isUsed = activity.runs(["cargo", "rustc", "rust-analyzer"])
        let detail = isUsed ? tr("In use by Cargo", "Выкарыстоўвае Cargo", "Использует Cargo") : tr("Only by hand", "Толькі ўручную", "Только вручную")
        let erasure = Erasure(kind: .cargoSources, size: size, paths: [cargoSources])
        report.rows.append(Row(title: tr("Cargo sources", "Зыходнікі Cargo", "Исходники Cargo"), detail: detail, value: formatSize(size), size: size, isProcess: true, isKept: true, erasure: erasure))
    }
    report.rows.sort { $0.size! > $1.size! }
    if !small.isEmpty {
        let size = small.map(\.size).reduce(0, +)
        report.rows.append(Row(title: tr("Other apps", "Іншыя праграмы", "Другие программы"), value: formatSize(size), size: size, keys: small.flatMap(\.paths), isProcess: true, removal: Removal(kind: .file(.cache), title: tr("other apps", "іншых праграм", "других программ"), isPhrase: true, size: formatSize(size), paths: small.flatMap(\.paths))))
    }
    let total = report.rows.filter { !$0.isExcluded(in: excluded) }.compactMap(\.size).reduce(0, +)
    report.size = total
    report.verdict = total == 0 ? nothing : formatSize(total)
    return report
}
