/**
 * @see https://github.com/objective-see/DumpBTM/blob/19ba38005242afe07ba6e66c29f65663fa9b9917/library/dumpBTM.m
 * @see https://developer.apple.com/documentation/servicemanagement/smappservice
 */
import Foundation

/** Folder where macOS keeps the list of the items that work in the background. */
private let listFolder = "/private/var/db/com.apple.backgroundtaskmanagement"

/** Owner of the services that work for all users, as macOS writes it in the names of the files. */
private let systemOwner = "FFFFEEEE-DDDD-CCCC-BBBB-AAAAFFFFFFFE"

/** Item in the list of macOS, which its settings show under the login items. */
struct BackgroundItem {
    /** Kind of an item, the numbers of macOS without the mark of the old kind. */
    enum Kind: Int {
        case app = 2
        case loginHelper = 4
        case agent = 8
        case daemon = 16
    }

    let kind: Kind
    /** Label of a service or identifier of an app. */
    let label: String
    let name: String
    let developer: String
    /** Path of the property list or of the app, or a path inside the app that contains the item. */
    let path: String
    /** Identifier of the app that contains the item. */
    let container: String?
    /** Identifiers of the apps that the item works for. */
    let owners: [String]
    /** Tells that the item starts by itself. */
    let isEnabled: Bool
    /** Tells that the user has not turned the item off in the settings. */
    let isAllowed: Bool
}

/** Archive of macOS whose objects refer to each other by number. */
private struct Archive {
    let objects: [Any]

    init?(_ path: String) {
        guard let objects = NSDictionary(contentsOfFile: path)?["$objects"] as? [Any] else {
            return nil
        }
        self.objects = objects
    }

    /** Follows a reference. Only its description tells the number, because its type is not public. */
    private func object(_ reference: Any?) -> Any? {
        guard let reference else {
            return nil
        }
        let text = String(describing: reference)
        guard text.contains("CFKeyedArchiverUID"), let start = text.range(of: "value = ")?.upperBound,
            let index = Int(text[start...].prefix { $0.isNumber }), objects.indices.contains(index)
        else {
            return reference
        }
        return objects[index]
    }

    /** Reads a text or an address, empty when there is none. */
    func text(_ reference: Any?) -> String {
        let found = object(reference)
        if let address = found as? [String: Any], let relative = address["NS.relative"] {
            return text(relative)
        }
        let text = found as? String ?? ""
        return text == "$null" ? "" : text
    }

    func list(_ reference: Any?) -> [String] {
        ((object(reference) as? [String: Any])?["NS.objects"] as? [Any] ?? []).map(text)
    }

    func number(_ reference: Any?) -> Int {
        (object(reference) as? NSNumber)?.intValue ?? 0
    }
}

/**
 * Reads the list of macOS, or returns nil without the full disk access.
 *
 * - takes the newest format of the list, because macOS leaves the older files in place
 * - reads the items of the user and the items that work for all users
 */
func readBackgroundItems() -> [BackgroundItem]? {
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: listFolder) else {
        return nil
    }
    let files = names.compactMap { name -> (version: Int, owner: String, name: String)? in
        let parts = name.replacingOccurrences(of: ".btm", with: "").split(separator: "-", maxSplits: 2).map(String.init)
        guard name.hasSuffix(".btm"), parts.count == 3, let version = Int(parts[1].dropFirst()) else {
            return nil
        }
        return (version, parts[2], name)
    }
    guard let newest = files.map(\.version).max(), let user = userIdentifier() else {
        return nil
    }
    let archives = files.filter { $0.version == newest && [user, systemOwner].contains($0.owner) }.compactMap { Archive(listFolder + "/" + $0.name) }
    guard !archives.isEmpty else {
        return nil
    }
    return archives.flatMap { archive in
        archive.objects.compactMap { object -> BackgroundItem? in
            guard let record = object as? [String: Any], record["disposition"] != nil, let kind = BackgroundItem.Kind(rawValue: archive.number(record["type"]) & 0xFFFF) else {
                return nil
            }
            func identifier(_ key: String) -> String {
                let parts = archive.text(record[key]).split(separator: ".", maxSplits: 1)
                return parts.count == 2 && Int(parts[0]) != nil ? String(parts[1]) : ""
            }
            let path = archive.text(record["url"])
            let state = archive.number(record["disposition"])
            return BackgroundItem(
                kind: kind, label: identifier("identifier"), name: archive.text(record["name"]), developer: archive.text(record["developerName"]),
                path: URL(string: path).flatMap { $0.isFileURL ? $0.path : nil } ?? path, container: identifier("container").isEmpty ? nil : identifier("container"),
                owners: archive.list(record["associatedBundleIdentifiers"]), isEnabled: state & 1 != 0, isAllowed: state & 2 != 0)
        }
    }
}

/** Returns the identifier under which macOS knows the user. */
private func userIdentifier() -> String? {
    typealias Finder = @convention(c) (uid_t, UnsafeMutablePointer<UInt8>) -> Int32
    guard let address = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "mbr_uid_to_uuid") else {
        return nil
    }
    var bytes = [UInt8](repeating: 0, count: 16)
    return unsafeBitCast(address, to: Finder.self)(getuid(), &bytes) == 0 ? NSUUID(uuidBytes: bytes).uuidString : nil
}
