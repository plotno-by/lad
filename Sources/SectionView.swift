/**
 * @see https://developer.apple.com/documentation/swiftui/foreach
 */
import SwiftUI

/** Open section: its state with its buttons, the advice and the rows. */
struct SectionView: View {
    let kind: SectionKind
    let report: Report?
    let isLoading: Bool
    /** Tells that the button of the report is being carried out. */
    let isActing: Bool
    let hidesPersonal: Bool
    /** Title of the row that the search has found. */
    let found: String?
    let excluded: Set<String>
    let openedRows: Set<String>
    let press: () -> Void
    let toggleExclusion: (Row) -> Void
    let toggleRow: (String) -> Void
    let isRemoving: Bool
    let remove: (Removal) -> Void
    let allow: (Access) -> Void
    let openSettings: () -> Void
    /** Title of the row whose process is explained. */
    let explained: String?
    let explain: (String) -> Void
    let actions: LineActions

    var body: some View {
        VStack(alignment: .leading, spacing: SectionStyle.lineGap) {
            if !stateText.isEmpty || !buttons.isEmpty {
                stateLine
            }
            if hasDetails {
                details
            }
        }
    }

    /** Tells that nothing but the progress is shown. */
    private var isWaiting: Bool {
        isLoading && (report == nil || kind.buttonPhrase?.text != nil || isActing)
    }

    private var rows: [Row] {
        isWaiting ? [] : report?.rows ?? []
    }

    private var isBad: Bool {
        !isWaiting && report?.isBad == true
    }

    /** Tells whether the section has more to show than its state. */
    private var hasDetails: Bool {
        !isWaiting && (note != nil || !rows.isEmpty || report?.notice != nil)
    }

    /** Text above the rows. */
    private var note: String? {
        report?.note
    }

    /** Tells that there is nothing to look at. */
    private var isQuiet: Bool {
        isWaiting || report == nil || report?.state == .unchecked || report?.state == .closed || report?.state == .empty || (kind.purpose == .space && rows.isEmpty && (report?.size ?? 0) == 0)
    }

    /**
     * Tells that the state stands in the rows, in the value of the only row or, as the size, in the sidebar.
     *
     * A section with buttons shows it anyway, so the buttons do not stand in an empty line.
     */
    private var isStateInRows: Bool {
        !isWaiting && buttons.isEmpty && (report?.isVerdictInRows == true || (report?.size ?? 0) > 0 && !rows.isEmpty || (rows.count == 1 && rows[0].value == report?.verdict))
    }

    /** Tells that the state calls for attention. */
    private var isAdvising: Bool {
        report?.state == .advising || report?.state == .limited
    }

    private var stateText: String {
        if isWaiting {
            return isActing ? tr("Starting, this may take a couple of minutes…", "Запускаю, гэта можа заняць пару хвілін…", "Запускаю, это может занять пару минут…") : tr("Checking…", "Правяраю…", "Проверяю…")
        }
        guard let report else {
            let text = "Not checked yet"
            return tr(text, text, text)
        }
        return isStateInRows ? "" : report.verdict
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

    /** First line with the state at the left edge and the buttons at the right edge. */
    private var stateLine: some View {
        HStack(spacing: SectionStyle.columnGap) {
            HStack(spacing: 8) {
                mark
                ValueText(text: stateText, color: isBad ? Palette.warning : isQuiet ? Palette.muted : Palette.text, hasEqualDigits: report?.size != nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: SectionStyle.buttonGap) {
                ForEach(buttons.indices, id: \.self) { buttons[$0] }
            }
        }
        .frame(minHeight: SectionStyle.lineHeight)
    }

    private var buttons: [SectionButton] {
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
            if let note {
                Note(text: note).padding(.vertical, SectionStyle.textPadding)
            }
            if !excludedRows.isEmpty {
                VStack(alignment: .leading, spacing: SectionStyle.lineGap) {
                    listHeading(tr("Excluded", "У выключэннях", "В исключениях"))
                    ForEach(excludedRows) { lines($0) }
                }
                .padding(.horizontal, SectionStyle.boxPadding)
                .padding(.vertical, 6)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line))
                .padding(.horizontal, -SectionStyle.boxPadding)
                if !includedRows.isEmpty {
                    listHeading(tr("Included", "У спісе", "В списке"))
                }
            }
            ForEach(includedRows) { row in
                if row.isCard {
                    RowCard(row: row, hidesPersonal: hidesPersonal, allow: allow, explained: explained, explain: explain, actions: actions, found: found)
                } else {
                    lines(row)
                }
            }
            if !rows.isEmpty, let access = report?.access {
                HStack(spacing: SectionStyle.columnGap) {
                    Note(text: report?.gap ?? access.gap)
                        .padding(.vertical, SectionStyle.textPadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    accessButton(access)
                }
            }
            if let notice = report?.notice {
                Note(text: notice).padding(.vertical, SectionStyle.textPadding)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /** Heading of the excluded or of the other rows. */
    private func listHeading(_ title: String) -> some View {
        Text(title).typography(14, .semibold).padding(.vertical, SectionStyle.textPadding).accessibilityAddTraits(.isHeader)
    }

    /** Excluded rows, with the excluded items of the other rows under the names of these rows. */
    private var excludedRows: [Row] {
        rows.flatMap { row in
            row.isCard ? [] : row.isExcluded(in: excluded) ? [row] : row.children.filter { $0.isExcluded(in: excluded) }.map { child in
                var child = child
                child.detail = row.title
                return child
            }
        }
    }

    /** Rows without the excluded ones, with the items that are left and their size. */
    private var includedRows: [Row] {
        rows.filter { !$0.isExcluded(in: excluded) }.map { row in
            var row = row
            guard !row.isCard else {
                return row
            }
            let children = row.children.filter { !$0.isExcluded(in: excluded) }
            if children.count < row.children.count {
                row.children = children
                row.size = children.compactMap(\.size).reduce(0, +)
                row.value = formatSize(row.size ?? 0)
            }
            return row
        }
    }

    /** Draws a row and, when it is open, its items. */
    @ViewBuilder
    private func lines(_ row: Row) -> some View {
        line(row)
        if let key = row.keys.first, openedRows.contains(key) {
            ForEach(row.children) { line($0, parent: row).padding(.leading, SectionStyle.inset) }
        }
    }

    /** Draws a row, with the exclusion of its parent when it has one. */
    private func line(_ row: Row, parent: Row? = nil) -> some View {
        let isInherited = parent?.isExcluded(in: excluded) ?? false
        let key = row.keys.first ?? ""
        return RowView(
            row: row, isExcluded: isInherited || row.isExcluded(in: excluded), isInherited: isInherited, isHidden: hidesPersonal && row.personal,
            isShowingChildren: openedRows.contains(key), isExplained: explained == row.title,
            valueColor: valueColor(row), hasEqualDigits: kind.purpose == .space || kind.hasEqualDigits, barColor: kind.isCleanable ? Palette.cleanable : Palette.bar,
            largestSize: largestSize,
            explain: { explain(row.title) }, toggleExclusion: { toggleExclusion(row) }, isRemoving: isRemoving, remove: { row.removal.map(remove) }, isKeepingPlace: row.keys.isEmpty && rows.contains { $0.removal != nil }, toggleChildren: { toggleRow(key) })
            .marksFound(found == row.title)
    }

    /** Color of a value: a problem, an advice or plain text. */
    private func valueColor(_ row: Row) -> Color {
        guard row.warning else {
            return Palette.text
        }
        return isBad ? Palette.warning : isAdvising ? Palette.advice : Palette.text
    }

    private var largestSize: Int64 {
        max(rows.compactMap(\.size).max() ?? 1, 1)
    }
}
