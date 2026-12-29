/**
 * @see https://tailwindcss.com/docs/colors
 * @see https://developer.apple.com/documentation/appkit/nscolor/init(name:dynamicprovider:)
 */
import SwiftUI

/** Colors of the Tailwind palette for the light and the dark appearance. */
enum Palette {
    static let background = pair(0xFFF7ED, 0x0A0A0A)
    static let card = pair(0xFFFFFF, 0x171717)
    static let border = pair(0xE5E5E5, 0x262626)
    static let text = pair(0x0A0A0A, 0xF5F5F5)
    static let muted = pair(0x525252, 0xA1A1A1)
    static let hover = pair(0x0A0A0A, 0x262626, 0.05, 0.6)
    static let accent = pair(0x9810FA, 0x9810FA)
    static let accentHover = pair(0x8200DB, 0x8200DB)
    static let accentText = pair(0xFFFFFF, 0xFFFFFF)
    static let tint = pair(0xE5E5E5, 0x404040)
    static let tintHover = pair(0xD4D4D4, 0x525252)
    static let selected = pair(0x0A0A0A, 0x262626, 0.05, 1)
    static let selectedMuted = pair(0x525252, 0xD4D4D4)
    /** Lines, empty bars and borders on the surface of the open section. */
    static let line = pair(0xD4D4D4, 0x404040)
    static let found = pair(0x0A0A0A, 0x404040, 0.05, 0.5)
    static let warning = pair(0xC10007, 0xFF6467)
    static let advice = pair(0xA65F00, 0xF0B100)
    static let changes = pair(0xF0B100, 0xF0B100)
    static let changesText = pair(0x0A0A0A, 0x0A0A0A)
    static let good = pair(0x497D00, 0x9AE600)
    static let cleanable = pair(0x9AE600, 0x9AE600)
    static let fabric = pair(0x35530E, 0x35530E)
    static let fabricShifted = pair(0x5EA500, 0x5EA500)
    static let fabricCaches = pair(0xBBF451, 0xBBF451)
    static let fabricFull = pair(0x82181A, 0x82181A)
    static let fabricFullShifted = pair(0xC10007, 0xC10007)
    static let fabricEmpty = pair(0xE5E5E5, 0x262626)
    static let chart = pair(0x737373, 0x737373)
    static let chartEmpty = pair(0xE5E5E5, 0x404040)
    static let bar = pair(0xA1A1A1, 0x737373)
    static let windowTitle = pair(0x525252, 0xA1A1A1)

    /** Creates a color that follows the appearance of the window. */
    private static func pair(_ light: Int, _ dark: Int, _ lightAlpha: Double = 1, _ darkAlpha: Double = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
                blue: Double(hex & 255) / 255, alpha: isDark ? darkAlpha : lightAlpha)
        })
    }
}
