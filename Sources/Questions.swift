/**
 * @see https://developer.apple.com/documentation/swiftui/view/overlaypreferencevalue(_:alignment:_:)
 * @see https://developer.apple.com/documentation/swiftui/view/sheet(item:ondismiss:content:)
 */
import SwiftUI

/** Question before an action in the look of the dialogs of the products. */
struct QuestionView: View {
    @ObservedObject var model: Model
    let question: Question

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).typography(18, .semibold).accessibilityAddTraits(.isHeader)
                Text(message).typography(14).foregroundStyle(Palette.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                confirmation
                Button(tr("Cancel", "Скасаваць", "Отмена")) { model.question = nil }
                    .buttonStyle(ControlStyle(isQuiet: true)).keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(width: 448, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card)
    }

    @ViewBuilder
    private var confirmation: some View {
        switch question {
        case .clean:
            Button(tr("Clean", "Ачысціць", "Очистить")) {
                model.question = nil
                model.startCleaning()
            }
            .buttonStyle(ControlStyle(isDanger: true))
        case .background(let rule):
            Button(tr("Allow", "Дазволіць", "Разрешить")) {
                model.question = nil
                model.allowBackground(rule)
            }
            .buttonStyle(ControlStyle(isMain: true)).keyboardShortcut(.defaultAction)
        case .reset:
            Button(ResetText.confirmation) {
                guard !model.isCleaning else {
                    return
                }
                model.question = nil
                resetApp()
            }
            .buttonStyle(ControlStyle(isDanger: true))
            .disabled(model.isCleaning)
            .opacity(model.isCleaning ? 0.5 : 1)
        }
    }

    private var title: String {
        switch question {
        case .reset: return ResetText.title
        case .background: return tr("Allow \(appName) to work in the background?", "Дазволіць \(appName) працаваць у фоне?", "Разрешить \(appName) работать в фоне?")
        case .clean: return tr("Clean \(formatSize(model.cleanable))?", "Ачысціць \(formatSize(model.cleanable))?", "Очистить \(formatSize(model.cleanable))?")
        }
    }

    private var message: String {
        switch question {
        case .reset: return ResetText.message
        case .clean:
            return tr("Deleted forever: \(model.cleanableNames). Your own files stay.", "Выдаліцца назаўсёды: \(model.cleanableNames). Вашы файлы застануцца.", "Удалится навсегда: \(model.cleanableNames). Ваши файлы останутся.")
        case .background:
            return tr("\(appName) will start with the Mac and permanently delete everything in “\(cleanableTitle)” without asking. Your own files stay.", "\(appName) будзе запускацца разам з Mac і без пытанняў выдаляць назаўсёды ўсё з раздзела «\(cleanableTitle)». Вашы файлы застануцца.", "\(appName) будет запускаться вместе с Mac и без вопросов удалять навсегда всё из раздела «\(cleanableTitle)». Ваши файлы останутся.")
        }
    }
}

/** Shows the questions, the list of the cleaning rules and the descriptions of processes over the window. */
struct Questions: ViewModifier {
    @ObservedObject var model: Model

    func body(content: _ViewModifier_Content<Questions>) -> some View {
        content
            .overlayPreferenceValue(MenuAnchor.self) { anchor in
                if model.isChoosingRule, let anchor {
                    GeometryReader { window in
                        Color.clear.contentShape(Rectangle()).onTapGesture { model.isChoosingRule = false }
                        RuleMenu(model: model)
                            .frame(width: window[anchor].maxX, alignment: .trailing)
                            .offset(y: window[anchor].maxY + 4)
                    }
                }
            }
            .overlayPreferenceValue(ExplanationKey.self) { explanation in
                if let explanation {
                    GeometryReader { window in
                        Color.clear.contentShape(Rectangle()).onTapGesture { model.explained = nil }
                        PopupLayout(button: window[explanation.button]) {
                            ExplanationView(explanation: explanation) { model.explained = nil }
                        }
                    }
                }
            }
            .sheet(item: Binding(get: { model.question }, set: { model.question = $0 })) {
                QuestionView(model: model, question: $0).background(QuitPermission()).preferredColorScheme(.dark)
            }
            .background(Color.clear.sheet(isPresented: .constant(!model.steps.isEmpty)) {
                if let access = model.steps.first {
                    AccessView(model: model, access: access).background(QuitPermission()).preferredColorScheme(.dark).interactiveDismissDisabled()
                }
            })
    }
}

extension Model {
    /** Report of the section with the cleanable files. */
    private var cleanableReport: Report? {
        sections.firstIndex { $0.isCleanable }.flatMap { reports[$0] }
    }

    /** Names of the kinds with the bytes that the cleaning deletes from them. */
    private var cleanableSizes: [(name: String, size: Int64)] {
        (cleanableReport?.rows ?? []).map { ($0.title.prefix(1).lowercased() + $0.title.dropFirst(), cleanableSize($0, excluding: excluded)) }
            .filter { $0.size > 0 }
    }

    /** Bytes that the cleaning deletes, zero until they are known. */
    var cleanable: Int64 {
        cleanableSizes.map(\.size).reduce(0, +)
    }

    /** Names and sizes of the files that the cleaning deletes. */
    var cleanableNames: String {
        cleanableSizes.map { "\($0.name) \(formatSize($0.size))" }.joined(separator: ", ")
    }
}
