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

/** Button of the products: filled when it is the main one, without a border when it is quiet. */
struct ControlStyle: ButtonStyle {
    var isMain = false
    var isQuiet = false
    /** Draws a light fill without a border, for a button in a heading. */
    var isTinted = false
    var isDanger = false
    /** Draws the main action of the window in a bright color. */
    var isAccent = false

    /** Tells that the button is filled with a color. */
    private var isFilled: Bool {
        isMain || isDanger
    }

    func makeBody(configuration: Configuration) -> some View {
        Hover { isHovered in
            configuration.label
                .typography(14, isQuiet ? .medium : .semibold).lineLimit(1).fixedSize()
                .foregroundStyle(isAccent ? Palette.accentText : isFilled ? Palette.background : isQuiet && !isHovered ? Palette.muted : Palette.text)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(isAccent ? (isHovered ? Palette.accentHover : Palette.accent) : isFilled ? (isDanger ? Palette.warning : Palette.text).opacity(isHovered ? 0.8 : 1) : isTinted ? (isHovered ? Palette.tintHover : Palette.tint) : !isQuiet ? Palette.card : isHovered ? Palette.hover : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isAccent || isFilled || isQuiet || isTinted ? Color.clear : Palette.control))
                .opacity(configuration.isPressed ? 0.7 : 1)
                .contentShape(Rectangle())
        }
    }
}

extension View {
    /** Draws the panel that holds sections. */
    func panel() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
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

/** Recommendation with a mark that sets it apart from the other texts. */
struct Tip: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lightbulb").font(.system(size: 14)).foregroundStyle(Palette.advice).frame(width: 12, height: 20, alignment: .leading)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            Text(text).typography(14).foregroundStyle(Palette.text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Tip: ", "Парада: ", "Совет: ") + text)
    }
}
