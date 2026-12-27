/**
 * @see https://developer.apple.com/documentation/swiftui/view/onhover(perform:)
 * @see https://developer.apple.com/documentation/swiftui/viewbuilder
 */
import SwiftUI

/** Heading of a section: its title, its state and its buttons. */
struct SectionHead<Buttons: View>: View {
    let title: String
    let state: String
    /** Mark of the state, nil when the state only informs. */
    let mark: Mark?
    let color: Color
    /** Text under the title. */
    let intro: String?
    let style: SectionStyle
    /** Tells whether a click opens and closes the section. */
    let folds: Bool
    let isOpen: Bool
    let toggle: () -> Void
    @ViewBuilder let buttons: Buttons
    /** Tells that the pointer is over the heading. */
    private let isHovered = State(initialValue: false)

    init(
        title: String, state: String, mark: Mark?, color: Color, intro: String?, style: SectionStyle, folds: Bool, isOpen: Bool,
        toggle: @escaping () -> Void, @ViewBuilder buttons: () -> Buttons
    ) {
        self.title = title
        self.state = state
        self.mark = mark
        self.color = color
        self.intro = intro
        self.style = style
        self.folds = folds
        self.isOpen = isOpen
        self.toggle = toggle
        self.buttons = buttons()
    }

    var body: some View {
        HStack(spacing: SectionStyle.columnGap) {
            VStack(alignment: .leading, spacing: 4) {
                TitleLine(title: title, state: state, mark: mark, color: color) {
                    if folds {
                        chevron
                    }
                }
                if let intro {
                    Note(text: intro, size: 12)
                }
            }
            .padding(.vertical, style.titlePadding)
            buttons
        }
        .padding(.horizontal, SectionStyle.inset)
        .padding(.vertical, style.headPadding)
        .frame(minHeight: style.headHeight)
        .background(folds && isHovered.wrappedValue ? Palette.hover : .clear)
        .contentShape(Rectangle())
        .onHover { isHovered.wrappedValue = $0 }
        .onTapGesture {
            if folds {
                toggle()
            }
        }
    }

    /** Button that points right when the section is closed and down when it is open. */
    private var chevron: some View {
        Button(action: toggle) {
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12, height: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOpen ? tr("expanded", "разгорнута", "раскрыто") : tr("collapsed", "згорнута", "свёрнуто"))
    }
}

/** Button in the heading or in the last line of a section. */
struct SectionButton: View {
    let label: String
    var isTinted = false
    let action: () -> Void

    var body: some View {
        Button(label, action: action).buttonStyle(ControlStyle(isTinted: isTinted))
    }
}
