/**
 * @see https://developer.apple.com/documentation/foundation/userdefaults
 */
import Foundation

/** Reads the keys of the items that the cleaning skips: paths, or names with a prefix of their kind. */
func excludedKeys() -> Set<String> {
    Set(UserDefaults.standard.stringArray(forKey: "excluded") ?? [])
}

/** Tells whether one path lies inside another. */
private func isInside(_ path: String, _ folder: String) -> Bool {
    folder.hasPrefix("/") && path.hasPrefix(folder + "/")
}

/** Returns the excluded keys that protect an item: its own, those of its folders and those of its contents. */
func protectingKeys(_ key: String, in excluded: Set<String>) -> Set<String> {
    excluded.filter { $0 == key || isInside(key, $0) || isInside($0, key) }
}

extension Row {
    /** Tells whether every item of the row is excluded. */
    func isExcluded(in excluded: Set<String>) -> Bool {
        !keys.isEmpty && !excluded.isEmpty && keys.allSatisfy { !protectingKeys($0, in: excluded).isEmpty }
    }
}
