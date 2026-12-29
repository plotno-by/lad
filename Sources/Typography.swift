/**
 * @see https://developer.apple.com/documentation/coretext/ctfontdescriptorcreatecopywithvariation(_:_:_:)
 * @see https://tailwindcss.com/docs/font-size
 */
import SwiftUI

/** Font file of the products, read from the app itself. */
private let brandDescriptor: CTFontDescriptor? = Bundle.main.url(forResource: "Commissioner", withExtension: "ttf")
    .flatMap { CTFontManagerCreateFontDescriptorsFromURL($0 as CFURL) as? [CTFontDescriptor] }?.first

/** Identifier of the weight axis of a variable font. */
private let weightAxis = 0x7767_6874

/** Positions of the used weights on the weight axis. */
private let weightValues: [Font.Weight: CGFloat] = [.regular: 400, .medium: 500, .semibold: 600, .bold: 700]

/**
 * Returns the font of the products.
 *
 * - takes the font from the file of the app
 * - sets the weight on the axis of the font
 * - returns the system font when the file is missing
 */
func brandFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> CTFont {
    guard let brandDescriptor else {
        return NSFont.systemFont(ofSize: size)
    }
    let descriptor = CTFontDescriptorCreateCopyWithVariation(brandDescriptor, weightAxis as CFNumber, weightValues[weight] ?? 400)
    return CTFontCreateWithFontDescriptor(descriptor, size, nil)
}

/** Line heights of the Tailwind text sizes, the relaxed one for the long text of size 16. */
private let lineHeights: [CGFloat: CGFloat] = [12: 16, 14: 20, 16: 26, 18: 28, 20: 28, 32: 40]

extension View {
    /** Sets a text size of Tailwind together with its line height. */
    func typography(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        let font = brandFont(size, weight)
        let gap = max(0, (lineHeights[size] ?? size) - NSLayoutManager().defaultLineHeight(for: font))
        return self.font(Font(font)).lineSpacing(gap).padding(.vertical, gap / 2)
    }
}
