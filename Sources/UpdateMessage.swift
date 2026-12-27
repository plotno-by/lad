/**
 * @see https://developer.apple.com/documentation/swiftui/openwindowaction
 * @see https://developer.apple.com/documentation/accessibility/accessibilitynotification/announcement
 */
import SwiftUI

/** Message about a new version in the lower right corner of the window. */
struct UpdateMessage: View {
    @ObservedObject var updates = Updates.shared
    /** Language of the window, whose change draws the texts again. */
    let language: Language
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            if updates.isVisible {
                message
            }
        }
        .onAppear { updates.showWindow = { openWindow(id: "main") } }
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).typography(14, .semibold).accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                details
            }
            if hasButtons {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    button(tr("Hide", "Схаваць", "Скрыть"), isDevelopment ? "⌃⌥⌘U" : "⌥⌘U", action: updates.hide)
                        .buttonStyle(ControlStyle(isQuiet: true))
                    button(isFailed ? tr("Try again", "Паўтарыць", "Повторить") : tr("Update", "Абнавіць", "Обновить"), isDevelopment ? "⌃⌘U" : "⌘U", action: updates.proceed)
                        .buttonStyle(ControlStyle(isMain: true))
                }
            }
        }
        .padding(16)
        .frame(width: 320, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 8)
        .padding(16)
        .onChange(of: title, initial: true) { AccessibilityNotification.Announcement(title).post() }
    }

    private var isFailed: Bool {
        if case .failed = updates.stage {
            return true
        }
        return false
    }

    private var hasButtons: Bool {
        updates.stage == .idle || isFailed
    }

    private var title: String {
        switch updates.stage {
        case .idle: return "\(appName): " + tr("update available", "ёсць абнаўленне", "есть обновление")
        case .checking: return tr("Checking for updates…", "Правяраем абнаўленні…", "Проверяем обновления…")
        case .latest: return tr("You have the latest version", "У вас апошняя версія", "У вас последняя версия")
        case .downloading: return tr("Downloading the update…", "Спампоўваем абнаўленне…", "Скачиваем обновление…")
        case .installing: return tr("Installing the update. The app will restart…", "Усталёўваем абнаўленне. Праграма перазапусціцца…", "Устанавливаем обновление. Приложение перезапустится…")
        case .failed(.check, _): return tr("Could not check for updates", "Не атрымалася праверыць абнаўленні", "Не удалось проверить обновления")
        case .failed(.download, _): return tr("Could not download the update", "Не атрымалася спампаваць абнаўленне", "Не удалось скачать обновление")
        case .failed(.install, _): return tr("Could not install the update", "Не атрымалася ўсталяваць абнаўленне", "Не удалось установить обновление")
        }
    }

    /** Versions, progress or the reason of the failure under the title. */
    @ViewBuilder
    private var details: some View {
        switch updates.stage {
        case .idle:
            VStack(spacing: 4) {
                version(tr("Your version", "Ваша версія", "Ваша версия"), Version.current, .regular)
                version(tr("New version", "Новая версія", "Новая версия"), updates.found, .semibold)
            }
            .padding(.top, 4)
        case .latest:
            Text("\(appName) \(Version.current?.text ?? "")").typography(14).foregroundStyle(Palette.muted)
        case .downloading(let percent):
            Palette.border.frame(height: 4)
                .overlay(alignment: .leading) { Palette.text.frame(width: 288 * Double(percent) / 100) }
                .clipShape(RoundedRectangle(cornerRadius: 2))
                .padding(.top, 8)
                .accessibilityElement()
                .accessibilityLabel(title)
                .accessibilityValue(formatPercent(percent))
        case .failed(_, let failure):
            Text(reason(failure)).typography(14).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        case .checking, .installing:
            EmptyView()
        }
    }

    private func version(_ name: String, _ version: Version?, _ weight: Font.Weight) -> some View {
        HStack(spacing: 16) {
            Text(name).typography(14).foregroundStyle(Palette.muted)
            Spacer(minLength: 0)
            Text(version?.text ?? "").typography(14, weight).monospacedDigit().textSelection(.enabled)
        }
    }

    private func button(_ title: String, _ keys: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                Text(keys).typography(13).opacity(0.7).accessibilityHidden(true)
            }
        }
    }

    /** Explains a failure. */
    private func reason(_ failure: UpdateFailure) -> String {
        switch failure {
        case .connection: return tr("No connection to the update server.", "Няма сувязі з серверам абнаўленняў.", "Нет связи с сервером обновлений.")
        case .signature: return tr("The file did not pass the signature check, so it was not installed.", "Файл не прайшоў праверку подпісу, таму не ўсталяваны.", "Файл не прошёл проверку подписи, поэтому не установлен.")
        case .location: return tr("Move \(appName) to the Applications folder, open it from there and try again.", "Перамясціце \(appName) у папку «Праграмы», адкрыйце адтуль і паспрабуйце яшчэ раз.", "Переместите \(appName) в папку «Программы», откройте оттуда и попробуйте ещё раз.")
        case .permission: return tr("You have no permission to change the folder with \(appName). Ask the administrator of the Mac.", "Няма правоў на змяненне папкі з \(appName). Звярніцеся да адміністратара Mac.", "Нет прав на изменение папки с \(appName). Обратитесь к администратору Mac.")
        case .other: return tr("Try again or download the new version from the website.", "Паспрабуйце яшчэ раз або спампуйце новую версію з сайта.", "Попробуйте ещё раз или скачайте новую версию с сайта.")
        }
    }
}
