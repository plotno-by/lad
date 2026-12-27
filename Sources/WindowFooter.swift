/**
 * @see https://developer.apple.com/documentation/swiftui/link
 */
import SwiftUI

/** Page of the source code. */
let sourceUrl = URL(string: "https://github.com/plotno-by/lad")!

/** Strip at the end of the window with the author, the version, the source code and the languages. */
struct WindowFooter: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                StudioLink().typography(12).foregroundStyle(Palette.muted)
                Text(tr("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")", "Версія \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")", "Версия \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")"))
                    .typography(12).foregroundStyle(Palette.muted)
                Link(destination: sourceUrl) {
                    Text("GitHub").typography(12).underline().foregroundStyle(Palette.muted)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                LanguageButtons(model: model)
            }
            Text(tr("The app is free and open source, so anyone can verify that it is safe.", "Праграма распаўсюджваецца бясплатна і з адкрытым зыходным кодам, каб кожны мог пераканацца ў яе бяспецы.", "Программа распространяется бесплатно и с открытым исходным кодом, чтобы любой мог убедиться в её безопасности."))
                .typography(12).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 44)
        .padding(.vertical, 20)
        .frame(maxWidth: 896)
        .frame(maxWidth: .infinity)
        .background(Palette.footer)
    }
}
