/**
 * @see https://developer.apple.com/documentation/swiftui/view/alignmentguide(_:computevalue:)-9mdoh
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
    /** Tells that the pointer is over the section. */
    private let isHovered = State(initialValue: false)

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

    private var rows: [Row] {
        isWaiting ? [] : report?.rows ?? []
    }

    private var isBad: Bool {
        !isWaiting && report?.isBad == true
    }

    private var isShowingAll: Bool {
        kind.isFixed || isOpen
    }

    /** Tells whether the section has more to show than its state. */
    private var hasDetails: Bool {
        !isWaiting && ((kind.isFixed && intro != nil) || !rows.isEmpty || report?.advice != nil || report?.tip != nil || report?.notice != nil)
    }

    /** Text shown until the first check, nil after it starts. */
    private var intro: String? {
        report == nil && !isWaiting ? kind.introPhrase?.text : nil
    }

    /** Extra space between the rows and the text next to them in a section that is always open. */
    private var textGap: CGFloat {
        kind.isFixed && !rows.isEmpty ? 4 : 0
    }

    /** Space under the details, smaller when the last line holds a button. */
    private var bottomPadding: CGFloat {
        guard kind.isFixed else {
            return 16
        }
        return !rows.isEmpty && report?.access != nil && report?.notice == nil ? 12 : 20
    }

    /** Tells whether a click opens and closes the section. */
    private var folds: Bool {
        !kind.isFixed && hasDetails
    }

    /** Tells that there is nothing to look at. */
    private var isQuiet: Bool {
        isWaiting || report?.state == .unchecked || report?.state == .closed || (kind.purpose == .space && rows.isEmpty)
    }

    /** Tells that the open section shows its state in the rows. */
    private var isStateInRows: Bool {
        isShowingAll && report?.isVerdictInRows == true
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
        if report?.state == .advising {
            return .advice
        }
        return report != nil && report?.state == nil && kind.purpose == .health ? .good : nil
    }

    private var head: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                TitleLine(title: kind.title, state: state, mark: mark, color: isBad ? Palette.warning : isQuiet ? Palette.muted : Palette.text) {
                    if folds {
                        chevron
                    }
                }
                if !kind.isFixed, let intro {
                    introText(intro)
                }
            }
            .padding(.vertical, kind.isFixed ? 8 : 4)
            if !isWaiting, rows.isEmpty, let access = report?.access {
                accessButton(access)
            }
            if !isWaiting, let label = report?.action?.label ?? kind.buttonPhrase?.text {
                Button(label, action: press).buttonStyle(ControlStyle(isTinted: kind.isFixed))
            }
            if kind.settings != nil, !rows.isEmpty {
                Button(tr("Open Settings", "Адкрыць налады", "Открыть Настройки"), action: openSettings)
                    .buttonStyle(ControlStyle(isTinted: true))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, kind.isFixed ? 12 : 8)
        .frame(minHeight: kind.isFixed ? 60 : 52)
        .background(folds && isHovered.wrappedValue ? Palette.hover : .clear)
        .contentShape(Rectangle())
        .onHover { isHovered.wrappedValue = $0 }
        .onTapGesture {
            if folds {
                toggle()
            }
        }
    }

    /** Draws the text shown until the first check. */
    private func introText(_ text: String) -> some View {
        Text(text).typography(12).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
    }

    /** Button that points right when the section is closed and down when it is open. */
    private var chevron: some View {
        Button(action: toggle) {
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12, height: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.title)
        .accessibilityValue(isOpen ? tr("expanded", "разгорнута", "раскрыто") : tr("collapsed", "згорнута", "свёрнуто"))
    }

    /** Opens the step of the access wizard for one permission. */
    private func accessButton(_ access: Access) -> some View {
        Button(tr("Allow…", "Дазволіць…", "Разрешить…")) { allow(access) }.buttonStyle(ControlStyle())
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            if kind.isFixed, let intro {
                introText(intro)
            }
            if let advice = report?.advice {
                if kind.isFixed {
                    Tip(text: advice).padding(.bottom, textGap)
                } else {
                    Text(advice).typography(14).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let tip = report?.tip {
                Tip(text: tip).padding(.bottom, rows.isEmpty ? 0 : 4)
            }
            ForEach(rows) { row in
                line(row)
                if let key = row.keys.first, openedRows.contains(key) {
                    ForEach(row.children) { line($0, parent: row).padding(.leading, 20) }
                }
            }
            if !rows.isEmpty, let access = report?.access {
                HStack(spacing: 16) {
                    Text(access.gap).typography(14).foregroundStyle(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, kind.isFixed ? 8 : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    accessButton(access)
                }
            }
            if let notice = report?.notice {
                Text(notice).typography(14).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, textGap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: kind.isFixed ? 0 : 8, leading: 20, bottom: bottomPadding, trailing: 20))
    }

    /** Button that excludes a row from the cleaning or returns it. */
    private func exclusionButton(_ row: Row, isExcluded: Bool) -> some View {
        Button { toggleExclusion(row) } label: {
            Image(systemName: isExcluded ? "arrow.uturn.backward" : "minus.circle").font(.system(size: 14)).foregroundStyle(Palette.muted)
                .frame(width: 24, height: 20, alignment: .trailing).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isExcluded ? tr("Remove from exclusions", "Вярнуць з выключэнняў", "Вернуть из исключений") : tr("Exclude from cleaning", "Не ачышчаць", "Не очищать"))
        .accessibilityLabel((isExcluded ? tr("Remove from exclusions: ", "Вярнуць з выключэнняў: ", "Вернуть из исключений: ") : tr("Exclude: ", "Дадаць у выключэнні: ", "Добавить в исключения: ")) + row.title)
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
    }

    /** Button under a row that shows or hides the items it sums up. */
    private func childrenButton(_ row: Row) -> some View {
        let isShown = openedRows.contains(row.keys.first ?? "")
        return Button(isShown ? tr("Hide the list", "Схаваць спіс", "Скрыть список") : tr("Show the list: \(row.children.count)", "Паказаць спіс: \(row.children.count)", "Показать список: \(row.children.count)")) { toggleRow(row.keys.first ?? "") }
            .buttonStyle(.plain).typography(12, .medium).foregroundStyle(Palette.muted)
    }

    /** Draws a row, with the exclusion of its parent when it has one. */
    private func line(_ row: Row, parent: Row? = nil) -> some View {
        let isInherited = parent?.isExcluded(in: excluded) ?? false
        let isExcluded = isInherited || row.isExcluded(in: excluded)
        let isHidden = hidesPersonal && row.personal
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(row.title).typography(14).foregroundStyle(isExcluded ? Palette.muted : Palette.text)
                        .lineLimit(1).truncationMode(.middle)
                        .fixedSize(horizontal: !row.addresses.isEmpty, vertical: false)
                        .blur(radius: isHidden && !row.detail.isEmpty ? 4 : 0)
                        .help(row.title)
                    if let process = row.process {
                        ExplanationButton(title: row.title, process: process, isOpen: explained == row.title) { explain(row.title) }
                            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                    }
                }
                if isExcluded {
                    Text(tr("Excluded", "У выключэннях", "В исключениях")).typography(12, .medium).foregroundStyle(Palette.muted)
                } else if !row.detail.isEmpty {
                    Text(row.detail).typography(12).foregroundStyle(Palette.muted).lineLimit(2).truncationMode(.middle)
                }
                if !row.children.isEmpty {
                    childrenButton(row).padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !row.keys.isEmpty, !isInherited {
                exclusionButton(row, isExcluded: isExcluded)
            }
            if let size = row.size {
                Capsule().fill(Palette.border).frame(width: 64, height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(kind.isCleanable ? Palette.cleanable : Palette.bar)
                            .frame(width: max(4, 64 * Double(size) / Double(largestSize)))
                    }
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                    .accessibilityHidden(true)
            }
            if !row.addresses.isEmpty {
                VStack(alignment: .trailing, spacing: 12) {
                    ForEach(row.addresses, id: \.self) { Text($0).typography(14).lineLimit(1).truncationMode(.middle).help($0) }
                }
                .blur(radius: isHidden ? 4 : 0)
                .layoutPriority(1)
            }
            if let measurement = row.measurement {
                Text(measurement).typography(14).monospacedDigit().foregroundStyle(Palette.muted).fixedSize()
                ZStack(alignment: .trailing) {
                    ForEach(rows) { Text($0.value).typography(14).fixedSize().hidden() }
                    Text(row.value).typography(14).fixedSize().foregroundStyle(valueColor(row))
                }
            } else if !row.value.isEmpty {
                valueText(row.value).multilineTextAlignment(.trailing).fixedSize()
                    .foregroundStyle(isExcluded ? Palette.muted : valueColor(row))
                    .blur(radius: isHidden && row.detail.isEmpty ? 4 : 0)
                    .frame(minWidth: 80, alignment: .trailing)
            }
        }
    }

    /** Draws a value, with digits of equal width in a section that folds. */
    @ViewBuilder
    private func valueText(_ value: String) -> some View {
        if kind.isFixed {
            Text(value).typography(14)
        } else {
            Text(value).typography(14).monospacedDigit()
        }
    }

    /** Color of a value: a problem, advice in a section that is always open, or plain text. */
    private func valueColor(_ row: Row) -> Color {
        guard row.warning else {
            return Palette.text
        }
        return isBad ? Palette.warning : kind.isFixed && report?.state == .advising ? Palette.advice : Palette.text
    }

    private var largestSize: Int64 {
        max(rows.compactMap(\.size).max() ?? 1, 1)
    }
}
