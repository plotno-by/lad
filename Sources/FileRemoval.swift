/**
 * @see https://github.com/Lcharvol/MacSift
 * @see https://github.com/bysiber/cleardisk
 * @see https://ss64.com/mac/tmutil.html
 * @see https://docs.docker.com/reference/cli/docker/image/rm/
 * @see https://ss64.com/mac/lsof.html
 */
import Foundation

/** Where a removed file comes from, which sets the check before the removal and the text of the question. */
enum FileOrigin: Equatable {
    /** File of the user or of an app. */
    case file
    /** Extra copies of a file that stays. */
    case copies(of: String)
    /** Caches of a program. */
    case cache
    /** Temporary files and logs. */
    case junk
    case build
    case deviceBackup
    case messages
    case mail
    case simulators
    case archives
    case deviceFiles
    /** Snapshot of the disk with its date in the form of tmutil. */
    case snapshot(String)
    /** Docker image by its name or number. */
    case image(String)

    /** Tells that the item cannot go to the Trash. */
    var isForever: Bool {
        switch self {
        case .snapshot, .image: return true
        default: return false
        }
    }
}

/** File that holds everything that Docker keeps. */
private let dockerDisk = "/com.docker.docker/Data/"

extension Removal {
    /** Makes the removal of one file or folder. */
    static func item(_ path: String, _ origin: FileOrigin, size: Int64, title: String? = nil, app: String? = nil) -> Removal {
        Removal(kind: .file(origin), title: title ?? (path as NSString).lastPathComponent, size: formatSize(size), paths: [path], app: app)
    }

    /** Tells what the user loses with the files. */
    func consequence(_ origin: FileOrigin) -> String {
        let free = "To free \(size), empty the Trash afterwards."
        switch origin {
        case .file where paths[0].contains(dockerDisk): return "All images, containers and volumes of Docker are in this file, and Docker will lose them. " + free
        case .file where paths[0].hasPrefix(home + "/Library/"): return "This file belongs to an app. The app may stop working, lose data or download the file again. " + free
        case .file: return free
        case .copies(let kept): return "One copy stays:\n\(shortPath(kept))\n\nThese go to the Trash:\n" + paths.map(shortPath).joined(separator: "\n")
        case .cache: return "The program will create it again when it needs it. " + free
        case .junk: return "Apps create such files again when they need them. " + free
        case .build: return "The next build of the project will take longer. Your code stays. " + free
        case .deviceBackup: return "Without this backup you will not be able to restore the device from this Mac. " + free
        case .messages: return "Photos, videos and files in your chats will no longer open on this Mac. " + free
        case .mail: return "All letters and attachments of Mail on this Mac. Mail downloads letters from your mail servers again, but the letters kept only on this Mac will disappear. " + free
        case .simulators: return "All simulators with their apps and data. " + free
        case .archives: return "You will no longer be able to read the crash reports of these versions or export them again. " + free
        case .deviceFiles: return "Xcode will create them again when you connect the device. " + free
        case .snapshot: return "You will not be able to return files from this snapshot."
        case .image: return "Docker will have to download or build it again."
        }
    }
}

/** Finds the program that holds one of the files, or a file inside them, open. An empty name means that the program is unknown. */
private func holder(_ paths: [String]) -> String? {
    var program = ""
    for line in run("/usr/sbin/lsof", ["-nPw", "-u", String(getuid()), "-Fcn"]).output.split(separator: "\n") {
        if line.hasPrefix("c") {
            program = String(line.dropFirst())
        } else if line.hasPrefix("n"), paths.contains(where: { line.dropFirst() == $0 || line.dropFirst().hasPrefix($0 + "/") }) {
            return program
        }
    }
    return nil
}

/** Checks right before the removal that nobody uses the files, and returns the reason to leave them. */
private func obstacle(_ paths: [String], _ origin: FileOrigin) -> RemovalFailure? {
    switch origin {
    case .cache:
        let kind = cachesKind()
        let activity = Activity.read()
        let isFree = paths.filter(isDeletable).allSatisfy { kind.isUnused($0, activity) }
        return isFree ? nil : .used(by: cacheItems(activity).first { !Set($0.paths).isDisjoint(with: paths) }?.user ?? "")
    case .junk:
        let activity = Activity.read()
        return paths.allSatisfy { path in commonKinds().contains { $0.paths.contains(path) && $0.isUnused(path, activity) } } ? nil : .used(by: "")
    case .build:
        return paths.allSatisfy { isUnusedBuild($0, .read()) } ? nil : .used(by: "")
    case .copies(let kept):
        let hash = fileHash(kept)
        return hash != nil && !paths.contains(kept) && paths.allSatisfy { fileHash($0) == hash } ? holder(paths).map { .used(by: $0) } : .changed
    default:
        return holder(paths).map { .used(by: $0) }
    }
}

/** Deletes a snapshot of Time Machine, with the password of an administrator when macOS asks for it. */
private func deleteSnapshot(_ date: String) -> RemovalFailure? {
    guard date.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}$", options: .regularExpression) != nil else {
        return .unknown
    }
    func isLeft() -> Bool {
        run("/usr/bin/tmutil", ["listlocalsnapshots", "/"], timeout: 15).output.contains(date)
    }
    _ = run("/usr/bin/tmutil", ["deletelocalsnapshots", date])
    guard isLeft() else {
        return nil
    }
    if runAsAdministrator(["/usr/bin/tmutil deletelocalsnapshots " + date], prompt: "\(appName) wants to delete a snapshot.") == .cancelled {
        return .cancelled
    }
    return isLeft() ? .unknown : nil
}

/** Deletes a Docker image. Docker refuses it while a container uses the image. */
private func deleteImage(_ name: String) -> RemovalFailure? {
    guard let docker = dockerCommand() else {
        return .unknown
    }
    let result = run(docker, ["image", "rm", name])
    return result.status == 0 ? nil : result.error.contains("container") ? .container : .unknown
}

/**
 * Removes the files of a line and returns the reason when they stay.
 *
 * - checks that nobody uses them now
 * - moves them to the Trash, or deletes forever what cannot go there
 * - leaves an empty folder for Messages, which expects it
 */
func removeFiles(_ removal: Removal, _ origin: FileOrigin) -> RemovalFailure? {
    switch origin {
    case .snapshot(let date): return deleteSnapshot(date)
    case .image(let name): return deleteImage(name)
    default: break
    }
    let paths = removal.paths.filter { FileManager.default.fileExists(atPath: $0) }
    if let failure = obstacle(paths, origin) {
        return failure
    }
    guard moveToTrash(paths) else {
        return .unknown
    }
    if origin == .messages {
        paths.forEach { try? FileManager.default.createDirectory(atPath: $0, withIntermediateDirectories: false) }
    }
    return nil
}
