/**
 * @see https://developer.apple.com/documentation/swiftui/view/overlaypreferencevalue(_:alignment:_:)
 * @see https://developer.apple.com/documentation/swiftui/view/sheet(item:ondismiss:content:)
 */
import SwiftUI

/** Question before an action in the look of the dialogs of the products. */
struct QuestionView: View {
    @ObservedObject var model: Model
    let question: Question
    /** Tells that the data goes to the Trash together with the app. */
    private var removesData = State(initialValue: true)

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).typography(18, .semibold).accessibilityAddTraits(.isHeader)
                Note(text: message)
            }
            .fixedSize(horizontal: false, vertical: true)
            if case .removal(_, _, let data?) = question, !data.paths.isEmpty {
                let text = "Remove app data"
                Toggle(tr(text, text, text), isOn: removesData.projectedValue).toggleStyle(CheckboxStyle())
            }
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                if !isOnlyMessage {
                    Button(tr("Cancel", "Скасаваць", "Отмена")) { model.question = nil }
                        .buttonStyle(ControlStyle(isQuiet: true)).keyboardShortcut(.cancelAction)
                }
                confirmation
            }
        }
        .padding(24)
        .frame(width: 448, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card)
    }

    /** Tells that the window has nothing to cancel. */
    private var isOnlyMessage: Bool {
        switch question {
        case .failure, .stillRunning, .startupFailure, .erasureFailure: return true
        default: return false
        }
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
            .buttonStyle(ControlStyle(isAccent: true)).keyboardShortcut(.defaultAction)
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
        case .removal(let removal, let isRunning, let data):
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                let text = "Open \(item.browser.name)"
                Button(tr(text, text, text)) {
                    model.question = nil
                    model.openExtension(removal, copies)
                }
                .buttonStyle(ControlStyle()).keyboardShortcut(.defaultAction)
            } else {
                let text = isForever(removal) ? "Delete" : isRunning ? "Quit and Remove" : "Remove"
                Button(tr(text, text, text)) {
                    model.question = nil
                    model.startRemoval(removal, quits: isRunning, data: removesData.wrappedValue ? data?.paths ?? [] : [])
                }
                .buttonStyle(ControlStyle(isDanger: true))
            }
        case .erasure(let erasure):
            Button(erasure.label) {
                model.question = nil
                model.startErasing(erasure)
            }
            .buttonStyle(ControlStyle(isDanger: true))
            .disabled(model.isCleaning)
            .opacity(model.isCleaning ? 0.5 : 1)
        case .forcing(let target):
            let text = "Force Quit"
            Button(tr(text, text, text)) {
                model.question = nil
                model.startEnding(target, isForced: true)
            }
            .buttonStyle(ControlStyle(isDanger: true))
        case .startup(let program):
            let text = program.action == .turnOff ? "Turn off" : "Remove"
            Button(tr(text, text, text)) {
                model.question = nil
                model.startStartup(program)
            }
            .buttonStyle(ControlStyle(isDanger: true))
        case .failure, .stillRunning, .startupFailure, .erasureFailure:
            Button("OK") { model.question = nil }.buttonStyle(ControlStyle()).keyboardShortcut(.defaultAction)
        }
    }

    private var title: String {
        switch question {
        case .removal(let removal, let isRunning, _):
            if case .file(let origin) = removal.kind {
                let text = fileTitle(removal, origin, isRunning: isRunning)
                return tr(text, text, text)
            }
            var text = isRunning ? "Quit \(removal.title) and move it to the Trash?" : "Move \(removal.title) to the Trash?"
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                text = "Remove \(removal.title) in \(item.browser.name)"
            }
            return tr(text, text, text)
        case .failure(let removal, let failure):
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                let text = failure == .closed ? "Allow access to \(item.browser.name)" : "The page of \(removal.title) did not open"
                return tr(text, text, text)
            }
            let text = failure == .data ? "Data of \(removal.title) was not removed" : failure == .running ? "\(removal.app.map { FileManager.default.displayName(atPath: $0).replacingOccurrences(of: ".app", with: "") } ?? removal.title) is still open" : failure == .closed ? "Allow access to Finder" : "\(sentence(removal.title)) was not removed"
            return tr(text, text, text)
        case .erasure(let erasure): return erasure.title
        case .erasureFailure(let erasure): return erasure.failure.title
        case .forcing(let target):
            let text = "\(target.name) did not quit"
            return tr(text, text, text)
        case .startup(let program):
            let text = program.action == .turnOff ? "Turn off \(program.title) in the background?" : "Remove \(program.title) from startup?"
            return tr(text, text, text)
        case .startupFailure(let program, let failure):
            let text = failure == .closed ? "Allow access to System Events" : program.isRemoved ? "\(program.title) was not restored" : "\(program.title) was not removed from startup"
            return tr(text, text, text)
        case .stillRunning(let target):
            let text = "\(target.name) is still running"
            return tr(text, text, text)
        case .reset: return ResetText.title
        case .background: return tr("Allow \(appName) to work in the background?", "Дазволіць \(appName) працаваць у фоне?", "Разрешить \(appName) работать в фоне?")
        case .clean where model.isCountingCleanable:
            let text = "Clean now?"
            return tr(text, text, text)
        case .clean: return tr("Clean \(formatSize(model.cleanable))?", "Ачысціць \(formatSize(model.cleanable))?", "Очистить \(formatSize(model.cleanable))?")
        }
    }

    /** Begins a sentence with a name. The names of files stay as they are. */
    private func sentence(_ name: String) -> String {
        name.hasPrefix("the ") || name == "other apps" ? name.prefix(1).uppercased() + name.dropFirst() : name
    }

    /** Tells that the item cannot go to the Trash. */
    private func isForever(_ removal: Removal) -> Bool {
        if case .file(let origin) = removal.kind {
            return origin.isForever
        }
        return false
    }

    /** Question before the removal of a file. */
    private func fileTitle(_ removal: Removal, _ origin: FileOrigin, isRunning: Bool) -> String {
        if origin.isForever {
            return "Delete \(removal.title) forever?"
        }
        let name: String
        switch origin {
        case .copies: name = removal.paths.count == 1 ? "a copy of \(removal.title)" : "\(removal.paths.count) copies of \(removal.title)"
        case .cache: name = "the cache of \(removal.title)"
        default: name = removal.title
        }
        let app = removal.app.map { FileManager.default.displayName(atPath: $0).replacingOccurrences(of: ".app", with: "") } ?? ""
        return isRunning ? "Quit \(app) and move \(origin == .cache ? "its cache" : name) to the Trash?" : "Move \(name) to the Trash?"
    }

    /** Tells which data of an app stays on the Mac and why, empty when all of it can go. */
    private func dataNote(_ data: AppData?) -> String {
        guard let data else {
            return ""
        }
        if data.hasCopy {
            return " Its data stays, because another copy of the app uses it."
        }
        return (data.hasDocuments ? " Its folder with your documents stays." : "")
            + (hasFullAccess() ? "" : " Some of its data may stay. To remove all of it, first give \(appName) full access to the disk.")
    }

    /** Tells what the removal from the startup changes and whether it can be undone. */
    private func startupMessage(_ program: StartupProgram) -> String {
        let canReturn = program.items.contains { $0.kind != .login || !$0.path.isEmpty }
        return (program.app == nil ? "" : "The app itself stays on the Mac. ")
            + (canReturn ? "You can restore it in this list later." : "It cannot be restored, because the app is not installed.")
            + (program.items.contains(where: \.isSystem) ? " macOS will ask for your password." : "")
    }

    private var message: String {
        switch question {
        case .removal(let removal, _, let data):
            let paths = removal.paths.map { $0.replacingOccurrences(of: home + "/", with: "~/") }.joined(separator: "\n")
            let webApp = removal.kind == .app ? removal.paths.first.flatMap(WebApp.read) : nil
            let text: String
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                text = (copies.count > 1
                    ? "It is in \(copies.count) profiles of \(item.browser.name). Its page will open in each of them. Click Remove there."
                    : "Its page will open in \(item.browser.name). Click Remove there.")
                    + " If sync is on, the extension will also be removed from your other computers."
            } else if case .file(let origin) = removal.kind {
                text = removal.consequence(origin)
            } else if removal.kind == .safari {
                text = "This extension is part of the \(removal.title) app, so the whole app will go to the Trash. To keep the app, turn off the extension in Safari settings." + dataNote(data)
            } else if case .safari = webApp {
                text = "This app was installed from Safari. Without its data you will be signed out of the site in it." + dataNote(data)
            } else if let webApp, let browser = webApp.browser {
                text = "This app was installed from \(browser). Its data stays there, and \(browser) can bring the app back. To remove it completely, open \(webApp.page)."
            } else if removal.kind == .app {
                text = "To free \(removal.size), empty the Trash afterwards." + dataNote(data)
            } else {
                text = "\(removal.size). Settings and files of this app will go too:\n\(paths)"
            }
            return tr(text, text, text)
        case .failure(let removal, let failure):
            let text: String
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                text = failure == .closed
                    ? "Turn on \(item.browser.fullName) for \(appName) in the settings: \(SettingsPage.automation.path)."
                    : "Open \(item.browser.scheme)://extensions in \(item.browser.name) and remove it there."
                return tr(text, text, text)
            }
            switch failure {
            case .running: text = "It may be waiting for your answer. Nothing was removed. Quit it, then click Remove again."
            case .closed: text = "Turn on Finder for \(appName) in the settings: \(SettingsPage.automation.path)."
            case .data: text = "The app is in the Trash, but its data stays on the Mac."
            case .installed: text = "Its app may still be on this Mac."
            case .used(let program): text = program.isEmpty ? "Something is using it now. Try again later." : "\(program) is using it. Quit it, then click Remove again."
            case .changed: text = "The copies are no longer the same."
            case .container: text = "A container uses this image. Delete the container in Docker first."
            case .unknown where isForever(removal): text = "Try again later."
            case .cancelled, .unknown: text = "Try to do it in Finder."
            }
            return tr(text, text, text)
        case .erasure(let erasure): return erasure.message
        case .erasureFailure(let erasure): return erasure.failure.message
        case .forcing(let target):
            let hint = target.isApp ? "It may be asking you to save your work, so check its window first. " : ""
            let text = hint + "If you force it to quit, unsaved work will be lost."
            return tr(text, text, text)
        case .startup(let program):
            let text = startupMessage(program)
            return tr(text, text, text)
        case .startupFailure(_, let failure):
            let text = failure == .closed ? "Turn on System Events for \(appName) in the settings: \(SettingsPage.automation.path)." : "Try to do it in the settings: General → Login Items & Extensions."
            return tr(text, text, text)
        case .stillRunning:
            let text = "macOS did not end it. Try to do it in Activity Monitor."
            return tr(text, text, text)
        case .reset: return ResetText.message
        case .clean:
            return tr("Deleted forever: \(model.cleanableNames). Your own files stay.", "Выдаліцца назаўсёды: \(model.cleanableNames). Вашы файлы застануцца.", "Удалится навсегда: \(model.cleanableNames). Ваши файлы останутся.")
        case .background:
            return tr("\(appName) will start with the Mac and permanently delete everything in “\(cachesPhrase.text)”, “\(cleanableTitle)” and “\(buildsPhrase.text)” without asking. Your own files stay.", "\(appName) будзе запускацца разам з Mac і без пытанняў выдаляць назаўсёды ўсё з раздзелаў «\(cachesPhrase.text)», «\(cleanableTitle)» і «\(buildsPhrase.text)». Вашы файлы застануцца.", "\(appName) будет запускаться вместе с Mac и без вопросов удалять навсегда всё из разделов «\(cachesPhrase.text)», «\(cleanableTitle)» и «\(buildsPhrase.text)». Ваши файлы останутся.")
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
    /** Names of the kinds with the bytes that the cleaning deletes from them, empty until every section with them is checked. */
    private var cleanableSizes: [(name: String, size: Int64)] {
        let indices = sections.indices.filter { sections[$0].isCleanable }
        guard indices.allSatisfy({ reports[$0] != nil }) else {
            return []
        }
        func lowercased(_ title: String) -> String {
            title.prefix(1).lowercased() + title.dropFirst()
        }
        return indices.flatMap { index -> [(name: String, size: Int64)] in
            let rows = reports[index]?.rows ?? []
            return [(lowercased(sections[index].title), rows.filter { !$0.isKept && !$0.isExcluded(in: excluded) }.compactMap(\.size).reduce(0, +))]
        }.filter { $0.size > 0 }
    }

    /** Tells that the cleaning may have something to delete, which is so until every section with it is checked. */
    var canClean: Bool {
        cleanable > 0 || isCountingCleanable
    }

    /** Tells that the size of the files that the cleaning deletes is not known yet. */
    var isCountingCleanable: Bool {
        sections.indices.contains { sections[$0].isCleanable && reports[$0] == nil }
    }

    /** Bytes that the cleaning deletes, zero until they are known. */
    var cleanable: Int64 {
        cleanableSizes.map(\.size).reduce(0, +)
    }

    /** Names of the files that the cleaning deletes, with their sizes when these are known. */
    var cleanableNames: String {
        isCountingCleanable
            ? sections.filter(\.isCleanable).map { $0.title.prefix(1).lowercased() + $0.title.dropFirst() }.joined(separator: ", ")
            : cleanableSizes.map { "\($0.name) \(formatSize($0.size))" }.joined(separator: ", ")
    }
}
