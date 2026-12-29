/**
 * @see https://github.com/momenbasel/PureMac/blob/453a7568f64d0987dfdd44c3d1c945f36fb1800e/PureMac/Views/Components/CleanupReviewSheet.swift
 * @see https://github.com/tw93/Mole/blob/main/lib/clean/user.sh
 */
import Foundation

/** Kind of files that the user can choose for the cleaning. */
enum CleanPart: String, CaseIterable, Identifiable {
    case junk
    case leftovers
    case builds
    case caches
    case trash
    case cargoSources
    case dependencies
    case dockerImages
    case deviceFiles
    case duplicates

    var id: String { rawValue }

    /** Kinds that the automatic cleaning deletes and that are marked in the question before the cleaning. */
    static let standard: Set<CleanPart> = [.junk, .leftovers, .caches]

    /** English name of the section that shows the files. */
    private var sectionName: String {
        switch self {
        case .junk: return cleanablePhrase.en
        case .leftovers: return "Leftovers"
        case .builds, .dependencies: return buildsPhrase.en
        case .caches, .cargoSources: return cachesPhrase.en
        case .trash: return trashPhrase.en
        case .dockerImages: return "Docker images"
        case .deviceFiles: return "Xcode files"
        case .duplicates: return "Duplicates"
        }
    }

    /** Index of the section that shows the files. */
    var section: Int {
        sections.firstIndex { $0.name.en == sectionName }!
    }

    var title: String {
        switch self {
        case .cargoSources: return tr("Cargo sources", "Зыходнікі Cargo", "Исходники Cargo")
        case .dependencies: return tr("Project dependencies", "Залежнасці праектаў", "Зависимости проектов")
        case .deviceFiles: return tr("Xcode device files", "Файлы прылад Xcode", "Файлы устройств Xcode")
        default: return sections[section].title
        }
    }

    /** Tells whether a row of the section belongs to the kind. */
    fileprivate func includes(_ row: Row) -> Bool {
        switch self {
        case .junk, .builds, .caches: return !row.isKept
        case .cargoSources: return row.erasure?.kind == .cargoSources
        case .dependencies: if case .dependencies = row.erasure?.kind { return true } else { return false }
        case .deviceFiles: return row.removal?.kind == .file(.deviceFiles)
        case .leftovers, .dockerImages, .duplicates: return row.removal != nil && !row.isKept
        case .trash: return row.erasure != nil
        }
    }
}

/** Files that one cleaning deletes. */
struct CleanOrder {
    /** Kinds whose files the cleaning lists again by itself. */
    var parts: Set<CleanPart>
    /** Items for the Trash that the user has seen. */
    var removals: [Removal] = []
    /** Items to delete forever that the user has seen. */
    var erasures: [Erasure] = []

    /**
     * Makes the order of the automatic cleaning.
     *
     * - takes the leftovers only after the user has agreed to it in the question of the automatic cleaning
     */
    static func automatic(withLeftovers: Bool) -> CleanOrder {
        let excluded = excludedKeys()
        return CleanOrder(
            parts: CleanPart.standard.subtracting([.leftovers]),
            removals: withLeftovers ? collectLeftovers().rows.filter { !$0.isExcluded(in: excluded) }.compactMap(\.removal) : [])
    }
}

/** Numbers by which the disk knows the items, the same after a move to the Trash. */
private func fileNumbers(_ paths: [String]) -> [String: Int] {
    paths.reduce(into: [:]) { $0[$1] = (try? FileManager.default.attributesOfItem(atPath: $1))?[.systemFileNumber] as? Int }
}

/**
 * Carries out the order and returns the size of what is cleaned.
 *
 * - moves the leftovers first, because the caches and the logs can lie in the same folders
 * - empties the Trash last, together with what this cleaning has moved there
 * - skips what the user has excluded since the question
 */
func clean(_ order: CleanOrder, while isAllowed: () -> Bool = { true }) -> Int64 {
    var cleaned: Int64 = 0
    func isFree(_ paths: [String]) -> Bool {
        let excluded = excludedKeys()
        return isAllowed() && paths.allSatisfy { protectingKeys($0, in: excluded).isEmpty }
    }
    func measure(_ paths: [String], _ work: () -> Void) {
        let size = diskUsage(paths).values.reduce(0, +)
        work()
        cleaned += max(0, size - diskUsage(paths.filter(FileManager.default.fileExists)).values.reduce(0, +))
    }
    let moved = Set(fileNumbers(order.removals.flatMap(\.paths)).values)
    for removal in order.removals where isFree(removal.paths) {
        measure(removal.paths) { _ = remove(removal) }
    }
    cleaned += deleteKinds(order.parts, while: isAllowed)
    for erasure in order.erasures where erasure.kind != .trash && isFree(erasure.paths) {
        measure(erasure.paths) { _ = erase(erasure) }
    }
    if let erasure = order.erasures.first(where: { $0.kind == .trash }), isAllowed() {
        measure(erasure.paths) { _ = erase(erasure) }
        let own = fileNumbers(trashItems() ?? []).filter { moved.contains($0.value) }
        _ = erase(Erasure(kind: .trash, size: 0, paths: Array(own.keys)))
    }
    return cleaned
}

extension Model {
    /** Rows with the files of a kind that are not excluded. */
    private func rows(_ part: CleanPart) -> [Row] {
        (reports[part.section]?.rows ?? []).filter { part.includes($0) && !$0.isExcluded(in: excluded) }
    }

    /** Tells that the files of a kind are being looked for. */
    func isCounting(_ part: CleanPart) -> Bool {
        reports[part.section] == nil && (!sections[part.section].isManual || loading.contains(part.section))
    }

    /** Tells that there is something to clean, or that nobody has looked for it yet. */
    func isAvailable(_ part: CleanPart) -> Bool {
        guard let report = reports[part.section] else {
            return true
        }
        return part == .trash ? report.state == nil : !rows(part).isEmpty
    }

    /** Size of the files of a kind, or the reason why it is not known. */
    func amount(_ part: CleanPart) -> String {
        guard let report = reports[part.section] else {
            return isCounting(part) ? tr("Checking…", "Праверка…", "Проверка…") : tr("Not checked", "Не праверана", "Не проверено")
        }
        let rows = rows(part)
        if rows.isEmpty, report.state != nil || report.action != nil {
            return report.verdict
        }
        return part == .dockerImages ? String(rows.count) : formatSize(rows.compactMap(\.size).reduce(0, +))
    }

    /** Makes the order from the kinds that the user has marked and the files that the window shows. */
    func order(_ chosen: Set<CleanPart>) -> CleanOrder {
        var order = CleanOrder(parts: chosen.intersection([.junk, .builds, .caches]))
        for part in CleanPart.allCases where chosen.contains(part) && !order.parts.contains(part) {
            if part == .trash {
                order.erasures.append(reports[part.section]?.erasure ?? Erasure(kind: .trash, size: 0, paths: []))
            } else {
                order.erasures += rows(part).compactMap(\.erasure)
                order.removals += rows(part).compactMap(\.removal)
            }
        }
        return order
    }
}
