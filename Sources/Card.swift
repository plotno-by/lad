/**
 * @see https://developer.apple.com/documentation/swiftui/viewbuilder
 */
import SwiftUI

/** Sizes of the tables, the same for all sections. */
enum CardStyle {
    static let headHeight = 48.0
    /** Smallest height of a line. */
    static let lineHeight = 44.0
    /** Space above and below the text of a line without a button. */
    static let textPadding = 12.0
    /** Size of the icon in a line. */
    static let iconSize = 20.0
    static let iconGap = 12.0
}

/** Table of a section: a head, when it has one, and lines with a divider between them. */
struct Card<Item: Identifiable, Head: View, Line: View>: View {
    let items: [Item]
    let hasHead: Bool
    @ViewBuilder let head: Head
    @ViewBuilder let line: (Item) -> Line

    var body: some View {
        VStack(spacing: 0) {
            if hasHead {
                head.padding(.horizontal, SectionStyle.boxPadding).frame(height: CardStyle.headHeight)
            }
            ForEach(items) { item in
                if item.id != items.first?.id {
                    Palette.border.frame(height: 1).padding(.horizontal, SectionStyle.boxPadding)
                } else if hasHead {
                    Palette.line.frame(height: 1)
                }
                line(item)
            }
        }
        .background(Palette.card)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line))
        .padding(.horizontal, -SectionStyle.boxPadding)
    }
}

/** Icon of an app, or a gear for a program without one. */
struct ProgramIcon: View {
    /** Path of the app. */
    let app: String?
    var size = CardStyle.iconSize

    var body: some View {
        Group {
            if let app {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app)).resizable()
            } else {
                Image(systemName: "gearshape.fill").font(.system(size: 16)).foregroundStyle(Palette.muted)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
