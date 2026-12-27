/**
 * @see https://developer.apple.com/documentation/swiftui/foreach
 */
import SwiftUI

/** One section of a panel: its title and its state, and when it is open, the advice and the rows. */
struct SectionView: View {
    let kind: SectionKind
    let report: Report?
    let isLoading: Bool
    /** Tells that the button of the report is being carried out. */
    let isActing: Bool
    let isOpen: Bool
    let hidesPersonal: Bool
    let excluded: Set<String>
    let openedRows: Set<String>
    let toggle: () -> Void
    let press: () -> Void
    let toggleExclusion: (Row) -> Void
    let toggleRow: (String) -> Void
    let allow: (Access) -> Void
    let openSettings: () -> Void
    /** Title of the row whose process is explained. */
    let explained: String?
    let explain: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            if isShowingAll, hasDetails {
                details
            }
        }
    }

    /** Tells that nothing but the progress is shown. */
    private var isWaiting: Bool {
        isLoading && (report == nil || kind.buttonPhrase?.text != nil || isActing)
    }

    /** Tells that the details give way to the progress. A section that is always open keeps them and its height. */
    private var isHidingDetails: Bool {
        isWaiting && !kind.isFixed
    }

    private var rows: [Row] {
        isHidingDetails ? [] : report?.rows ?? []
    }

    private var isBad: Bool {
        !isWaiting && report?.isBad == true
    }

    private var isShowingAll: Bool {
        kind.isFixed || isOpen
    }

    /** Tells whether the section has more to show than its state. */
    private var hasDetails: Bool {
        !isHidingDetails && (note != nil || !rows.isEmpty || report?.tip != nil || report?.notice != nil)
    }

    /** Text above the rows, or the introduction until the first check starts. */
    private var note: String? {
        report == nil && !isHidingDetails ? kind.introPhrase?.text : report?.note
    }

    /** Extra space between the rows and the text next to them. */
    private var textGap: CGFloat {
        rows.isEmpty ? 0 : SectionStyle.textGap
    }

    /** Space under the details, which depends on whether the last line holds a button. */
    private var bottomPadding: CGFloat {
        !rows.isEmpty && report?.access != nil && report?.notice == nil ? SectionStyle.buttonBottom : SectionStyle.detailsBottom
    }

    /** Tells whether a click opens and closes the section. */
    private var folds: Bool {
        !kind.isFixed && hasDetails
    }

    /** Tells that there is nothing to look at. */
    private var isQuiet: Bool {
        isWaiting || report?.state == .unchecked || report?.state == .closed || report?.state == .empty || (kind.purpose == .space && rows.isEmpty)
    }

    /** Tells that the open section shows its state in the rows, or in the value of its only row. */
    private var isStateInRows: Bool {
        isShowingAll && !isWaiting && (report?.isVerdictInRows == true || (rows.count == 1 && rows[0].value == report?.verdict))
    }

    /** Tells that the state calls for attention. */
    private var isAdvising: Bool {
        report?.state == .advising || report?.state == .limited
    }

    private var state: String {
        if isWaiting {
            return isActing ? tr("Starting, this may take a couple of minutes…", "Запускаю, гэта можа заняць пару хвілін…", "Запускаю, это может занять пару минут…") : tr("Checking…", "Правяраю…", "Проверяю…")
        }
        return isStateInRows ? "" : report?.verdict ?? ""
    }

    /** Mark of the state, nil when the state only informs. */
    private var mark: Mark? {
        if isLoading {
            return Mark(symbol: "")
        }
        if isStateInRows {
            return nil
        }
        if isBad {
            return .problem
        }
        if isAdvising {
            return .advice
        }
        return report != nil && report?.state == nil && kind.purpose == .health ? .good : nil
    }

    private var head: some View {
        SectionHead(
            title: kind.title, state: state, mark: mark, color: isBad ? Palette.warning : isQuiet ? Palette.muted : Palette.text,
            hasEqualDigits: report?.size != nil, folds: folds, isOpen: isOpen, buttons: headButtons, toggle: toggle)
    }

    private var headButtons: [SectionButton] {
        var buttons: [SectionButton] = []
        if !isWaiting, rows.isEmpty, let access = report?.access {
            buttons.append(accessButton(access))
        }
        if !isWaiting, let label = report?.action?.label ?? kind.buttonPhrase?.text {
            buttons.append(SectionButton(label: label, action: press))
        }
        if kind.settings != nil, !isWaiting, !rows.isEmpty || report?.notice != nil {
            buttons.append(SectionButton(label: tr("Open settings", "Адкрыць налады", "Открыть настройки"), action: openSettings))
        }
        return buttons
    }

    /** Opens the step of the access wizard for one permission. */
    private func accessButton(_ access: Access) -> SectionButton {
        SectionButton(label: tr("Allow…", "Дазволіць…", "Разрешить…")) { allow(access) }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: SectionStyle.lineGap) {
            if let tip = report?.tip {
                Tip(text: tip).padding(.bottom, textGap)
            }
            if let note {
                Note(text: note).padding(.bottom, textGap)
            }
            ForEach(rows) { row in
                line(row)
                if let key = row.keys.first, openedRows.contains(key) {
                    ForEach(row.children) { line($0, parent: row).padding(.leading, SectionStyle.inset) }
                }
            }
            if !rows.isEmpty, let access = report?.access {
                HStack(spacing: SectionStyle.columnGap) {
                    Note(text: access.gap)
                        .padding(.vertical, SectionStyle.buttonTextPadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    accessButton(access)
                }
            }
            if let notice = report?.notice {
                Note(text: notice).padding(.top, textGap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SectionStyle.inset)
        .padding(.bottom, bottomPadding)
    }

    /** Draws a row, with the exclusion of its parent when it has one. */
    private func line(_ row: Row, parent: Row? = nil) -> some View {
        let isInherited = parent?.isExcluded(in: excluded) ?? false
        let key = row.keys.first ?? ""
        return RowView(
            row: row, isExcluded: isInherited || row.isExcluded(in: excluded), isInherited: isInherited, isHidden: hidesPersonal && row.personal,
            isShowingChildren: openedRows.contains(key), isExplained: explained == row.title,
            valueColor: valueColor(row), hasEqualDigits: kind.purpose == .space || kind.hasEqualDigits, barColor: kind.isCleanable ? Palette.cleanable : Palette.bar,
            largestSize: largestSize, values: rows.map(\.value),
            explain: { explain(row.title) }, toggleExclusion: { toggleExclusion(row) }, toggleChildren: { toggleRow(key) })
    }

    /** Color of a value: a problem, an advice or plain text. A row with a measurement takes the color of the section state. */
    private func valueColor(_ row: Row) -> Color {
        guard row.warning else {
            return Palette.text
        }
        if row.measurement != nil {
            return isBad ? Palette.warning : Palette.advice
        }
        return isBad ? Palette.warning : isAdvising ? Palette.advice : Palette.text
    }

    private var largestSize: Int64 {
        max(rows.compactMap(\.size).max() ?? 1, 1)
    }
}
