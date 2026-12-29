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
                Toggle(tr("Remove data", "Выдаліць даныя", "Удалить данные"), isOn: removesData.projectedValue).toggleStyle(CheckboxStyle())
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
                Button(tr("Open \(item.browser.name)", "Адкрыць \(item.browser.name)", "Открыть \(item.browser.name)")) {
                    model.question = nil
                    model.openExtension(removal, copies)
                }
                .buttonStyle(ControlStyle()).keyboardShortcut(.defaultAction)
            } else {
                Button(isForever(removal) ? tr("Delete", "Выдаліць", "Удалить") : isRunning ? tr("Quit and Remove", "Завяршыць і выдаліць", "Завершить и удалить") : tr("Remove", "Выдаліць", "Удалить")) {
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
            Button(tr("Force Quit", "Завяршыць прымусова", "Завершить принудительно")) {
                model.question = nil
                model.startEnding(target, isForced: true)
            }
            .buttonStyle(ControlStyle(isDanger: true))
        case .startup(let program):
            Button(program.action == .turnOff ? tr("Turn off", "Выключыць", "Выключить") : tr("Remove", "Прыбраць", "Убрать")) {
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
                return fileTitle(removal, origin, isRunning: isRunning)
            }
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                return tr("Remove \(removal.title) in \(item.browser.name)", "Выдаліце «\(removal.title)» у \(item.browser.name)", "Удалите «\(removal.title)» в \(item.browser.name)")
            }
            return isRunning
                ? tr("Quit \(removal.title) and move it to the Trash?", "Завяршыць «\(removal.title)» і перамясціць у Сметніцу?", "Завершить «\(removal.title)» и переместить в Корзину?")
                : tr("Move \(removal.title) to the Trash?", "Перамясціць «\(removal.title)» у Сметніцу?", "Переместить «\(removal.title)» в Корзину?")
        case .failure(let removal, let failure):
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                return failure == .closed
                    ? tr("Allow access to \(item.browser.name)", "Дазвольце доступ да \(item.browser.name)", "Разрешите доступ к \(item.browser.name)")
                    : tr("The page of \(removal.title) did not open", "Старонка «\(removal.title)» не адкрылася", "Страница «\(removal.title)» не открылась")
            }
            let app = removal.app == nil ? removal.title : ownerName(removal)
            switch failure {
            case .data: return tr("Data of \(removal.title) was not removed", "Не ўдалося выдаліць даныя «\(removal.title)»", "Не удалось удалить данные «\(removal.title)»")
            case .running: return tr("\(app) is still open", "Праграма «\(app)» яшчэ адкрыта", "Программа «\(app)» ещё открыта")
            case .closed: return tr("Allow access to Finder", "Дазвольце доступ да Finder", "Разрешите доступ к Finder")
            default: return tr("\(sentence(removal)) was not removed", "Не ўдалося выдаліць \(object(removal))", "Не удалось удалить \(object(removal))")
            }
        case .erasure(let erasure): return erasure.title
        case .erasureFailure(let erasure): return erasure.failure.title
        case .forcing(let target): return tr("\(target.name) did not quit", "Не ўдалося завяршыць «\(target.name)»", "Не удалось завершить «\(target.name)»")
        case .startup(let program):
            return program.action == .turnOff
                ? tr("Turn off \(program.title) in the background?", "Выключыць «\(program.title)» у фоне?", "Выключить «\(program.title)» в фоне?")
                : tr("Remove \(program.title) from startup?", "Прыбраць «\(program.title)» з аўтазапуску?", "Убрать «\(program.title)» из автозапуска?")
        case .startupFailure(let program, let failure):
            if failure == .closed {
                return tr("Allow access to System Events", "Дазвольце доступ да System Events", "Разрешите доступ к System Events")
            }
            return program.isRemoved
                ? tr("\(program.title) was not restored", "Не ўдалося вярнуць «\(program.title)»", "Не удалось вернуть «\(program.title)»")
                : tr("\(program.title) was not removed from startup", "Не ўдалося прыбраць «\(program.title)» з аўтазапуску", "Не удалось убрать «\(program.title)» из автозапуска")
        case .stillRunning(let target): return tr("\(target.name) is still running", "«\(target.name)» усё яшчэ працуе", "«\(target.name)» всё ещё работает")
        case .reset: return ResetText.title
        case .background: return tr("Allow \(appName) to work in the background?", "Дазволіць \(appName) працаваць у фоне?", "Разрешить \(appName) работать в фоне?")
        case .clean where model.isCountingCleanable:
            return tr("Clean now?", "Ачысціць зараз?", "Очистить сейчас?")
        case .clean: return tr("Clean \(formatSize(model.cleanable))?", "Ачысціць \(formatSize(model.cleanable))?", "Очистить \(formatSize(model.cleanable))?")
        }
    }

    /** Begins a sentence with the name of an item. The names of files stay as they are. */
    private func sentence(_ removal: Removal) -> String {
        removal.isPhrase ? removal.title.prefix(1).uppercased() + removal.title.dropFirst() : removal.title
    }

    /** Name of an item in the middle of a Russian or Belarusian sentence. Only the names of files and apps stand in quotes. */
    private func object(_ removal: Removal) -> String {
        if case .file(.cache) = removal.kind {
            return removal.isPhrase ? tr(removal.title, "кэшы \(removal.title)", "кеши \(removal.title)") : tr(removal.title, "кэш «\(removal.title)»", "кеш «\(removal.title)»")
        }
        return removal.isPhrase ? removal.title : "«\(removal.title)»"
    }

    /** Name of the app that has to quit before the removal. */
    private func ownerName(_ removal: Removal) -> String {
        removal.app.map { FileManager.default.displayName(atPath: $0).replacingOccurrences(of: ".app", with: "") } ?? ""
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
            return tr("Delete \(removal.title) forever?", "Выдаліць \(object(removal)) назаўсёды?", "Удалить \(object(removal)) навсегда?")
        }
        let copies = removal.paths.count
        let app = ownerName(removal)
        switch origin {
        case .copies:
            return copies == 1
                ? tr("Move a copy of \(removal.title) to the Trash?", "Перамясціць копію «\(removal.title)» у Сметніцу?", "Переместить копию «\(removal.title)» в Корзину?")
                : tr("Move \(copies) copies of \(removal.title) to the Trash?", "Перамясціць \(count(copies, "копію", "копіі", "копій")) «\(removal.title)» у Сметніцу?", "Переместить \(count(copies, "копию", "копии", "копий")) «\(removal.title)» в Корзину?")
        case .cache:
            return isRunning
                ? tr("Quit \(app) and move its cache to the Trash?", "Завяршыць «\(app)» і перамясціць кэш у Сметніцу?", "Завершить «\(app)» и переместить кеш в Корзину?")
                : tr("Move the cache of \(removal.title) to the Trash?", "Перамясціць \(object(removal)) у Сметніцу?", "Переместить \(object(removal)) в Корзину?")
        default:
            return isRunning
                ? tr("Quit \(app) and move \(removal.title) to the Trash?", "Завяршыць «\(app)» і перамясціць \(object(removal)) у Сметніцу?", "Завершить «\(app)» и переместить \(object(removal)) в Корзину?")
                : tr("Move \(removal.title) to the Trash?", "Перамясціць \(object(removal)) у Сметніцу?", "Переместить \(object(removal)) в Корзину?")
        }
    }

    /** Tells which data of an app stays on the Mac and why, empty when all of it can go. */
    private func dataNote(_ data: AppData?) -> String {
        guard let data else {
            return ""
        }
        if data.hasCopy {
            return tr(" Its data stays, because another copy of the app uses it.", " Даныя застануцца: імі карыстаецца іншая копія праграмы.", " Данные останутся: ими пользуется другая копия программы.")
        }
        return (data.hasDocuments ? tr(" Its folder with your documents stays.", " Папка з вашымі дакументамі застанецца.", " Папка с вашими документами останется.") : "")
            + (hasFullAccess() ? "" : tr(" Some of its data may stay. To remove all of it, first give \(appName) full access to the disk.", " Частка даных можа застацца. Каб выдаліць усё, спачатку дайце \(appName) поўны доступ да дыска.", " Часть данных может остаться. Чтобы удалить всё, сначала дайте \(appName) полный доступ к диску."))
    }

    /** Tells what the removal from the startup changes and whether it can be undone. */
    private func startupMessage(_ program: StartupProgram) -> String {
        let canReturn = program.items.contains { $0.kind != .login || !$0.path.isEmpty }
        return (program.app == nil ? "" : tr("The app itself stays on the Mac. ", "Сама праграма застанецца на Mac. ", "Сама программа останется на Mac. "))
            + (canReturn ? tr("You can restore it in this list later.", "Яе можна будзе вярнуць у гэтым жа спісе.", "Её можно будет вернуть в этом же списке.") : tr("It cannot be restored, because the app is not installed.", "Вярнуць яе не атрымаецца: праграма не ўсталявана.", "Вернуть её не получится: программа не установлена."))
            + (program.items.contains(where: \.isSystem) ? tr(" macOS will ask for your password.", " macOS папросіць ваш пароль.", " macOS попросит ваш пароль.") : "")
    }

    private var message: String {
        switch question {
        case .removal(let removal, _, let data):
            let paths = removal.paths.map { $0.replacingOccurrences(of: home + "/", with: "~/") }.joined(separator: "\n")
            let webApp = removal.kind == .app ? removal.paths.first.flatMap(WebApp.read) : nil
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                let browser = item.browser.name
                return (copies.count > 1
                    ? tr("It is in \(copies.count) profiles of \(browser). Its page will open in each of them. Click Remove there.", "Пашырэнне стаіць у некалькіх профілях \(browser): \(copies.count). Яго старонка адкрыецца ў кожным. Націсніце там «Выдаліць».", "Расширение стоит в нескольких профилях \(browser): \(copies.count). Его страница откроется в каждом. Нажмите там «Удалить».")
                    : tr("Its page will open in \(browser). Click Remove there.", "Старонка пашырэння адкрыецца ў \(browser). Націсніце там «Выдаліць».", "Страница расширения откроется в \(browser). Нажмите там «Удалить»."))
                    + tr(" If sync is on, the extension will also be removed from your other computers.", " Калі ўключана сінхранізацыя, пашырэнне выдаліцца і на іншых вашых камп’ютарах.", " Если включена синхронизация, расширение удалится и на других ваших компьютерах.")
            }
            if case .file(let origin) = removal.kind {
                return removal.consequence(origin)
            }
            if removal.kind == .safari {
                return tr("This extension is part of the \(removal.title) app, so the whole app will go to the Trash. To keep the app, turn off the extension in Safari settings.", "Гэта пашырэнне ўваходзіць у праграму «\(removal.title)», таму ў Сметніцу пойдзе ўся праграма. Каб пакінуць яе, выключыце пашырэнне ў наладах Safari.", "Это расширение входит в программу «\(removal.title)», поэтому в Корзину уйдёт вся программа. Чтобы оставить её, выключите расширение в настройках Safari.") + dataNote(data)
            }
            if case .safari = webApp {
                return tr("This app was installed from Safari. Without its data you will be signed out of the site in it.", "Гэта праграма ўсталявана з Safari. Без яе даных у ёй давядзецца зноў увайсці на сайт.", "Эта программа установлена из Safari. Без её данных в ней придётся снова войти на сайт.") + dataNote(data)
            }
            if let webApp, let browser = webApp.browser {
                return tr("This app was installed from \(browser). Its data stays there, and \(browser) can bring the app back. To remove it completely, open \(webApp.page).", "Гэта праграма ўсталявана з \(browser). Яе даныя застануцца там, і \(browser) можа вярнуць праграму. Каб выдаліць яе цалкам, адкрыйце \(webApp.page).", "Эта программа установлена из \(browser). Её данные останутся там, и \(browser) может вернуть программу. Чтобы удалить её полностью, откройте \(webApp.page).")
            }
            if removal.kind == .app {
                return removal.freeingNote.dropFirst() + dataNote(data)
            }
            return tr("\(removal.size). Settings and files of this app will go too:\n\(paths)", "\(removal.size). Разам з гэтым пойдуць налады і файлы праграмы:\n\(paths)", "\(removal.size). Вместе с этим уйдут настройки и файлы программы:\n\(paths)")
        case .failure(let removal, let failure):
            if case .chromium(let copies) = removal.kind, let item = copies.first {
                return failure == .closed
                    ? tr("Turn on \(item.browser.fullName) for \(appName) in the settings: \(SettingsPage.automation.path).", "Уключыце \(item.browser.fullName) для \(appName) у наладах: \(SettingsPage.automation.path).", "Включите \(item.browser.fullName) для \(appName) в настройках: \(SettingsPage.automation.path).")
                    : tr("Open \(item.browser.scheme)://extensions in \(item.browser.name) and remove it there.", "Адкрыйце \(item.browser.scheme)://extensions у \(item.browser.name) і выдаліце пашырэнне там.", "Откройте \(item.browser.scheme)://extensions в \(item.browser.name) и удалите расширение там.")
            }
            switch failure {
            case .running: return tr("It may be waiting for your answer. Nothing was removed. Quit it, then click Remove again.", "Магчыма, яна чакае вашага адказу. Нічога не выдалена. Закрыйце яе і зноў націсніце «Выдаліць».", "Возможно, она ждёт вашего ответа. Ничего не удалено. Закройте её и снова нажмите «Удалить».")
            case .closed: return tr("Turn on Finder for \(appName) in the settings: \(SettingsPage.automation.path).", "Уключыце Finder для \(appName) у наладах: \(SettingsPage.automation.path).", "Включите Finder для \(appName) в настройках: \(SettingsPage.automation.path).")
            case .data: return tr("The app is in the Trash, but its data stays on the Mac.", "Праграма ў Сметніцы, але яе даныя засталіся на Mac.", "Программа в Корзине, но её данные остались на Mac.")
            case .installed: return tr("Its app may still be on this Mac.", "Магчыма, сама праграма яшчэ ёсць на гэтым Mac.", "Возможно, сама программа ещё есть на этом Mac.")
            case .used(let program) where program.isEmpty: return tr("Something is using it now. Try again later.", "Зараз гэта выкарыстоўваецца. Паўтарыце пазней.", "Сейчас это используется. Повторите позже.")
            case .used(let program): return tr("\(program) is using it. Quit it, then click Remove again.", "Гэта выкарыстоўвае \(program). Закрыйце гэту праграму і зноў націсніце «Выдаліць».", "Это использует \(program). Закройте эту программу и снова нажмите «Удалить».")
            case .changed: return tr("The copies are no longer the same.", "Копіі больш не аднолькавыя.", "Копии больше не одинаковые.")
            case .container: return tr("A container uses this image. Delete the container in Docker first.", "Гэты вобраз выкарыстоўвае кантэйнер. Спачатку выдаліце кантэйнер у Docker.", "Этот образ использует контейнер. Сначала удалите контейнер в Docker.")
            case .unknown where isForever(removal): return tr("Try again later.", "Паўтарыце пазней.", "Повторите позже.")
            case .cancelled, .unknown: return tr("Try to do it in Finder.", "Паспрабуйце выдаліць у Finder.", "Попробуйте удалить в Finder.")
            }
        case .erasure(let erasure): return erasure.message
        case .erasureFailure(let erasure): return erasure.failure.message
        case .forcing(let target):
            return (target.isApp ? tr("It may be asking you to save your work, so check its window first. ", "Магчыма, праграма просіць захаваць працу, таму спачатку праверце яе акно. ", "Возможно, программа просит сохранить работу, поэтому сначала проверьте её окно. ") : "")
                + tr("If you force it to quit, unsaved work will be lost.", "Калі завяршыць прымусова, незахаванае прападзе.", "Если завершить принудительно, несохранённое пропадёт.")
        case .startup(let program): return startupMessage(program)
        case .startupFailure(_, let failure):
            return failure == .closed
                ? tr("Turn on System Events for \(appName) in the settings: \(SettingsPage.automation.path).", "Уключыце System Events для \(appName) у наладах: \(SettingsPage.automation.path).", "Включите System Events для \(appName) в настройках: \(SettingsPage.automation.path).")
                : tr("Try to do it in the settings: \(SettingsPage.login.path).", "Паспрабуйце зрабіць гэта ў наладах: \(SettingsPage.login.path).", "Попробуйте сделать это в настройках: \(SettingsPage.login.path).")
        case .stillRunning: return tr("Try to end it in Activity Monitor.", "Паспрабуйце праз «Маніторынг сістэмы».", "Попробуйте через «Мониторинг системы».")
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
