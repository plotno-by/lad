/**
 * @see https://developer.apple.com/documentation/foundation/jsondecoder
 * @see https://developer.apple.com/documentation/swiftui/view/interactivedismissdisabled(_:)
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

    /** Day of the version in the current language. */
    var day: String {
        let style = Date.ISO8601FormatStyle().year().month().day()
        return (try? Date(date, strategy: style))
            .map { $0.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: Language.current.locale, timeZone: .gmt)) } ?? date
    }
}

/** Dialog that shows the agreement until the user accepts it. */
struct AgreementView: View {
    @ObservedObject var model: Model
    /** Version that the user accepted before. */
    var accepted = Agreement.accepted
    /** Shows the whole text without scrolling. */
    var isWhole = false
    private let agreement = Agreement.current

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                Text("by Plotno").typography(12).foregroundStyle(Palette.muted)
                Spacer(minLength: 0)
                LanguageButtons(model: model)
            }
            .padding(.horizontal, 24).padding(.top, 20)
            Text(isUpdate ? tr("The agreement has changed", "Пагадненне змянілася", "Соглашение изменилось") : tr("User agreement", "Карыстальніцкае пагадненне", "Пользовательское соглашение"))
                .typography(24, .semibold).padding(.horizontal, 24).padding(.top, 16)
            Text(tr("Version \(agreement.version), \(agreement.day)", "Версія \(agreement.version), \(agreement.day)", "Версия \(agreement.version), \(agreement.day)"))
                .typography(12).foregroundStyle(Palette.muted).padding(.horizontal, 24).padding(.top, 4).padding(.bottom, 16)
            Palette.border.frame(height: 1)
            if isWhole {
                text
            } else {
                ScrollView { text }
            }
            Palette.border.frame(height: 1)
            HStack(spacing: 8) {
                Spacer()
                Button(tr("Quit", "Выйсці", "Выйти")) { NSApp.terminate(nil) }
                    .buttonStyle(ControlStyle()).keyboardShortcut(.cancelAction)
                Button(tr("I agree", "Згодны", "Согласен"), action: model.acceptAgreement)
                    .buttonStyle(ControlStyle(isMain: true)).keyboardShortcut(.return, modifiers: .command)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
        }
        .foregroundStyle(Palette.text)
        .background(Palette.card)
    }

    private var isUpdate: Bool {
        accepted > 0
    }

    /** Changes since the accepted version, then the agreement. */
    private var text: some View {
        VStack(alignment: .leading, spacing: 20) {
            if isUpdate {
                changes
            }
            ForEach(agreement.sections.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 4) {
                    Text(agreement.sections[index].title.text).typography(14, .semibold)
                    ForEach(agreement.sections[index].text.text.components(separatedBy: "\n"), id: \.self) { paragraph in
                        Text(paragraph).typography(14).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24).padding(.vertical, 20)
    }

    /** Differences that the user has not seen, by kind. */
    private var changes: some View {
        let unseen = agreement.changes.filter { $0.version > accepted }
        return VStack(alignment: .leading, spacing: 16) {
            changeList(tr("Pay attention", "Звярніце ўвагу", "Обратите внимание"), unseen.flatMap(\.attention))
            changeList(tr("Added", "Дададзена", "Добавилось"), unseen.flatMap(\.added))
            changeList(tr("Removed", "Выдалена", "Удалилось"), unseen.flatMap(\.removed))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .foregroundStyle(Palette.changesText)
        .background(Palette.changes, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func changeList(_ title: String, _ items: [Phrase]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).typography(14, .semibold)
                ForEach(items.indices, id: \.self) { index in
                    Text(items[index].text).typography(14).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/** Names of the languages, the current one highlighted. */
struct LanguageButtons: View {
    @ObservedObject var model: Model

    var body: some View {
        HStack(spacing: 16) {
            ForEach(Language.allCases, id: \.self) { language in
                Button { model.choose(language) } label: {
                    Text(language.title).typography(14, model.language == language ? .semibold : .medium)
                        .foregroundStyle(model.language == language ? Palette.text : Palette.muted)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.language == language ? .isSelected : [])
            }
        }
    }
}
