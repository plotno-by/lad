/**
 * @see https://developer.apple.com/documentation/swiftui/view/alignmentguide(_:computevalue:)
 * @see https://developer.apple.com/documentation/swiftui/view/layoutpriority(_:)
 */
import SwiftUI

/** Row of a section: its name with a detail at the left edge, and its size and value at the right edge. */
struct RowView: View {
    let row: Row
    /** Tells that the cleaning skips the row. */
    let isExcluded: Bool
    /** Tells that the row belongs to an excluded row. */
    let isInherited: Bool
    /** Blurs the personal text. */
    let isHidden: Bool
    /** Tells that the items of the row are shown. */
    let isShowingChildren: Bool
    let isExplained: Bool
    let valueColor: Color
    /** Draws the value with digits of equal width when it has no measurement. */
    let hasEqualDigits: Bool
    let barColor: Color
    /** Largest size among the rows, which fills the whole bar. */
    let largestSize: Int64
    /** Values of all rows, which set the width of the column beside a measurement. */
    let values: [String]
    let explain: () -> Void
    let toggleExclusion: () -> Void
    let toggleChildren: () -> Void
    /** Width of the size bar. */
    private let barWidth = 64.0
    /** Smallest width of the column with the values. */
    private let valueWidth = 80.0
    /** Radius that makes a personal text unreadable. */
    private let blurRadius = 4.0

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SectionStyle.columnGap) {
            VStack(alignment: .leading, spacing: 0) {
                name
                if isExcluded {
                    Note(text: tr("Excluded", "У выключэннях", "В исключениях"), size: 12, weight: .medium)
                } else if !row.detail.isEmpty {
                    Note(text: row.detail, size: 12, lineLimit: 2)
                }
                if !row.children.isEmpty {
                    childrenButton.padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !row.keys.isEmpty, !isInherited {
                exclusionButton
            }
            if let size = row.size {
                bar(size)
            }
            if !row.addresses.isEmpty {
                addresses
            }
            value
        }
    }

    private var name: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(row.title).typography(14).foregroundStyle(isExcluded ? Palette.muted : Palette.text)
                .lineLimit(1).truncationMode(.middle)
                .fixedSize(horizontal: !row.addresses.isEmpty, vertical: false)
                .blur(radius: isHidden && !row.detail.isEmpty ? blurRadius : 0)
                .help(row.title)
            if let process = row.process {
                ExplanationButton(title: row.title, process: process, isOpen: isExplained, toggle: explain)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            }
        }
    }

    /** Button that shows or hides the items the row sums up. */
    private var childrenButton: some View {
        Button(isShowingChildren ? tr("Hide the list", "Схаваць спіс", "Скрыть список") : tr("Show the list: \(row.children.count)", "Паказаць спіс: \(row.children.count)", "Показать список: \(row.children.count)"), action: toggleChildren)
            .buttonStyle(.plain).typography(12, .medium).foregroundStyle(Palette.muted)
    }

    /** Button that excludes the row from the cleaning or returns it. */
    private var exclusionButton: some View {
        Button(action: toggleExclusion) {
            Image(systemName: isExcluded ? "arrow.uturn.backward" : "minus.circle").font(.system(size: 14)).foregroundStyle(Palette.muted)
                .frame(width: 24, height: 20, alignment: .trailing).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isExcluded ? tr("Remove from exclusions", "Вярнуць з выключэнняў", "Вернуть из исключений") : tr("Exclude from cleaning", "Не ачышчаць", "Не очищать"))
        .accessibilityLabel((isExcluded ? tr("Remove from exclusions: ", "Вярнуць з выключэнняў: ", "Вернуть из исключений: ") : tr("Exclude: ", "Дадаць у выключэнні: ", "Добавить в исключения: ")) + row.title)
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
    }

    /** Draws a size as a part of the largest one. */
    private func bar(_ size: Int64) -> some View {
        Capsule().fill(Palette.border).frame(width: barWidth, height: 4)
            .overlay(alignment: .leading) {
                Capsule().fill(barColor).frame(width: max(4, barWidth * Double(size) / Double(largestSize)))
            }
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
            .accessibilityHidden(true)
    }

    private var addresses: some View {
        VStack(alignment: .trailing, spacing: SectionStyle.lineGap) {
            ForEach(row.addresses, id: \.self) { ValueText(text: $0, hasEqualDigits: false).lineLimit(1).truncationMode(.middle).help($0) }
        }
        .blur(radius: isHidden ? blurRadius : 0)
        .layoutPriority(1)
    }

    /** Value of the row, after its measurement when it has one. */
    @ViewBuilder
    private var value: some View {
        if let measurement = row.measurement {
            ValueText(text: measurement, color: Palette.muted).fixedSize()
            ZStack(alignment: .trailing) {
                ForEach(Array(values.enumerated()), id: \.offset) { ValueText(text: $0.element, hasEqualDigits: false).fixedSize().hidden() }
                ValueText(text: row.value, color: valueColor, hasEqualDigits: false).fixedSize()
            }
        } else if !row.value.isEmpty {
            ValueText(text: row.value, color: isExcluded ? Palette.muted : valueColor, hasEqualDigits: hasEqualDigits).multilineTextAlignment(.trailing).fixedSize()
                .blur(radius: isHidden && row.detail.isEmpty ? blurRadius : 0)
                .frame(minWidth: valueWidth, alignment: .trailing)
        }
    }
}
