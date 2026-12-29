/**
 * @see https://developer.apple.com/documentation/swiftui/buttonstyle
 * @see https://developer.apple.com/sf-symbols/
 */
import SwiftUI

/** Content that knows whether the pointer is over it. */
struct Hover<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    private var isHovered = State(initialValue: false)

    init(@ViewBuilder content: @escaping (Bool) -> Content) {
        self.content = content
    }

    var body: some View {
        content(isHovered.wrappedValue).onHover { isHovered.wrappedValue = $0 }
    }
}

/** Button of the products: with a light fill, bright when it is the main one, without a fill when it is quiet. */
struct ControlStyle: ButtonStyle {
    var isQuiet = false
    var isDanger = false
    /** Draws the main action of the window in a bright color. */
    var isAccent = false
    /** Space between the text and the edges on the left and on the right. */
    static let sidePadding = 13.0

    func makeBody(configuration: Configuration) -> some View {
        Hover { isHovered in
            configuration.label
                .typography(14, isQuiet ? .medium : .semibold).lineLimit(1).fixedSize()
                .foregroundStyle(isAccent ? Palette.accentText : isDanger ? Palette.background : isQuiet && !isHovered ? Palette.muted : Palette.text)
                .padding(.horizontal, ControlStyle.sidePadding)
                .frame(height: 36)
                .background(isAccent ? (isHovered ? Palette.accentHover : Palette.accent) : isDanger ? Palette.warning.opacity(isHovered ? 0.8 : 1) : !isQuiet ? (isHovered ? Palette.tintHover : Palette.tint) : isHovered ? Palette.hover : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .opacity(configuration.isPressed ? 0.7 : 1)
                .contentShape(Rectangle())
        }
    }
}

/** Checkbox with its label in the look of the products. */
struct CheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(configuration.isOn ? Palette.text : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(configuration.isOn ? Palette.text : Palette.muted))
                    .overlay {
                        if configuration.isOn {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Palette.card)
                        }
                    }
                    .frame(width: 16, height: 16)
                configuration.label.typography(14, .medium).foregroundStyle(Palette.text)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "1" : "0")
    }
}

/** Button in the first or in the last line of a section. */
struct SectionButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(label, action: action).buttonStyle(ControlStyle())
    }
}

extension View {
    /** Marks the row that the search has found. */
    func marksFound(_ isFound: Bool, padding: CGFloat = 4) -> some View {
        background {
            if isFound {
                Palette.found.clipShape(RoundedRectangle(cornerRadius: 8)).padding(.horizontal, -12).padding(.vertical, -padding)
            }
        }
    }
}

/** Symbol with its color, or a spinner while the section is being collected. */
struct Mark: View {
    /** Name of the SF symbol, empty for the spinner. */
    let symbol: String
    var color = Palette.muted

    var body: some View {
        Group {
            if symbol.isEmpty {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(color)
            }
        }
        .frame(width: 20, height: 20, alignment: .leading)
        .accessibilityHidden(true)
    }
}

extension Mark {
    static let good = Mark(symbol: "checkmark.circle.fill", color: Palette.good)
    static let advice = Mark(symbol: "exclamationmark.triangle.fill", color: Palette.advice)
    static let problem = Mark(symbol: "exclamationmark.circle.fill", color: Palette.warning)
}

/** Button that points right when its list is closed and down when it is open. */
struct Chevron: View {
    /** Name of the list for the accessibility. */
    let title: String
    /** Number of the items in the list, when the list has to tell it. */
    var count: Int?
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12, height: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title + (count.map { ", \($0)" } ?? ""))
        .accessibilityValue(isOpen ? tr("expanded", "разгорнута", "раскрыто") : tr("collapsed", "згорнута", "свёрнуто"))
    }
}
