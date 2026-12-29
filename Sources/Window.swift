/**
 * @see https://developer.apple.com/documentation/swiftui/foreach
 */
import SwiftUI

/** All sections from top to bottom. */
struct Content: View {
    @ObservedObject var model: Model
    var hidesPersonal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !model.hasAccess {
                access.padding(.top, 8)
            }
            GroupHeading(title: sections[0].title, time: CheckTime(date: model.checkTime(isDisk: false), cleaned: model.cleaned))
                .padding(.top, model.hasAccess ? 8 : 24)
            VStack(spacing: 0) {
                Summary(report: model.reports[0])
                ForEach(1..<(groups.first?.lowerBound ?? 1), id: \.self) { index in
                    Palette.border.frame(height: 1)
                    section(index)
                }
            }
            .panel()
            ForEach(groups, id: \.lowerBound) { group in
                GroupHeading(title: sections[group.lowerBound].headingPhrase?.text ?? "", time: sections[group.lowerBound].purpose == .space ? CheckTime(date: model.checkTime(isDisk: true)) : nil)
                    .padding(.top, 32)
                VStack(spacing: 0) {
                    ForEach(parts(group), id: \.lowerBound) { part in
                        if let divider = sections[part.lowerBound].dividerPhrase {
                            PanelDivider(title: divider.text)
                        }
                        let order = ordered(part)
                        ForEach(order, id: \.self) { index in
                            if index != order.first {
                                Palette.border.frame(height: 1)
                            }
                            section(index)
                        }
                    }
                }
                .panel()
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .frame(maxWidth: 896)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Palette.text)
        .background(Palette.background)
    }

    /** Ranges of the sections that share a heading and a panel. */
    private var groups: [Range<Int>] {
        let starts = sections.indices.filter { sections[$0].headingPhrase != nil }
        return zip(starts, starts.dropFirst() + [sections.count]).map { $0..<$1 }
    }

    /** Splits a group at the sections that carry a divider. */
    private func parts(_ group: Range<Int>) -> [Range<Int>] {
        let starts = group.filter { $0 == group.lowerBound || sections[$0].dividerPhrase != nil }
        return zip(starts, starts.dropFirst() + [group.upperBound]).map { $0..<$1 }
    }

    /**
     * Orders the sections of a part of a panel.
     *
     * - keeps the order of display when the sections are always open
     * - otherwise puts problems first, then advice, then the rest in the order of display
     */
    private func ordered(_ group: Range<Int>) -> [Int] {
        if sections[group.lowerBound].isFixed {
            return Array(group)
        }
        func rank(_ index: Int) -> Int {
            let report = model.reports[index]
            return report?.isBad == true ? 0 : report?.state == .advising ? 1 : 2
        }
        return group.sorted { (rank($0), $0) < (rank($1), $1) }
    }

    /** Request for the full disk access. */
    private var access: some View {
        HStack(spacing: 12) {
            Text(model.needsRestart ? tr("Turn on \(appName) in the list and press “Restart”", "Уключыце \(appName) у спісе і націсніце «Перазапусціць»", "Включите \(appName) в списке и нажмите «Перезапустить»") : tr("A full check needs full disk access", "Для поўнай праверкі патрэбны поўны доступ да дыска", "Для полной проверки нужен полный доступ к диску"))
                .typography(14).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if model.needsRestart {
                Button(tr("Restart", "Перазапусціць", "Перезапустить"), action: model.restart).buttonStyle(ControlStyle(isAccent: true))
            } else {
                Button(tr("Request access", "Запытаць доступ", "Запросить доступ"), action: model.openAccessSettings).buttonStyle(ControlStyle(isAccent: true))
            }
        }
        .padding(.horizontal, SectionStyle.inset)
        .padding(.vertical, 12)
        .background(Palette.selected, in: RoundedRectangle(cornerRadius: 12))
    }

    private func section(_ index: Int) -> some View {
        SectionView(
            kind: sections[index], report: model.reports[index], isLoading: model.loading.contains(index), isActing: model.acting.contains(index),
            isOpen: model.opened.contains(index), hidesPersonal: hidesPersonal,
            excluded: model.excluded, openedRows: model.openedRows, toggle: { model.opened.formSymmetricDifference([index]) }, press: { model.load(index, pressing: true) },
            toggleExclusion: { model.toggleExclusion($0, in: index) }, toggleRow: { model.openedRows.formSymmetricDifference([$0]) },
            isRemoving: !model.removing.isEmpty, remove: model.askRemoval,
            allow: { model.openSteps([$0]) }, openSettings: { model.openSettings(for: index) }, explained: model.explained, explain: { model.explained = model.explained == $0 ? nil : $0 },
            actions: LineActions(ending: model.ending, closing: model.closing, quit: { model.startEnding($0, isForced: false) }, close: model.startClosing))
    }
}
