/**
 * @see https://developer.apple.com/documentation/foundation/filemanager/removeitem(atpath:)
 * @see https://github.com/tw93/Mole/blob/main/lib/clean/user.sh
 */
import Foundation

/** Folder of the user with the deleted files. */
private let trash = home + "/.Trash"

/** Files that are deleted forever after a question. */
struct Erasure {
    enum Kind: Equatable {
        case trash
        /** One item of the Trash. */
        case trashItem(name: String)
        case cargoSources
        /** Installed packages of a project. */
        case dependencies(project: String)
    }

    let kind: Kind
    let size: Int64
    /** Items that the user has seen. What appears later stays. */
    let paths: [String]
}

/** Tells whether an item may be deleted: it lies right in the Trash or it is a real folder that nobody uses. */
private func isErasable(_ path: String, _ kind: Erasure.Kind) -> Bool {
    switch kind {
    case .trash, .trashItem: return (path as NSString).deletingLastPathComponent == trash && ![".", ".."].contains((path as NSString).lastPathComponent)
    case .cargoSources: return isDeletable(path) && !Activity.read().runs(["cargo", "rustc", "rust-analyzer"])
    case .dependencies: return (path as NSString).lastPathComponent == "node_modules" && isDeletable(path) && !isProjectInUse((path as NSString).deletingLastPathComponent)
    }
}

/** Deletes the items forever and tells whether nothing of them is left. */
func erase(_ erasure: Erasure) -> Bool {
    for path in erasure.paths where isErasable(path, erasure.kind) {
        try? FileManager.default.removeItem(atPath: path)
    }
    return !erasure.paths.contains { (try? FileManager.default.attributesOfItem(atPath: $0)) != nil }
}

/** Lists the items in the Trash of the home folder, nil when it is closed. */
func trashItems() -> [String]? {
    (try? FileManager.default.contentsOfDirectory(atPath: trash))?.filter { $0 != ".DS_Store" }.map { trash + "/" + $0 }
}

/**
 * Collects the items of the Trash.
 *
 * - counts the Trash of the home folder, not of the other disks
 * - shows all items, the largest first
 */
func collectTrash() -> Report {
    var report = Report()
    guard let paths = trashItems() else {
        let isMissing = folderState(trash) == .missing
        report.state = isMissing ? nil : .closed
        report.verdict = isMissing ? nothing : noAccess
        report.size = isMissing ? 0 : nil
        return report
    }
    let sizes = diskUsage(paths)
    let total = sizes.values.reduce(0, +)
    report.size = total
    report.verdict = paths.isEmpty ? nothing : formatSize(total)
    guard !paths.isEmpty else {
        return report
    }
    report.erasure = Erasure(kind: .trash, size: total, paths: paths)
    report.rows = paths.map { Row(title: ($0 as NSString).lastPathComponent, value: formatSize(sizes[$0] ?? 0), size: sizes[$0] ?? 0, erasure: Erasure(kind: .trashItem(name: ($0 as NSString).lastPathComponent), size: sizes[$0] ?? 0, paths: [$0])) }.sorted { $0.size! > $1.size! }
    return report
}

extension Erasure {
    /** Name of the button that deletes the files. */
    var label: String {
        kind == .trash ? tr("Empty Trash", "Ачысціць Сметніцу", "Очистить Корзину") : tr("Delete", "Выдаліць", "Удалить")
    }

    /** Question before the deletion. */
    var title: String {
        switch kind {
        case .trash: return tr("Empty the Trash?", "Ачысціць Сметніцу?", "Очистить Корзину?")
        case .trashItem(let name): return tr("Delete \(name) forever?", "Выдаліць «\(name)» назаўсёды?", "Удалить «\(name)» навсегда?")
        case .cargoSources: return tr("Delete Cargo sources?", "Выдаліць зыходнікі Cargo?", "Удалить исходники Cargo?")
        case .dependencies: return tr("Delete project dependencies?", "Выдаліць залежнасці праекта?", "Удалить зависимости проекта?")
        }
    }

    /** Consequences of the deletion. */
    var message: String {
        let size = formatSize(size)
        switch kind {
        case .trash:
            return tr("\(plural(paths.count, "item", "items")), \(size), will be deleted forever.", "Назаўсёды выдаліцца \(count(paths.count, "аб’ект", "аб’екты", "аб’ектаў")), \(size).", "Навсегда удалится \(count(paths.count, "объект", "объекта", "объектов")), \(size).")
        case .trashItem:
            return tr("This frees \(size). It cannot be undone.", "Вызваліцца \(size). Адмяніць выдаленне нельга.", "Освободится \(size). Отменить удаление нельзя.")
        case .cargoSources:
            return tr("This frees \(size). Your Rust projects may not build without internet until Cargo downloads the sources again.", "Вызваліцца \(size). Без інтэрнэту праекты на Rust могуць не сабрацца, пакуль Cargo не спампуе зыходнікі зноў.", "Освободится \(size). Без интернета проекты на Rust могут не собраться, пока Cargo не скачает исходники снова.")
        case .dependencies(let project):
            return tr("This frees \(size) in \(project). The project will not run until you install its dependencies again. Your code stays.", "У \(project) вызваліцца \(size). Праект не запусціцца, пакуль вы не ўсталюеце залежнасці зноў. Код застанецца.", "В \(project) освободится \(size). Проект не запустится, пока вы не установите зависимости снова. Код останется.")
        }
    }

    /** Text after a deletion that has left something. */
    var failure: (title: String, message: String) {
        switch kind {
        case .trash:
            return (tr("The Trash was not fully emptied", "Сметніца ачышчана не цалкам", "Корзина очищена не полностью"), tr("Some items are locked or in use. Try to empty the Trash in Finder.", "Частка файлаў абаронена або занята. Паспрабуйце ачысціць Сметніцу ў Finder.", "Часть файлов защищена или занята. Попробуйте очистить Корзину в Finder."))
        case .trashItem(let name):
            return (tr("\(name) was not deleted", "Не ўдалося выдаліць «\(name)»", "Не удалось удалить «\(name)»"), tr("It is locked or in use. Try to delete it in Finder.", "Файл абаронены або заняты. Паспрабуйце выдаліць яго ў Finder.", "Файл защищён или занят. Попробуйте удалить его в Finder."))
        case .cargoSources:
            return (tr("Cargo sources were not fully deleted", "Зыходнікі Cargo выдалены не цалкам", "Исходники Cargo удалены не полностью"), tr("Cargo may be running. Try again when it ends.", "Магчыма, Cargo зараз працуе. Паўтарыце пазней.", "Возможно, Cargo сейчас работает. Повторите позже."))
        case .dependencies(let project):
            return (tr("Project dependencies were not fully deleted", "Залежнасці праекта выдалены не цалкам", "Зависимости проекта удалены не полностью"), tr("Something may be running in \(project). Stop it and try again.", "Магчыма, у \(project) нешта запушчана. Спыніце гэта і паўтарыце.", "Возможно, в \(project) что-то запущено. Остановите это и повторите."))
        }
    }
}

extension Model {
    /**
     * Deletes the files that the user has agreed to delete.
     *
     * - waits for its turn after the other heavy work
     * - tells when something is left
     * - collects the changed sections and the size of the disk again
     */
    func startErasing(_ erasure: Erasure) {
        guard !isCleaning, !Updates.shared.isInstalling else {
            return
        }
        isCleaning = true
        queue.addOperation {
            let isDone = erase(erasure)
            DispatchQueue.main.async {
                self.isCleaning = false
                if !isDone {
                    self.question = .erasureFailure(erasure)
                }
                for index in sections.indices where index == 0 || sections[index].name.en == trashPhrase.en && [self.reports[index]?.erasure?.kind].contains(.trash) || self.reports[index]?.erasure?.kind == erasure.kind || self.reports[index]?.rows.contains(where: { $0.erasure?.kind == erasure.kind }) == true {
                    self.reload(index)
                }
            }
        }
    }
}
