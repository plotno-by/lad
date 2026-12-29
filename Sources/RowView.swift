/**
 * @see https://developer.apple.com/documentation/swiftui/view/layoutpriority(_:)
 */
import SwiftUI

/** Button of a line apart from the exclusion. */
struct RowAction {
    let label: String
    /** Tells that the action is being carried out. */
    let isWaiting: Bool
    let run: () -> Void
}

/** Work of a whole section. Its button stands in the first line of the section. */
enum SectionCommand {
    /** Opens the page of the macOS settings. */
    case settings
    /** Starts the section or carries out the button of its report. */
    case start(label: String)
    /** Asks to delete the files of the section forever. */
    case erase(Erasure)
    /** Asks to move the items of the section to the Trash. */
    case remove(Removal)

    var label: String {
        switch self {
        case .settings: return tr("Open settings", "Адкрыць налады", "Открыть настройки")
        case .start(let label): return label
        case .erase(let erasure): return erasure.label
        case .remove: return tr("Remove all", "Выдаліць усё", "Удалить всё")
        }
    }
}

extension Row {
    /** Returns what the button of the line does: removes an item, closes a tab, changes the startup, ends a process or starts the work of the section. */
    func action(_ context: RowContext) -> RowAction? {
        func make(_ text: String, _ isWaiting: Bool, _ run: @escaping () -> Void) -> RowAction {
            RowAction(label: text, isWaiting: isWaiting, run: run)
        }
        let remove = tr("Remove", "Выдаліць", "Удалить")
        if let removal, !isExcluded(in: context.excluded) {
            return make(remove, context.isRemoving) { context.remove(removal) }
        }
        if let erasure {
            return make(remove, context.isRemoving) { context.erase(erasure) }
        }
        if let tab {
            return make(tr("Close", "Закрыць", "Закрыть"), context.closing.contains(tab)) { context.close(tab) }
        }
        if let startup, let action = startup.action {
            return make(action == .remove ? tr("Remove", "Прыбраць", "Убрать") : action == .turnOff ? tr("Turn off", "Выключыць", "Выключить") : tr("Restore", "Вярнуць", "Вернуть"), context.changing != nil) { context.changeStartup(startup) }
        }
        if let target {
            return make(tr("Quit", "Завяршыць", "Завершить"), context.ending.contains(target.pid)) { context.quit(target) }
        }
        if let command {
            var isBusy = false
            if case .remove = command {
                isBusy = context.isRemoving
            }
            return make(command.label, isBusy) { context.perform(command) }
        }
        return nil
    }
}

/** Line of a table: the icon and the name with a detail at the left edge, the size, the value and the buttons at the right edge. */
struct RowView: View {
    let row: Row
    /** Tells the lines of two tables apart, because one process can stand in both. */
    let key: String
    let context: RowContext
    let columns: RowColumns
    /** Size that fills the whole bar. */
    let largestSize: Int64
    private let barWidth = 64.0
    /** Smallest width of the column with the values. */
    private let valueWidth = 80.0
    /** Smallest width of the text in a button, which keeps the buttons equal. */
    private let buttonWidth = 56.0
    /** Largest width of the muted text before the value. */
    private var sourceWidth: Double { row.startup == nil ? 200 : 280 }
    /** Radius that makes a personal text unreadable. */
    private let blurRadius = 4.0

    var body: some View {
        HStack(spacing: SectionStyle.columnGap) {
            HStack(spacing: TableStyle.iconGap) {
                if row.app != nil || row.isProcess {
                    ProgramIcon(app: row.app)
                }
                VStack(alignment: .leading, spacing: 0) {
                    name
                    if !row.detail.isEmpty {
                        Note(text: row.detail, size: 12, lineLimit: 2)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let size = row.size, !context.isNarrow {
                bar(size)
            }
            if !row.source.isEmpty {
                Text(row.source).typography(14).foregroundStyle(Palette.muted)
                    .lineLimit(1).truncationMode(.middle).frame(maxWidth: sourceWidth, alignment: .trailing).fixedSize(horizontal: true, vertical: false)
                    .blur(radius: isHidden ? blurRadius : 0)
            }
            if columns.hasValue {
                ValueText(text: row.value, color: isExcluded ? Palette.muted : row.warning ? context.warningColor : Palette.text, hasEqualDigits: context.hasEqualDigits)
                    .fixedSize()
                    .blur(radius: isHidden && !hidesName ? blurRadius : 0)
                    .frame(minWidth: valueWidth, alignment: .trailing)
            }
            if columns.hasExclusion || !columns.actions.isEmpty {
                buttons
            }
        }
        .padding(.horizontal, SectionStyle.boxPadding)
        .padding(.vertical, TableStyle.padding)
        .frame(minHeight: TableStyle.lineHeight)
    }

    private var isExcluded: Bool {
        row.isExcluded(in: context.excluded)
    }

    private var isHidden: Bool {
        context.hidesPersonal && row.personal
    }

    /** Tells that the name is the personal text, not the value. */
    private var hidesName: Bool {
        row.tab != nil || !row.detail.isEmpty || row.value.isEmpty
    }

    private var name: some View {
        HStack(spacing: 4) {
            if row.isPrivate {
                IncognitoMark()
            }
            Text(row.title).typography(14).foregroundStyle(isExcluded ? Palette.muted : Palette.text)
                .lineLimit(1).truncationMode(row.tab == nil ? .middle : .tail)
                .blur(radius: isHidden && hidesName ? blurRadius : 0)
                .help(row.title)
            if let process = row.process {
                ExplanationButton(title: row.title, process: process, isOpen: context.explained == key) { context.explain(key) }
            }
        }
    }

    /** Buttons in their columns. A missing one keeps its place. */
    private var buttons: some View {
        HStack(spacing: SectionStyle.buttonGap) {
            if columns.hasExclusion {
                let (include, exclude) = (tr("Include", "Вярнуць", "Вернуть"), tr("Exclude", "Не ачышчаць", "Не очищать"))
                button(isExcluded ? include : exclude, of: [include, exclude], isShown: !row.keys.isEmpty) { context.toggleExclusion(row) }
            }
            if !columns.actions.isEmpty {
                let action = row.action(context)
                button(action?.label ?? "", of: columns.actions, isShown: action != nil) { action?.run() }
                    .disabled(action?.isWaiting == true)
                    .opacity(action?.isWaiting == true ? 0.5 : 1)
            }
        }
    }

    @ViewBuilder private func button(_ label: String, of labels: Set<String>, isShown: Bool, action: @escaping () -> Void) -> some View {
        let button = Button(action: action) {
            ZStack {
                ForEach(labels.sorted(), id: \.self) { Text($0).hidden() }
                Text(label)
            }
            .frame(minWidth: buttonWidth)
        }
        .buttonStyle(ControlStyle())
        if isShown {
            button.accessibilityLabel(label + ": " + row.title)
        } else {
            button.hidden()
        }
    }

    /** Draws a size as a part of the largest one. */
    private func bar(_ size: Int64) -> some View {
        Capsule().fill(Palette.line).frame(width: barWidth, height: 4)
            .overlay(alignment: .leading) {
                Capsule().fill(context.barColor).frame(width: max(4, barWidth * Double(size) / Double(largestSize)))
            }
            .accessibilityHidden(true)
    }
}
