/**
 * @see https://developer.apple.com/documentation/swiftui/view/alignmentguide(_:computevalue:)
 * @see https://developer.apple.com/documentation/swiftui/view/layoutpriority(_:)
 */
import SwiftUI

/** Row of a section: its name with a detail at the left edge, its size and value at the right edge, and its button after them. */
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
    /** Draws the value with digits of equal width. */
    let hasEqualDigits: Bool
    let barColor: Color
    /** Largest size among the rows, which fills the whole bar. */
    let largestSize: Int64
    let explain: () -> Void
    let toggleExclusion: () -> Void
    /** Tells that something is being moved to the Trash, so the buttons for that wait. */
    let isRemoving: Bool
    let remove: () -> Void
    /** Asks to delete the files of the row forever. */
    let erase: () -> Void
    /** Keeps the place of the button that the other rows have, so the values stay in one column. */
    let isKeepingPlace: Bool
    let toggleChildren: () -> Void
    /** Width of the size bar. */
    private let barWidth = 64.0
    /** Smallest width of the column with the values. */
    private let valueWidth = 80.0
    /** Smallest width of the text in a button, which keeps the buttons of a section equal. */
    private let buttonWidth = 56.0
    /** Radius that makes a personal text unreadable. */
    private let blurRadius = 4.0

    var body: some View {
        HStack(alignment: row.addresses.isEmpty ? .center : .firstTextBaseline, spacing: SectionStyle.columnGap) {
            if row.app != nil || row.isProcess {
                ProgramIcon(app: row.app).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }.padding(.trailing, CardStyle.iconGap - SectionStyle.columnGap)
            }
            VStack(alignment: .leading, spacing: 0) {
                name
                if !row.detail.isEmpty {
                    Note(text: row.detail, size: 12, lineLimit: 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let size = row.size {
                bar(size)
            }
            if !row.addresses.isEmpty {
                addresses
            }
            if !row.source.isEmpty {
                Text(row.source).typography(14).foregroundStyle(Palette.muted).lineLimit(1).fixedSize()
            }
            value
            if hasButton {
                HStack(spacing: SectionStyle.buttonGap) {
                    if row.removal != nil, !isExcluded {
                        removalButton
                    }
                    if let erasure = row.erasure {
                        Button(action: erase) { Text(erasure.label).frame(minWidth: buttonWidth) }.buttonStyle(ControlStyle()).accessibilityLabel(erasure.label + ": " + row.title)
                    }
                    if !row.keys.isEmpty {
                        exclusionButton
                    }
                }
            } else if isKeepingPlace {
                removalButton.hidden()
            }
        }
        .padding(.vertical, hasButton || isKeepingPlace ? 0 : row.detail.isEmpty ? CardStyle.textPadding : 4)
        .frame(minHeight: CardStyle.lineHeight)
    }

    private var name: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(row.title).typography(14).foregroundStyle(isExcluded ? Palette.muted : Palette.text)
                .lineLimit(1).truncationMode(.middle)
                .fixedSize(horizontal: !row.addresses.isEmpty, vertical: false)
                .blur(radius: isHidden && (!row.detail.isEmpty || row.value.isEmpty && row.addresses.isEmpty) ? blurRadius : 0)
                .help(row.title)
            if let process = row.process {
                ExplanationButton(title: row.title, process: process, isOpen: isExplained, toggle: explain)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            }
            if !row.children.isEmpty {
                Chevron(title: row.title, count: row.children.count, isOpen: isShowingChildren, toggle: toggleChildren).padding(.leading, 4)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if !row.children.isEmpty {
                toggleChildren()
            }
        }
    }

    /** Tells that the row has its own button. */
    private var hasButton: Bool {
        (!row.keys.isEmpty || row.removal != nil || row.erasure != nil) && !isInherited
    }

    /** Button that asks to move the item of the row to the Trash. */
    private var removalButton: some View {
        Button(action: remove) {
            Text(tr("Remove", "Remove", "Remove")).frame(minWidth: buttonWidth)
        }
        .buttonStyle(ControlStyle())
        .disabled(isRemoving)
        .opacity(isRemoving ? 0.5 : 1)
        .accessibilityLabel(tr("Remove: ", "Remove: ", "Remove: ") + row.title)
    }

    /** Button that excludes the row or returns it to the list. */
    private var exclusionButton: some View {
        Button(action: toggleExclusion) {
            Text(isExcluded ? tr("Include", "Вярнуць", "Вернуть") : tr("Exclude", "Не ачышчаць", "Не очищать")).frame(minWidth: buttonWidth)
        }
        .buttonStyle(ControlStyle())
        .accessibilityLabel((isExcluded ? tr("Include: ", "Вярнуць з выключэнняў: ", "Вернуть из исключений: ") : tr("Exclude: ", "Дадаць у выключэнні: ", "Добавить в исключения: ")) + row.title)
    }

    /** Draws a size as a part of the largest one. */
    private func bar(_ size: Int64) -> some View {
        Capsule().fill(Palette.line).frame(width: barWidth, height: 4)
            .overlay(alignment: .leading) {
                Capsule().fill(barColor).frame(width: max(4, barWidth * Double(size) / Double(largestSize)))
            }
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
            .accessibilityHidden(true)
    }

    private var addresses: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ForEach(row.addresses, id: \.self) { ValueText(text: $0).lineLimit(1).truncationMode(.middle).help($0) }
        }
        .blur(radius: isHidden ? blurRadius : 0)
        .layoutPriority(1)
    }

    /** Value of the row. */
    @ViewBuilder
    private var value: some View {
        if !row.value.isEmpty {
            ValueText(text: row.value, color: isExcluded ? Palette.muted : valueColor, hasEqualDigits: hasEqualDigits).multilineTextAlignment(.trailing).fixedSize()
                .blur(radius: isHidden && row.detail.isEmpty ? blurRadius : 0)
                .frame(minWidth: valueWidth, alignment: .trailing)
        }
    }
}
