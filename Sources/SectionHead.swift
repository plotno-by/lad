/**
 * @see https://developer.apple.com/documentation/swiftui/view/onhover(perform:)
 */
import SwiftUI

/** Heading of a section: its title, its state and its buttons. */
struct SectionHead: View {
    let title: String
    let state: String
    /** Mark of the state, nil when the state only informs. */
    let mark: Mark?
    let color: Color
    /** Draws the state with digits of equal width. */
    let hasEqualDigits: Bool
    /** Tells whether a click opens and closes the section. */
    let folds: Bool
    let isOpen: Bool
    let buttons: [SectionButton]
    let toggle: () -> Void
    /** Tells that the pointer is over the heading. */
    private let isHovered = State(initialValue: false)

    var body: some View {
        HStack(spacing: SectionStyle.columnGap) {
            TitleLine(title: title, state: state, mark: mark, color: color, hasEqualDigits: hasEqualDigits) {
                if folds {
                    Chevron(title: title, isOpen: isOpen, toggle: toggle)
                }
            }
            .padding(.vertical, SectionStyle.titlePadding)
            if !buttons.isEmpty {
                HStack(spacing: SectionStyle.buttonGap) {
                    ForEach(buttons.indices, id: \.self) { buttons[$0] }
                }
            }
        }
        .padding(.horizontal, SectionStyle.inset)
        .padding(.vertical, SectionStyle.headPadding)
        .frame(minHeight: SectionStyle.headHeight)
        .background(folds && isHovered.wrappedValue ? Palette.hover : .clear)
        .contentShape(Rectangle())
        .onHover { isHovered.wrappedValue = $0 }
        .onTapGesture {
            if folds {
                toggle()
            }
        }
    }
}

/** Button in the heading or in the last line of a section. */
struct SectionButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(label, action: action).buttonStyle(ControlStyle(isTinted: true))
    }
}
