/**
 * @see https://developer.apple.com/documentation/appkit/nsworkspace/didwakenotification
 * @see https://developer.apple.com/documentation/appkit/nsevent/addlocalmonitorforevents(matching:handler:)
 * @see https://developer.apple.com/documentation/appkit/nsapplication/terminatereply/terminatelater
 */
import AppKit
import Carbon.HIToolbox

/** Seconds between two successful background checks. */
let checkInterval = 60.0 * 60

/** Seconds during which a hidden message stays hidden. */
let hideInterval = 6.0 * 60 * 60

/** Seconds between comparisons of the system clock with the times of the checks. */
let clockInterval = 5.0 * 60

/** Seconds after which the message about the latest version disappears. */
let latestDuration = 5.0

/** Seconds after which the process ends when macOS does not close the app. */
let exitTimeout = 5.0

/** Tells whether an interval has passed by the system clock. A time in the future counts as passed. */
func hasPassed(_ since: Date?, _ interval: Double, now: Date = Date()) -> Bool {
    guard let since, since <= now else {
        return true
    }
    return now.timeIntervalSince(since) >= interval
}

/** Checks for new versions, their installation and the state of the message about them. */
final class Updates: ObservableObject {
    /** Step of the update that failed. */
    enum Step {
        case check
        case download
        case install
    }

    /** Current step of the update. */
    enum Stage: Equatable {
        /** Nothing is running. A new version may be known. */
        case idle
        /** The user asked for a check. */
        case checking
        /** The check that the user asked for found nothing. */
        case latest
        /** Progress in percent. */
        case downloading(Int)
        case installing
        case failed(Step, UpdateFailure)
    }

    static let shared = Updates()

    @Published private(set) var stage = Stage.idle
    /** New version that the last successful check found. */
    @Published private(set) var found: Version?
    /** Time when the user hid the message. */
    @Published private var hiddenAt: Date?
    private var checkedAt: Date?
    /** Tells that a check is running, with or without the message. */
    private var isChecking = false
    /** Tells that an update is being downloaded or installed and the app must not close with its window. */
    private(set) var isUpdating = false
    /** Tells that an update is being installed and the cleaning must not start. */
    private(set) var isInstalling = false
    /** Tells that the files of the app are being replaced. */
    private var isReplacing = false
    /** Tells that macOS waits for the end of the replacement to close the app. */
    private var isQuitting = false
    private var isCleaning: () -> Bool = { false }
    /** Opens the window of the app. */
    var showWindow: () -> Void = {}

    /** Tells whether the message is visible. */
    var isVisible: Bool {
        stage != .idle || (found != nil && hasPassed(hiddenAt, hideInterval))
    }

    private var canHide: Bool {
        switch stage {
        case .idle, .latest, .failed: return isVisible
        case .checking, .downloading, .installing: return false
        }
    }

    /**
     * Starts the background checks and the keys.
     *
     * - deletes the files of an interrupted update
     * - checks now, by the clock, after the sleep of the Mac and when the user returns to the app
     */
    func start(isCleaning: @escaping () -> Bool) {
        guard releasesAddress != nil else {
            return
        }
        self.isCleaning = isCleaning
        UpdatePackage.removeFiles()
        let timer = Timer(timeInterval: clockInterval, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = clockInterval / 10
        RunLoop.main.add(timer, forMode: .common)
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in self?.handle(event) == true ? nil : event }
        refresh()
    }

    /** Runs a due check without messages and shows a hidden message whose time has passed. */
    private func refresh() {
        objectWillChange.send()
        if !isChecking, !isUpdating, hasPassed(checkedAt, checkInterval) {
            look()
        }
    }

    /** Asks for the latest version, and shows the result if the user waits for it. */
    private func look() {
        isChecking = true
        Task { @MainActor in
            defer { isChecking = false }
            do {
                store(try await latestVersion())
                if stage == .checking {
                    showResult()
                }
            } catch {
                if stage == .checking {
                    fail(.check, error)
                } else {
                    NSLog("Failed to look for a new version: %@", String(describing: error))
                }
            }
        }
    }

    /** Shows the found version, or for a limited time that there is none. */
    private func showResult() {
        hiddenAt = nil
        stage = found == nil ? .latest : .idle
        DispatchQueue.main.asyncAfter(deadline: .now() + latestDuration) { [weak self] in
            if self?.stage == .latest {
                self?.hide()
            }
        }
    }

    /** Stores the result of a successful check and shows the message again for another version. */
    private func store(_ latest: Version) {
        checkedAt = Date()
        let next = Version.current.map { latest > $0 } == true ? latest : nil
        if next != found {
            hiddenAt = nil
        }
        found = next
    }

    /** Looks for a new version at the request of the user and shows every step in the message. */
    func check() {
        showWindow()
        guard !isUpdating else {
            return
        }
        stage = .checking
        if !isChecking {
            look()
        }
    }

    /** Hides the message. */
    func hide() {
        stage = .idle
        hiddenAt = Date()
    }

    /** Repeats the step that failed, installs a known version or looks for a new one. */
    func proceed() {
        if case .failed(.check, _) = stage {
            check()
        } else if found != nil {
            update()
        } else {
            check()
        }
    }

    /**
     * Handles the keys of the message.
     *
     * - identifies the key by its position on the keyboard
     * - installs a known version or looks for a new one
     * - hides the message with Option
     */
    private func handle(_ event: NSEvent) -> Bool {
        let keys = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let main: NSEvent.ModifierFlags = isDevelopment ? [.command, .control] : .command
        guard Int(event.keyCode) == kVK_ANSI_U, keys.subtracting(.option) == main else {
            return false
        }
        if keys.contains(.option) {
            guard canHide else {
                return false
            }
            hide()
        } else if !event.isARepeat, !isUpdating, stage != .checking {
            proceed()
        }
        return true
    }

    /**
     * Installs the new version and restarts the app.
     *
     * - stops at once when the app cannot be replaced in its folder
     * - downloads the version with the progress
     * - waits for the end of the cleaning
     * - checks the version and replaces the app
     * - deletes the temporary files, also after a failure
     * - opens the window to show a failure
     */
    private func update() {
        guard !isUpdating, let version = found else {
            return
        }
        showWindow()
        if let failure = locationFailure() {
            fail(.install, failure)
            return
        }
        isUpdating = true
        stage = .downloading(0)
        Task { @MainActor in
            var step = Step.download
            do {
                let script = try relaunchScript()
                let package = try UpdatePackage(version: version)
                try await package.download { percent in
                    DispatchQueue.main.async {
                        if case .downloading = self.stage {
                            self.stage = .downloading(percent)
                        }
                    }
                }
                step = .install
                stage = .installing
                isInstalling = true
                while isCleaning() {
                    try await Task.sleep(nanoseconds: 500_000_000)
                }
                isReplacing = true
                try await Task.detached {
                    defer { UpdatePackage.removeFiles() }
                    try package.install()
                }.value
                if !isQuitting {
                    try openAfterExit(script: script)
                }
                isReplacing = false
                quit()
            } catch {
                UpdatePackage.removeFiles()
                isReplacing = false
                isInstalling = false
                isUpdating = false
                fail(step, error)
                if isQuitting {
                    NSApp.reply(toApplicationShouldTerminate: true)
                } else {
                    showWindow()
                }
            }
        }
    }

    /** Closes the app, or ends the process when macOS does not close it in time. */
    private func quit() {
        DispatchQueue.global().asyncAfter(deadline: .now() + exitTimeout) { exit(0) }
        if isQuitting {
            NSApp.reply(toApplicationShouldTerminate: true)
        } else {
            NSApp.terminate(nil)
        }
    }

    /** Answers macOS whether the app may close, and postpones it during the replacement. */
    func terminateReply() -> NSApplication.TerminateReply {
        guard isReplacing else {
            return .terminateNow
        }
        isQuitting = true
        return .terminateLater
    }

    /** Writes a failure to the log and shows it in the message. */
    private func fail(_ step: Step, _ error: Error) {
        NSLog("The update failed: %@", String(describing: error))
        stage = .failed(step, error as? UpdateFailure ?? (error is URLError ? .connection : .other))
    }
}
