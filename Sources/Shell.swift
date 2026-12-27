/**
 * @see https://developer.apple.com/documentation/foundation/process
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

/**
 * Runs a command and returns its output.
 *
 * - starts the executable with the arguments
 * - stops it when the timeout passes
 * - reads both output streams until they close
 */
func run(_ path: String, _ arguments: [String], timeout: Double = 60) -> ShellResult {
    let process = Process()
    let output = Pipe()
    let error = Pipe()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardOutput = output
    process.standardError = error
    process.standardInput = FileHandle.nullDevice
    do {
        try process.run()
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
