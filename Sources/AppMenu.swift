/**
 * @see https://developer.apple.com/documentation/swiftui/openurlaction
 */
import SwiftUI

/** Page of the source code. */
let sourceUrl = URL(string: "https://github.com/plotno-by/lad")!

/** Menu above the version with the author, the source code and the languages. */
struct AppMenu: View {
    @ObservedObject var model: Model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Note(text: tr("The app is free and open source, so anyone can verify that it is safe.", "Праграма распаўсюджваецца бясплатна і з адкрытым зыходным кодам, каб кожны мог пераканацца ў яе бяспецы.", "Программа распространяется бесплатно и с открытым исходным кодом, чтобы любой мог убедиться в её безопасности."), size: 12)
                .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 8)
            item("by plotno") { openURL(studioUrl) }
            item("GitHub") { openURL(sourceUrl) }
            Palette.border.frame(height: 1).padding(.vertical, 6)
            languages
        }
        .padding(6)
        .frame(width: SidebarStyle.menuWidth)
        .foregroundStyle(Palette.text)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 8)
        .background(Button("") { model.isMenuOpen = false }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true))
    }

    /** Codes of the languages in one line with the current one underlined, as in the menu of Sontsa. */
    private var languages: some View {
        HStack(spacing: 4) {
            ForEach(Language.allCases, id: \.self) { language in
                let isCurrent = model.language == language
                Hover { isHovered in
                    Button {
                        model.isMenuOpen = false
                        model.choose(language)
                    } label: {
                        Text(language.rawValue).underline(isCurrent).typography(14)
                            .foregroundStyle(isCurrent ? Palette.text : Palette.muted)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(isHovered ? Palette.hover : .clear, in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.title)
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                }
            }
        }
    }

    private func item(_ title: String, action: @escaping () -> Void) -> some View {
        Hover { isHovered in
            Button {
                model.isMenuOpen = false
                action()
            } label: {
                Text(title).typography(14)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .background(isHovered ? Palette.hover : .clear, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}
