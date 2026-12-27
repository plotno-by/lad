/**
 * @see https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases
 * @see https://developer.apple.com/documentation/foundation/urlsessionconfiguration/timeoutintervalforrequest
 * @see https://developer.apple.com/documentation/security/secstaticcodecheckvalidity(_:_:_:)
 * @see https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/RequirementLang/RequirementLang.html
 * @see https://developer.apple.com/documentation/foundation/filemanager/replaceitemat(_:withitemat:backupitemname:options:)
 * @see https://ss64.com/mac/hdiutil.html
 */
import Foundation
import Security

/** Longest pause in a connection in seconds after which a request fails. */
let connectionTimeout = 30.0

/** Address of the releases. The development version takes it from the launch argument. */
let releasesAddress: String? = isDevelopment ? UserDefaults.standard.string(forKey: "updates") : "https://github.com/plotno-by/lad/releases"

/** Name of the disk image in a release. */
let imageName = "lad_aarch64.dmg"

/** Key under which the settings keep the folder of the running update. */
private let folderKey = "updateFolder"

/** Reason of a failure that the message explains. */
enum UpdateFailure: Error {
    case connection
    case signature
    /** The app runs from a disk image or from the temporary copy of macOS. */
    case location
    /** The user may not change the folder of the app. */
    case permission
    case other
}

/** Number of a version with three parts. */
struct Version: Comparable {
    private let parts: [Int]

    /** Reads a number such as 1.2.3, or returns nil for any other text. */
    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { part in part.allSatisfy { ("0"..."9").contains($0) } ? Int(part) : nil }
        guard parts.count == 3, numbers.count == 3 else {
            return nil
        }
        self.parts = numbers
    }

    var text: String {
        parts.map(String.init).joined(separator: ".")
    }

    static func < (left: Version, right: Version) -> Bool {
        left.parts.lexicographicallyPrecedes(right.parts)
    }

    /** Version of the running app. */
    static let current = Version(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
}

/** Code signing requirements for the files of an update. */
struct UpdateRequirements {
    /** Requirement for the disk image, nil when it is not signed. */
    let image: String?
    let app: String

    /** Developer ID certificate of the team, and the notarization by Apple. */
    static let release: UpdateRequirements = {
        let team = "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
            + " and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"54K55SFZ83\""
        return UpdateRequirements(image: team + " and notarized", app: team + " and identifier \"by.plotno.lad\"")
    }()

    /** Requirements of the running version. */
    static let current = isDevelopment
        ? UpdateRequirements(image: nil, app: "identifier \"\(Bundle.main.bundleIdentifier ?? "")\"") : release
}

/** Session that stores no cookies and no cache. */
private let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = connectionTimeout
    return URLSession(configuration: configuration)
}()

/**
 * Returns the number of the latest release.
 *
 * - requests the page of the latest release
 * - takes the number from the address to which the server redirects
 * - fails when the address is not the page of a release
 */
func latestVersion() async throws -> Version {
    guard let releasesAddress, let url = URL(string: releasesAddress + "/latest") else {
        throw UpdateFailure.other
    }
    var request = URLRequest(url: url)
    request.httpMethod = "HEAD"
    let (_, response) = try await session.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw UpdateFailure.connection
    }
    let prefix = releasesAddress + "/tag/v"
    guard let address = response.url?.absoluteString, address.hasPrefix(prefix), let version = Version(String(address.dropFirst(prefix.count))) else {
        throw UpdateFailure.other
    }
    return version
}

/** Returns the reason why the app cannot be replaced in its folder, or nil when it can. */
func locationFailure() -> UpdateFailure? {
    let app = Bundle.main.bundleURL
    let isReadOnly = (try? app.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true
    if isReadOnly || app.path.contains("/AppTranslocation/") {
        return .location
    }
    let paths = [app.path, app.deletingLastPathComponent().path]
    return paths.allSatisfy(FileManager.default.isWritableFile) ? nil : .permission
}

/** Checks the signature of a file or an app against a requirement. */
func checkSignature(_ url: URL, _ requirement: String) throws {
    var code: SecStaticCode?
    var rule: SecRequirement?
    guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
        SecRequirementCreateWithString(requirement as CFString, [], &rule) == errSecSuccess, let rule
    else {
        throw UpdateFailure.signature
    }
    let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
    let status = SecStaticCodeCheckValidity(code, flags, rule)
    guard status == errSecSuccess else {
        NSLog("The signature check failed: %d", status)
        throw UpdateFailure.signature
    }
}

/** Files of one update in a temporary folder on the disk of the app. */
struct UpdatePackage {
    let version: Version
    private let folder: URL

    private var image: URL {
        folder.appendingPathComponent(imageName)
    }

    /** Creates the folder and saves its path until the update ends. */
    init(version: Version) throws {
        self.version = version
        folder = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: Bundle.main.bundleURL, create: true)
        UserDefaults.standard.set(folder.path, forKey: folderKey)
    }

    /**
     * Deletes the folder of the last update.
     *
     * - detaches the disk image if it is still attached
     * - deletes the folder by its saved path
     */
    static func removeFiles() {
        guard let path = UserDefaults.standard.string(forKey: folderKey) else {
            return
        }
        let volume = path + "/volume"
        if FileManager.default.fileExists(atPath: volume) {
            _ = run("/usr/bin/hdiutil", ["detach", volume, "-force", "-quiet"])
        }
        try? FileManager.default.removeItem(atPath: path)
        UserDefaults.standard.removeObject(forKey: folderKey)
    }

    /** Downloads the disk image and reports the progress in percent. */
    func download(progress: @escaping (Int) -> Void) async throws {
        guard let releasesAddress, let url = URL(string: "\(releasesAddress)/download/v\(version.text)/\(imageName)") else {
            throw UpdateFailure.other
        }
        var observation: NSKeyValueObservation?
        defer { observation?.invalidate() }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let task = session.downloadTask(with: url) { file, response, error in
                continuation.resume(with: Result {
                    if let error {
                        throw error
                    }
                    guard let file, (response as? HTTPURLResponse)?.statusCode == 200 else {
                        throw UpdateFailure.connection
                    }
                    try FileManager.default.moveItem(at: file, to: image)
                })
            }
            observation = task.progress.observe(\.fractionCompleted) { value, _ in
                progress(min(100, Int(value.fractionCompleted * 100)))
            }
            task.resume()
        }
    }

    /**
     * Checks the downloaded version and replaces the app with it.
     *
     * - checks the signature of the disk image
     * - copies the app from the image
     * - checks the signature and the version of the copy
     * - puts the copy in the place of the app
     */
    func install(to destination: URL = Bundle.main.bundleURL, requirements: UpdateRequirements = .current) throws {
        if let requirement = requirements.image {
            try checkSignature(image, requirement)
        }
        let copy = try copyApp()
        try checkSignature(copy, requirements.app)
        let information = NSDictionary(contentsOf: copy.appendingPathComponent("Contents/Info.plist"))
        let copied = Version(information?["CFBundleShortVersionString"] as? String ?? "")
        guard copied == version, let current = Version.current, version > current else {
            throw UpdateFailure.other
        }
        _ = try FileManager.default.replaceItemAt(destination, withItemAt: copy, options: .usingNewMetadataOnly)
    }

    /** Copies the app from the disk image to the folder of the update. */
    private func copyApp() throws -> URL {
        let volume = folder.appendingPathComponent("volume")
        let copy = folder.appendingPathComponent(appName + ".app")
        try FileManager.default.createDirectory(at: volume, withIntermediateDirectories: true)
        let result = run("/usr/bin/hdiutil", ["attach", image.path, "-mountpoint", volume.path, "-nobrowse", "-noautoopen", "-readonly", "-quiet"])
        guard result.status == 0 else {
            NSLog("The disk image did not open: %@", result.error)
            throw UpdateFailure.other
        }
        defer { _ = run("/usr/bin/hdiutil", ["detach", volume.path, "-force", "-quiet"]) }
        try FileManager.default.copyItem(at: volume.appendingPathComponent(appName + ".app"), to: copy)
        return copy
    }
}

/** Returns the script that opens the app after the end of its process. */
func relaunchScript() throws -> String {
    guard let url = Bundle.main.url(forResource: "relaunch", withExtension: "sh") else {
        throw UpdateFailure.other
    }
    return try String(contentsOf: url, encoding: .utf8)
}

/** Starts the script that opens the app with the same arguments when this process ends. */
func openAfterExit(script: String) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", script, "relaunch", String(getpid()), Bundle.main.bundleIdentifier ?? "", "back", Bundle.main.bundlePath]
        + CommandLine.arguments.dropFirst()
    process.currentDirectoryURL = URL(fileURLWithPath: "/")
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
}
