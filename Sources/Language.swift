/**
 * @see https://developer.apple.com/documentation/foundation/locale/preferredlanguages
 * @see https://developer.apple.com/documentation/foundation/bytecountformatstyle
 */
import Foundation

/** Language of the window. */
enum Language: String, CaseIterable {
    case en
    case be
    case ru

    /** Name of the language in the language itself. */
    var title: String {
        switch self {
        case .en: return "English"
        case .be: return "Беларуская"
        case .ru: return "Русский"
        }
    }

    /** Locale for dates and sizes. */
    var locale: Locale {
        Locale(identifier: rawValue)
    }

    /** Chosen language, or the first supported language of macOS. */
    static var current: Language = {
        if let saved = UserDefaults.standard.string(forKey: "language").flatMap(Language.init) {
            return saved
        }
        return Locale.preferredLanguages.lazy.compactMap { Language(rawValue: String($0.prefix(2))) }.first ?? .en
    }()
}

/** Returns the text in the current language. */
func tr(_ en: String, _ be: String, _ ru: String) -> String {
    switch Language.current {
    case .en: return en
    case .be: return be
    case .ru: return ru
    }
}

/** Text in every language, for values that outlive a change of the language. */
struct Phrase: Decodable {
    let en: String
    let be: String
    let ru: String

    init(_ en: String, _ be: String, _ ru: String) {
        self.en = en
        self.be = be
        self.ru = ru
    }

    /** Text in the current language. */
    var text: String {
        tr(en, be, ru)
    }
}

/** Tells that macOS is in Russian. */
private var isMacRussian: Bool {
    Locale.preferredLanguages.first?.hasPrefix("ru") == true
}

/** Command of the macOS settings that removes a VPN profile, in Russian when macOS is in Russian, otherwise in English. */
var vpnRemovalCommand: String {
    let name = isMacRussian ? "Удалить конфигурацию" : "Remove Configuration"
    return tr("“\(name)”", "«\(name)»", "«\(name)»")
}

/** Page of the macOS settings that a text mentions. */
enum SettingsPage {
    case location
    case localNetwork
    case automation
    case files
    case login
    case battery

    /**
     * Path to the page.
     *
     * - takes the names in Russian when macOS is in Russian, otherwise in English
     * - puts them in the quotation marks of the current language
     */
    var path: String {
        let isRussian = isMacRussian
        let names: [String]
        switch self {
        case .location: names = isRussian ? ["Конфиденциальность и безопасность", "Службы геолокации"] : ["Privacy & Security", "Location Services"]
        case .localNetwork: names = isRussian ? ["Конфиденциальность и безопасность", "Локальная сеть"] : ["Privacy & Security", "Local Network"]
        case .automation: names = isRussian ? ["Конфиденциальность и безопасность", "Автоматизация"] : ["Privacy & Security", "Automation"]
        case .files: names = isRussian ? ["Конфиденциальность и безопасность", "Файлы и папки"] : ["Privacy & Security", "Files & Folders"]
        case .login: names = isRussian ? ["Основные", "Объекты входа и расширения"] : ["General", "Login Items & Extensions"]
        case .battery: names = isRussian ? ["Аккумулятор"] : ["Battery"]
        }
        return names.map { tr("“\($0)”", "«\($0)»", "«\($0)»") }.joined(separator: ", ")
    }
}

/** Joins a number with the English form of the noun. */
func plural(_ number: Int, _ one: String, _ many: String) -> String {
    "\(number) \(number == 1 ? one : many)"
}

/** Joins a number with the form of the noun that Russian and Belarusian grammar requires. */
func count(_ number: Int, _ one: String, _ few: String, _ many: String) -> String {
    let tens = number % 100
    let units = number % 10
    if units == 1 && tens != 11 {
        return "\(number) \(one)"
    }
    return "\(number) \((2...4).contains(units) && !(12...14).contains(tens) ? few : many)"
}

/** Formats a share of a hundred in the current language. */
func formatPercent(_ value: Int) -> String {
    tr("\(value)%", "\(value)\u{a0}%", "\(value)\u{a0}%")
}

/** Formats a number of bytes in the given style and in the current language, zero as a digit. */
func formatBytes(_ bytes: Int64, _ style: ByteCountFormatStyle.Style) -> String {
    bytes.formatted(ByteCountFormatStyle(style: style, spellsOutZero: false, locale: Language.current.locale))
}

/** Formats a number of bytes for display. */
func formatSize(_ bytes: Int64) -> String {
    formatBytes(bytes, .file)
}

/** Formats the time passed since a date as a number of days. */
func formatAge(_ date: Date) -> String {
    let days = Int(Date().timeIntervalSince(date) / 86400)
    return days < 1
        ? tr("less than a day", "менш за дзень", "меньше дня")
        : tr(plural(days, "day", "days"), count(days, "дзень", "дні", "дзён"), count(days, "день", "дня", "дней"))
}
