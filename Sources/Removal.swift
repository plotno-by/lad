/**
 * @see https://developer.apple.com/documentation/foundation/filemanager/trashitem(at:resultingitemurl:)
 * @see https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/reference/ASLR_error_codes.html
 */
import AppKit

/** Seconds that an app gets to quit, also when it asks about unsaved changes. */
let quitTimeout = 30.0

/** Seconds that the user gets to answer the requests of macOS and Finder. */
private let removalTimeout = 600.0

/** Script that moves an app to the Trash. Finder asks for the password itself when it needs one. */
private let removalScript = """
    on run argv
      with timeout of \(Int(removalTimeout)) seconds
        tell application "Finder" to delete (POSIX file (item 1 of argv) as alias)
      end timeout
    end run
    """

/** Item that the user can move to the Trash. */
struct Removal {
    enum Kind: Equatable {
        case app
        /** App with an extension of Safari. */
        case safari
        /** Extension that the user removes in the browser, in each of its profiles. */
        case chromium([ChromiumExtension])
        case leftover
        /** Leftovers of all apps in the list. */
        case allLeftovers
        /** File, folder or another item of a section about the disk. */
        case file(FileOrigin)
    }

    let kind: Kind
    let title: String
    /** Tells that the title is a phrase that a sentence continues, not the name of a file or an app. */
    var isPhrase = false
    let size: String
    let paths: [String]
    /** App that has to quit before its files can go. */
    var app: String?

    /** App that the removal quits first: the removed app itself or the owner of the files. */
    var closedApp: String? {
        kind == .app || kind == .safari ? paths.first : app
    }
}

/** Reason why an item stays in its place. */
enum RemovalFailure: Equatable {
    /** The user has cancelled the request of Finder. */
    case cancelled
    /** The app may not control Finder or the browser. */
    case closed
    /** The app is in the Trash, but its data is still in its place. */
    case data
    /** The app of the files is on the Mac. */
    case installed
    case running
    /** A program uses the files. Its name is empty when it is unknown. */
    case used(by: String)
    /** The copies are no longer equal. */
    case changed
    /** A container uses the Docker image. */
    case container
    case unknown
}

/** Tells whether an application is this app, also in its other version. */
func isOwnApp(_ url: URL) -> Bool {
    ["by.plotno.lad", "by.plotno.lad.dev"].contains(Bundle(url: url)?.bundleIdentifier)
}

/** Tells whether a process exists. The list of AppKit keeps a closed app until the main thread updates it. */
private func isAlive(_ process: pid_t) -> Bool {
    kill(process, 0) == 0 || errno == EPERM
}

/** Finds the running processes of an application, itself first and then the programs inside it. */
private func runningCopies(_ path: String) -> (own: [NSRunningApplication], inner: [NSRunningApplication]) {
    let app = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    let found = NSWorkspace.shared.runningApplications.filter { isAlive($0.processIdentifier) }.map { ($0, $0.bundleURL?.resolvingSymlinksInPath().path ?? "") }
    return (found.filter { $0.1 == app }.map(\.0), found.filter { $0.1.hasPrefix(app + "/") }.map(\.0))
}

/** Tells whether an application or a program inside it is running. */
func isAppRunning(_ path: String) -> Bool {
    let copies = runningCopies(path)
    return !copies.own.isEmpty || !copies.inner.isEmpty
}

/**
 * Asks an application to quit and tells whether it has quit.
 *
 * - asks as the Quit command does and never forces it, so the application can save its files or refuse
 * - asks the programs inside it only after the application itself has quit
 * - gives up when the timeout passes
 */
func quitApp(_ path: String) -> Bool {
    let end = Date().addingTimeInterval(quitTimeout)
    var asked = Set<pid_t>()
    while Date() < end {
        let copies = runningCopies(path)
        let next = copies.own.isEmpty ? copies.inner : copies.own
        if next.isEmpty {
            return true
        }
        for app in next where asked.insert(app.processIdentifier).inserted {
            app.terminate()
        }
        Thread.sleep(forTimeInterval: 0.25)
    }
    return !isAppRunning(path)
}

/** Moves files and folders of the user to the Trash and tells whether all of them are moved. */
func moveToTrash(_ paths: [String]) -> Bool {
    var isMoved = true
    for path in paths {
        isMoved = isDeletable(path) && (try? FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)) != nil && isMoved
    }
    return isMoved
}

/**
 * Moves an item to the Trash and returns the reason when it stays.
 *
 * - checks an app again and moves it through Finder, then moves its data when the user has chosen it
 * - checks again that the app of the leftovers is not installed and moves their folders
 * - moves the leftovers of the other apps when those of one app have to stay
 */
func remove(_ removal: Removal, data: [String] = []) -> RemovalFailure? {
    switch removal.kind {
    case .chromium:
        return .unknown
    case .app, .safari:
        guard let path = removal.paths.first, !isProtected(URL(fileURLWithPath: path)), !isOwnApp(URL(fileURLWithPath: path)) else {
            return .unknown
        }
        guard !isAppRunning(path) else {
            return .running
        }
        let result = run("/usr/bin/osascript", ["-e", removalScript, path], timeout: removalTimeout)
        guard result.status != 0 else {
            return moveToTrash(data) ? nil : .data
        }
        return result.error.contains("(-1743)") ? .closed : result.error.contains("(-128)") ? .cancelled : .unknown
    case .leftover:
        guard let installed = InstalledPrograms.read(), removal.paths.allSatisfy({ isLeftover($0, installed: installed) }) else {
            return .installed
        }
        return moveToTrash(removal.paths) ? nil : .unknown
    case .allLeftovers:
        guard let installed = InstalledPrograms.read() else {
            return .unknown
        }
        return moveToTrash(removal.paths.filter { isLeftover($0, installed: installed) }) && !removal.paths.contains(where: FileManager.default.fileExists) ? nil : .unknown
    case .file(let origin):
        return removeFiles(removal, origin)
    }
}

extension Model {
    /**
     * Asks before the removal, in the same question also about quitting the app when it is running.
     *
     * - finds the data of an app first, because the question offers to remove it too
     * - offers no data for an app of a browser on Chromium, because the browser keeps it
     */
    func askRemoval(_ removal: Removal) {
        guard let path = removal.paths.first, removing.isEmpty else {
            return
        }
        guard removal.kind == .app || removal.kind == .safari else {
            question = .removal(removal, isRunning: removal.app.map(isAppRunning) ?? false, data: nil)
            return
        }
        removing = Set(removal.paths)
        DispatchQueue.global(qos: .userInitiated).async {
            var data: AppData?
            if case .chromium = WebApp.read(path) {} else {
                data = AppData.find(path)
            }
            DispatchQueue.main.async {
                self.removing = []
                if self.question == nil {
                    self.question = .removal(removal, isRunning: isAppRunning(path), data: data)
                }
            }
        }
    }

    /**
     * Moves an item to the Trash in the background.
     *
     * - quits the app first when the user has agreed to it, and removes nothing when it stays open
     * - takes its row out of the list at once when it is moved
     * - otherwise tells the reason, unless the user has cancelled the request
     * - collects the list again
     */
    func startRemoval(_ removal: Removal, quits: Bool, data: [String]) {
        guard removing.isEmpty else {
            return
        }
        removing = Set(removal.paths)
        DispatchQueue.global(qos: .userInitiated).async {
            let isOpen = quits && removal.closedApp.map(quitApp) == false
            let failure = isOpen ? .running : remove(removal, data: data)
            DispatchQueue.main.async {
                self.removing = []
                func isRemoved(_ row: Row) -> Bool {
                    removal.kind == .allLeftovers ? row.removal.map { $0.kind == .leftover && Set($0.paths).isSubset(of: removal.paths) } ?? false : row.removal?.paths == removal.paths
                }
                for index in sections.indices where self.reports[index]?.rows.contains(where: isRemoved) == true {
                    if failure == nil || failure == .data {
                        self.reports[index]?.rows.removeAll(where: isRemoved)
                    }
                    self.reload(index)
                }
                // What has left another section appears in the Trash.
                sections.firstIndex { $0.name.en == trashPhrase.en }.map(self.reload)
                if let failure, failure != .cancelled {
                    self.question = .failure(removal, failure)
                }
            }
        }
    }
}
