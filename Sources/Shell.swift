/**
 * @see https://developer.apple.com/documentation/foundation/process
 * @see https://developer.apple.com/documentation/foundation/nslock
 */
import Foundation

/** Name of the app as macOS shows it. */
let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Lad"

/** Tells that this is the development version, which must not interfere with the installed one. */
let isDevelopment = Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true

/** Result of a finished command. */
struct ShellResult {
    let output: String
    let error: String
    let status: Int32
}

/** Commands that the app is running. */
enum Commands {
    private static let lock = NSLock()
    private static var running = Set<Process>()
    /** Tells that new commands do not start any more. */
    private static var isStopped = false

    /** Starts a command and remembers it, or throws an error after the stop. */
    static func start(_ process: Process) throws {
        try lock.withLock {
            guard !isStopped else {
                throw CancellationError()
            }
            try process.run()
            running.insert(process)
        }
    }

    /** Forgets a finished command. */
    static func finish(_ process: Process) {
        _ = lock.withLock { running.remove(process) }
    }

    /** Ends the running commands and does not let new ones start. */
    static func stop() {
        lock.withLock {
            isStopped = true
            running.forEach { $0.terminate() }
        }
    }
}

/**
 * Runs a command and returns its output.
 *
 * - starts the executable with the arguments, and with UTF-8 so that it does not replace the letters of file names
 * - stops it when the timeout passes
 * - reads both output streams until they close
 */
func run(_ path: String, _ arguments: [String], timeout: Double = 60) -> ShellResult {
    let process = Process()
    let output = Pipe()
    let error = Pipe()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.environment = ProcessInfo.processInfo.environment.merging(["LC_CTYPE": "UTF-8"]) { $1 }
    process.standardOutput = output
    process.standardError = error
    process.standardInput = FileHandle.nullDevice
    do {
        try Commands.start(process)
    } catch {
        return ShellResult(output: "", error: error.localizedDescription, status: -1)
    }
    let stop = DispatchWorkItem { process.terminate() }
    DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: stop)
    var errorData = Data()
    let group = DispatchGroup()
    DispatchQueue.global().async(group: group) {
        errorData = error.fileHandleForReading.readDataToEndOfFile()
    }
    let outputData = output.fileHandleForReading.readDataToEndOfFile()
    group.wait()
    process.waitUntilExit()
    Commands.finish(process)
    stop.cancel()
    return ShellResult(
        output: String(decoding: outputData, as: UTF8.self),
        error: String(decoding: errorData, as: UTF8.self),
        status: process.terminationStatus)
}

/** Returns the disk space used by a file or a folder, or nil when it cannot be read. */
func diskUsage(_ path: String) -> Int64? {
    let result = run("/usr/bin/du", ["-skx", path], timeout: 120)
    guard let first = result.output.split(separator: "\t").first, let size = Int64(first) else {
        return nil
    }
    return size * 1024
}

/** Returns the disk space used by each of several files and folders. */
func diskUsage(_ paths: [String]) -> [String: Int64] {
    guard !paths.isEmpty else {
        return [:]
    }
    let lines = run("/usr/bin/du", ["-skx"] + paths, timeout: 120).output.split(separator: "\n").map { $0.split(separator: "\t", maxSplits: 1) }
    return Dictionary(
        lines.compactMap { line in line.count == 2 ? Int64(line[0]).map { (String(line[1]), $0 * 1024) } : nil }, uniquingKeysWith: +)
}
