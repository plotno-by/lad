/**
 * @see https://developer.apple.com/documentation/swiftui/view/fixedsize(horizontal:vertical:)
 * @see https://developer.apple.com/documentation/swiftui/view/alignmentguide(_:computevalue:)
 */
import SwiftUI

/** Gray text that explains or adds a detail. */
struct Note: View {
    let text: String
    var size = 14.0
    var weight = Font.Weight.regular
    /** Number of lines after which the middle of the text is cut out, nil to show the whole text. */
    var lineLimit: Int?

    var body: some View {
        Text(text).typography(size, weight).foregroundStyle(Palette.muted)
            .lineLimit(lineLimit).truncationMode(.middle)
            .fixedSize(horizontal: false, vertical: lineLimit == nil)
    }
}

/** State or value at the right edge of a line. */
struct ValueText: View {
    let text: String
    var color = Palette.text
    /** Draws digits of equal width. */
    var hasEqualDigits = false

    var body: some View {
        Group {
            if hasEqualDigits {
                Text(text).typography(14).monospacedDigit()
            } else {
                Text(text).typography(14)
            }
        }
        .foregroundStyle(color)
    }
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
