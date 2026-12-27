/**
 * @see https://developer.apple.com/documentation/swiftui/layout
 * @see https://developer.apple.com/documentation/swiftui/accessibilityfocusstate
 */
import SwiftUI

/** Process of macOS that is explained, with the place of its button. */
struct Explanation {
    let title: String
    let process: SystemProcess
    let button: Anchor<CGRect>
}

/** Passes the explained process from its row to the window. */
struct ExplanationKey: PreferenceKey {
    static let defaultValue: Explanation? = nil

    static func reduce(value: inout Explanation?, nextValue: () -> Explanation?) {
        value = value ?? nextValue()
    }
}

/** Button beside the name of a process of macOS that opens its description. */
struct ExplanationButton: View {
    let title: String
    let process: SystemProcess
    let isOpen: Bool
    let toggle: () -> Void
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        Hover { isHovered in
            Button(action: toggle) {
                Image(systemName: "info.circle").font(.system(size: 14)).foregroundStyle(isHovered || isOpen ? Palette.text : Palette.muted)
                    .frame(width: 20, height: 20).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(tr("What this process does", "Што робіць гэты працэс", "Что делает этот процесс"))
            .accessibilityLabel(tr("What \(title) does", "Што робіць \(title)", "Что делает \(title)"))
            .accessibilityFocused($isFocused)
        }
        .anchorPreference(key: ExplanationKey.self, value: .bounds) { isOpen ? Explanation(title: title, process: process, button: $0) : nil }
        .onChange(of: isOpen) { _, isOpen in
            if !isOpen {
                isFocused = true
            }
        }
    }
}

/** Description of a process of macOS in the look of the menus of the products. */
struct ExplanationView: View {
    let explanation: Explanation
    let close: () -> Void
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(explanation.process.about.text).typography(14).accessibilityFocused($isFocused)
            Text(explanation.process.reason.text).typography(14).foregroundStyle(Palette.muted)
            Text(explanation.process.advice.text).typography(14).foregroundStyle(Palette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .frame(width: 320, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 8)
        .background(Button("", action: close).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(explanation.title)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .onAppear { isFocused = true }
        .onDisappear(perform: close)
    }
}

/**
 * Places a popup beside a button.
 *
 * - centers the popup on the button and keeps it inside the window
 * - puts it below the button, or above when there is no room below
 */
struct PopupLayout: Layout {
    let button: CGRect
    /** Distance from the button. */
    private let gap = 4.0
    /** Smallest distance from the edges of the window. */
    private let margin = 8.0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for popup in subviews {
            let size = popup.sizeThatFits(.unspecified)
            let x = max(margin, min(button.midX - size.width / 2, bounds.width - size.width - margin))
            let below = button.maxY + gap
            let y = below + size.height + margin <= bounds.height ? below : max(margin, button.minY - gap - size.height)
            popup.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: .unspecified)
        }
    }
}
