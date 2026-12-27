/**
 * @see https://developer.apple.com/documentation/xcode/resetting-access-to-protected-resources-in-macos
 * @see https://developer.apple.com/documentation/coreservices/1446350-lsregisterurl
 * @see https://developer.apple.com/documentation/servicemanagement/smappservice/unregister()
 * @see https://developer.apple.com/documentation/appkit/nsview/mousedowncanmovewindow
 * @see https://developer.apple.com/documentation/appkit/nsview/acceptsfirstmouse(for:)
 * @see https://developer.apple.com/documentation/appkit/nswindow/performdrag(with:)
 * @see https://developer.apple.com/documentation/swiftui/imagerenderer
 * @see https://ss64.com/mac/open.html
 */
import AppKit
import ServiceManagement
import SwiftUI

/** Number of clicks on the name of the app that opens the question about the reset. */
private let resetClicks = 10

/** Longest pause between two clicks of one series in seconds. */
private let clickPause = 1.0

/** Distance in points after which a press becomes a drag of the window. */
private let dragDistance = 4.0

/**
 * Script that resets the app after its process ends.
 *
 * Arguments: the process, the bundle identifier, the path of the app, the folder of the temporary copy or an empty string.
 *
 * - waits for the end of the process for a limited time and stops if it still runs
 * - resets the permissions of the bundle identifier
 * - deletes the temporary copy, also when the process still runs
 * - deletes the settings of the bundle identifier if the permissions are reset
 * - opens the app without arguments
 */
private let resetScript = """
    clean_up() {
      if [ -n "$1" ]; then
        /bin/rm -r "$1"
      fi
    }
    checks=0
    while /bin/kill -0 "$1" 2>/dev/null; do
      if [ "$checks" -ge 150 ]; then
        clean_up "$4"
        exit 1
      fi
      checks=$((checks + 1))
      /bin/sleep 0.1
    done
    if /usr/bin/tccutil reset All "$2"; then
      /usr/bin/defaults delete "$2"
    fi
    clean_up "$4"
    /usr/bin/open -n "$3"
    """

/** Texts of the question about the reset. */
enum ResetText {
    static var title: String {
        tr("Reset everything?", "Скінуць усё?", "Сбросить всё?")
    }

    static var message: String {
        tr("Settings and permissions, except location and local network, will be reset, and \(appName) will restart.", "Налады і дазволы, акрамя геалакацыі і лакальнай сеткі, скінуцца, і \(appName) перазапусціцца.", "Настройки и разрешения, кроме геолокации и локальной сети, сбросятся, и \(appName) перезапустится.")
    }

    static var confirmation: String {
        tr("Reset", "Скінуць", "Сбросить")
    }
}

/**
 * Makes the bundle identifier known to macOS and returns the folder of the copy that this needs.
 *
 * - returns nil when macOS finds an app with the identifier
 * - copies the app from the temporary folder, where macOS does not look for apps, to the caches of the user
 * - registers the copy
 */
private func registerCopy(_ identifier: String) throws -> URL? {
    guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) == nil else {
        return nil
    }
    let files = FileManager.default
    let folder = try files.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        .appendingPathComponent("\(identifier).reset-\(UUID().uuidString)")
    try files.createDirectory(at: folder, withIntermediateDirectories: false)
    let copy = folder.appendingPathComponent(Bundle.main.bundleURL.lastPathComponent)
    do {
        try files.copyItem(at: Bundle.main.bundleURL, to: copy)
        let status = LSRegisterURL(copy as CFURL, true)
        guard status == noErr else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    } catch {
        try? files.removeItem(at: folder)
        throw error
    }
    return folder
}

/**
 * Returns the development version to the state before its first launch.
 *
 * - makes the bundle identifier known to macOS
 * - starts the script that waits for the end of the app
 * - ends the commands of the app and removes it from the login items
 * - quits the app
 */
func resetApp() {
    guard isDevelopment, let identifier = Bundle.main.bundleIdentifier else {
        return
    }
    var copy: URL?
    do {
        copy = try registerCopy(identifier)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", resetScript, "reset", String(ProcessInfo.processInfo.processIdentifier), identifier, Bundle.main.bundlePath, copy?.path ?? "",
        ]
        process.currentDirectoryURL = URL(fileURLWithPath: "/")
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    } catch {
        copy.map { try? FileManager.default.removeItem(at: $0) }
        NSSound.beep()
        return
    }
    Commands.stop()
    if [.enabled, .requiresApproval].contains(SMAppService.mainApp.status) {
        try? SMAppService.mainApp.unregister()
    }
    NSApp.terminate(nil)
}

/** Area that reports a series of clicks and moves the window when it is dragged. */
private struct ClickArea: NSViewRepresentable {
    let action: () -> Void

    /** View that handles the mouse instead of the title bar. */
    final class Holder: NSView {
        var action: () -> Void = {}
        /** Clicks of the current series. */
        private var clicks = 0
        /** Time of the last click since the start of macOS. */
        private var lastClick = 0.0
        /** Event of the current press, nil after it becomes a drag. */
        private var press: NSEvent?

        override var mouseDownCanMoveWindow: Bool {
            false
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
            true
        }

        override func mouseDown(with event: NSEvent) {
            press = event
        }

        override func mouseDragged(with event: NSEvent) {
            guard let press else {
                return
            }
            let start = press.locationInWindow
            let end = event.locationInWindow
            if hypot(end.x - start.x, end.y - start.y) >= dragDistance {
                self.press = nil
                clicks = 0
                window?.performDrag(with: press)
            }
        }

        /** Counts the click and runs the action at the end of the series. */
        override func mouseUp(with event: NSEvent) {
            guard press != nil else {
                return
            }
            press = nil
            clicks = event.timestamp - lastClick <= clickPause ? clicks + 1 : 1
            lastClick = event.timestamp
            if clicks == resetClicks {
                clicks = 0
                action()
            }
        }
    }

    func makeNSView(context: Context) -> Holder {
        Holder()
    }

    func updateNSView(_ view: Holder, context: Context) {
        view.action = action
    }
}

extension View {
    /**
     * Opens the question about the reset after a series of clicks.
     *
     * - works only in the development version
     * - leaves the view unchanged while the window is saved as a picture
     */
    @ViewBuilder
    func resetsOnClicks(_ model: Model) -> some View {
        if isDevelopment, UserDefaults.standard.string(forKey: "snapshot") == nil {
            overlay(ClickArea {
                if !model.isCleaning {
                    model.question = .reset
                }
            })
        } else {
            self
        }
    }
}
