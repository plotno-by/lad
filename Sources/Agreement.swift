/**
 * @see https://developer.apple.com/documentation/foundation/jsondecoder
 * @see https://developer.apple.com/documentation/swiftui/view/scrollindicatorsflash(onappear:)
 * @see https://developer.apple.com/documentation/swiftui/view/accessibilitylabel(_:)
 */
import SwiftUI

/** User agreement with the history of its changes. */
struct Agreement: Decodable {
    /** Part of the agreement. */
    struct Section: Decodable {
        let title: Phrase
        let text: Phrase
    }

    /** Differences of one version from the previous one. */
    struct Change: Decodable {
        let version: Int
        let attention: [Phrase]
        let added: [Phrase]
        let removed: [Phrase]
    }

    let version: Int
    /** Day from which the version applies. */
    let date: String
    let sections: [Section]
    let changes: [Change]

    /** Agreement from the resources of the app. */
    static let current: Agreement = {
        guard let url = Bundle.main.url(forResource: "agreement", withExtension: "json"), let data = try? Data(contentsOf: url),
            let agreement = try? JSONDecoder().decode(Agreement.self, from: data)
        else {
            fatalError("The agreement is missing from the app")
        }
        return agreement
    }()

    /** Version that the user accepted, zero before the first launch. */
    static var accepted: Int {
        UserDefaults.standard.integer(forKey: "agreement")
    }

    /** Day of the version in the current language, written as on the legal pages of the products. */
    var day: String {
        let locale = Language.current == .en ? Locale(identifier: "en_GB") : Language.current.locale
        let style = Date.ISO8601FormatStyle().year().month().day()
        return (try? Date(date, strategy: style))
            .map { $0.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale, timeZone: .gmt)) }?
            .replacingOccurrences(of: "\\sг\\.$", with: " года", options: .regularExpression) ?? date
    }
}

/** Agreement that fills the window until the user accepts it. */
struct AgreementView: View {
    @ObservedObject var model: Model
    /** Version that the user accepted before. */
    var accepted = Agreement.accepted
    /** Shows the whole text without scrolling. */
    var isWhole = false
    private let agreement = Agreement.current

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isUpdate ? tr("The agreement has changed", "Пагадненне змянілася", "Соглашение изменилось") : tr("User agreement", "Карыстальніцкае пагадненне", "Пользовательское соглашение"))
                    .typography(20, .semibold).accessibilityAddTraits(.isHeader)
                HStack(spacing: 0) {
                    StudioLink()
                    Text(tr(" · Version \(agreement.version), effective from \(agreement.day)", " · Версія \(agreement.version), дзейнічае з \(agreement.day)", " · Версия \(agreement.version), действует с \(agreement.day)"))
                }
                    .typography(12).foregroundStyle(Palette.muted)
            }
            .inColumn().padding(.top, headerHeight + 16).padding(.bottom, 20)
            Palette.border.frame(height: 1)
            if isWhole {
                text
            } else {
                ScrollView { text }.scrollIndicatorsFlash(onAppear: true)
            }
            Palette.border.frame(height: 1)
            HStack(spacing: 8) {
                LanguageButtons(model: model)
                Spacer(minLength: 16)
                Button(tr("Quit", "Выйсці", "Выйти")) { NSApp.terminate(nil) }
                    .buttonStyle(ControlStyle(isQuiet: true)).keyboardShortcut(.cancelAction)
                Button(tr("I agree", "Згодны", "Согласен"), action: model.acceptAgreement)
                    .buttonStyle(ControlStyle(isAccent: true)).keyboardShortcut(.return, modifiers: .command)
            }
            .inColumn().padding(.vertical, 20)
        }
        .foregroundStyle(Palette.text)
        .background(Palette.background)
    }

    private var isUpdate: Bool {
        accepted > 0
    }

    /** Changes since the accepted version, then the sections. */
    private var text: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isUpdate {
                changes
            }
            VStack(alignment: .leading, spacing: 40) {
                ForEach(agreement.sections.indices, id: \.self) { index in
                    section(index)
                }
            }
            .inColumn().padding(.vertical, 32)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /** Draws a section. */
    private func section(_ index: Int) -> some View {
        let paragraphs = agreement.sections[index].text.text.components(separatedBy: "\n")
        return VStack(alignment: .leading, spacing: 12) {
            Text(agreement.sections[index].title.text).typography(18, .semibold)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(paragraphs.indices, id: \.self) { position in
                    Text(paragraphs[position]).typography(16)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /** Differences that the user has not seen, by kind, on a filled strip. */
    private var changes: some View {
        let unseen = agreement.changes.filter { $0.version > accepted }
        return VStack(alignment: .leading, spacing: 12) {
            changeList(tr("Pay attention", "Звярніце ўвагу", "Обратите внимание"), unseen.flatMap(\.attention), symbol: "exclamationmark.triangle.fill")
            changeList(tr("Added", "Дададзена", "Добавилось"), unseen.flatMap(\.added), symbol: "plus.circle.fill")
            changeList(tr("Removed", "Выдалена", "Удалилось"), unseen.flatMap(\.removed), symbol: "minus.circle.fill")
        }
        .inColumn().padding(.vertical, 20)
        .foregroundStyle(Palette.changesText)
        .background(Palette.changes)
    }

    /** Draws the changes of one kind, nothing when there are none. */
    @ViewBuilder
    private func changeList(_ title: String, _ items: [Phrase], symbol: String) -> some View {
        if !items.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                Mark(symbol: symbol, color: Palette.changesText)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).typography(14, .semibold).accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(items.indices, id: \.self) { index in
                            Text(items[index].text).typography(16).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }
}

extension View {
    /** Puts a view into the column of the agreement, about 70 characters wide, in the middle of the window. */
    fileprivate func inColumn() -> some View {
        frame(maxWidth: 576, alignment: .leading).padding(.horizontal, 44).frame(maxWidth: .infinity)
    }
}

/** Site of the studio in the current language. */
var studioUrl: URL {
    URL(string: "https://plotno.by" + (Language.current == .en ? "" : "/" + Language.current.rawValue))!
}

/** Name of the studio with a link to its site in the current language. */
struct StudioLink: View {
    var body: some View {
        HStack(spacing: 0) {
            Text("by ")
            Link(destination: studioUrl) {
                Text("plotno").underline()
            }
            .buttonStyle(.plain)
        }
    }
}

/** Codes of the languages, the current one underlined. */
struct LanguageButtons: View {
    @ObservedObject var model: Model

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Language.allCases, id: \.self) { language in
                let isCurrent = model.language == language
                Button { model.choose(language) } label: {
                    Hover { isHovered in
                        Text(language.rawValue).typography(12)
                            .foregroundStyle(isCurrent || isHovered ? Palette.text : Palette.muted)
                            .overlay(alignment: .bottom) {
                                (isCurrent ? Palette.text : Color.clear).frame(height: 1)
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language.title)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .padding(.vertical, -8)
    }
}
