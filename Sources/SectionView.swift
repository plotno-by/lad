/**
 * @see https://developer.apple.com/documentation/swiftui/foreach
 */
import SwiftUI

/** Open section: its tables, or its state when there is nothing to put into a table. */
struct SectionView: View {
    let kind: SectionKind
    let report: Report?
    /** Tells that nothing but the progress is shown. */
    let isWaiting: Bool
    /** Tells that the button of the report is being carried out. */
    let isActing: Bool
    /** Lines with the buttons for the work of the whole section. */
    let commands: [Row]
    let context: RowContext

    var body: some View {
        VStack(alignment: .leading, spacing: SectionStyle.lineGap) {
            if !commands.isEmpty {
                table(commands, title: nil)
            }
            if hasStateLine {
                stateLine
            }
            if !isWaiting {
                details
            }
        }
    }

    private var rows: [Row] {
        isWaiting ? [] : report?.rows ?? []
    }

    /** Rows of all tables of the section. */
    private var allRows: [Row] {
        commands + rows.flatMap { $0.isCard ? $0.children : [$0] }
    }

    private var isBad: Bool {
        !isWaiting && report?.isBad == true
    }

    /** Tells that the state stands in its own line, because no table shows it. */
    private var hasStateLine: Bool {
        rows.isEmpty && (commands.isEmpty || report?.access != nil)
    }

    /** Tells that there is nothing to look at. */
    private var isQuiet: Bool {
        isWaiting || report == nil || [.unchecked, .closed, .empty].contains(report?.state) || (kind.purpose == .space && (report?.size ?? 0) == 0)
    }

    private var stateText: String {
        if isWaiting {
            return isActing ? tr("Starting, up to a couple of minutes…", "Запуск, да пары хвілін…", "Запуск, до пары минут…") : tr("Checking…", "Праверка…", "Проверка…")
        }
        return report?.verdict ?? tr("Not checked", "Не праверана", "Не проверено")
    }

    /** Mark of the state, nil when the state only informs. */
    private var mark: Mark? {
        if isWaiting {
            return Mark(symbol: "")
        }
        if isBad {
            return .problem
        }
        if report?.state == .advising || report?.state == .limited {
            return .advice
        }
        return report != nil && report?.state == nil && kind.purpose == .health ? .good : nil
    }

    /** State of a section without rows with its explanation, and the button that gives the missing permission. */
    private var stateLine: some View {
        HStack(spacing: SectionStyle.columnGap) {
            HStack(alignment: .top, spacing: 8) {
                mark
                VStack(alignment: .leading, spacing: 4) {
                    ValueText(text: stateText, color: isBad ? Palette.warning : isQuiet ? Palette.muted : Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if !isWaiting {
                        ForEach([report?.note, report?.notice].compactMap { $0 }, id: \.self) { Note(text: $0) }
                    }
                }
            }
            // Puts the text on the height of the text in the first line of a table.
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isWaiting, let access = report?.access {
                accessButton(access)
            }
        }
    }

    /** Opens the step of the access wizard for one permission. */
    private func accessButton(_ access: Access) -> SectionButton {
        SectionButton(label: tr("Allow…", "Дазволіць…", "Разрешить…")) { context.allow(access) }
    }

    @ViewBuilder private var details: some View {
        if !hasStateLine, let note = report?.note {
            Note(text: note).padding(.vertical, SectionStyle.textPadding)
        }
        let plain = rows.filter { !$0.isCard }
        let excluded = plain.filter { $0.isExcluded(in: context.excluded) }
        let included = plain.filter { !$0.isExcluded(in: context.excluded) }
        if !excluded.isEmpty {
            table(excluded, title: tr("Excluded", "У выключэннях", "В исключениях"))
        }
        if !included.isEmpty {
            table(included, title: excluded.isEmpty ? nil : tr("Included", "У спісе", "В списке"))
        }
        ForEach(rows.filter(\.isCard)) { RowTable(head: $0, rows: $0.children, section: allRows, context: context, largestSize: largestSize) }
        if !rows.isEmpty, let access = report?.access {
            HStack(spacing: SectionStyle.columnGap) {
                Note(text: report?.gap ?? access.gap)
                    .padding(.vertical, SectionStyle.textPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                accessButton(access)
            }
        }
        if !hasStateLine, let notice = report?.notice {
            Note(text: notice).padding(.vertical, SectionStyle.textPadding)
        }
    }

    private func table(_ rows: [Row], title: String?) -> RowTable {
        RowTable(head: title.map { Row(title: $0, value: String(rows.count)) }, rows: rows, section: allRows, context: context, largestSize: largestSize)
    }

    private var largestSize: Int64 {
        max(rows.compactMap(\.size).max() ?? 1, 1)
    }
}
