/**
 * @see https://developer.apple.com/documentation/swiftui/buttonstyle
 * @see https://developer.apple.com/documentation/appkit/nswindow/standardwindowbutton(_:)
 * @see https://developer.apple.com/documentation/swiftui/link
 * @see https://developer.apple.com/sf-symbols/
 * @see https://tailwindcss.com/docs/colors
 */
import SwiftUI

/** Colors of the Tailwind palette for the light and the dark appearance. */
enum Palette {
    static let background = pair(0xFFF7ED, 0x0A0A0A)
    static let card = pair(0xFFFFFF, 0x171717)
    static let border = pair(0xE5E5E5, 0x262626)
    static let text = pair(0x0A0A0A, 0xF5F5F5)
    static let muted = pair(0x525252, 0xA1A1A1)
    static let control = pair(0x737373, 0x737373)
    static let hover = pair(0x0A0A0A, 0x262626, 0.05, 0.6)
    static let selected = pair(0x0A0A0A, 0x262626, 0.05, 1)
    static let warning = pair(0xC10007, 0xFF6467)
    static let changes = pair(0xF0B100, 0xF0B100)
    static let changesText = pair(0x0A0A0A, 0x0A0A0A)
    static let good = pair(0x497D00, 0x9AE600)
    static let cleanable = pair(0x9AE600, 0x9AE600)
    static let used = pair(0x262626, 0xA1A1A1)
    static let free = pair(0xD4D4D4, 0x404040)
    static let bar = pair(0xA1A1A1, 0x737373)
    static let footer = pair(0xE5E5E5, 0x262626)
    static let windowTitle = pair(0x525252, 0xA1A1A1)

    /** Creates a color that follows the appearance of the window. */
    private static func pair(_ light: Int, _ dark: Int, _ lightAlpha: Double = 1, _ darkAlpha: Double = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
                blue: Double(hex & 255) / 255, alpha: isDark ? darkAlpha : lightAlpha)
        })
    }
}

/** Height of the window header. */
let headerHeight = 44.0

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

/** Line heights of the Tailwind text sizes. */
private let lineHeights: [CGFloat: CGFloat] = [12: 16, 14: 20, 18: 28, 24: 32]

extension View {
    /** Sets a text size of Tailwind together with its line height. */
    func typography(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        let font = brandFont(size, weight)
        let gap = max(0, (lineHeights[size] ?? size) - NSLayoutManager().defaultLineHeight(for: font))
        return self.font(Font(font)).lineSpacing(gap).padding(.vertical, gap / 2)
    }
}

/** Places the system buttons of the window in the middle of the header. */
struct WindowButtons: NSViewRepresentable {
    /** View that follows the size and the state of its window. */
    final class Holder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            for name in [NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification, NSWindow.didExitFullScreenNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(place), name: name, object: window)
            }
            DispatchQueue.main.async { self.place() }
        }

        /** Gives the title bar the height of the header and centers the buttons in it. */
        @objc private func place() {
            guard let window, !window.styleMask.contains(.fullScreen),
                let bar = window.standardWindowButton(.closeButton)?.superview?.superview
            else {
                return
            }
            bar.frame = NSRect(x: 0, y: window.frame.height - headerHeight, width: window.frame.width, height: headerHeight)
            for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                if let button = window.standardWindowButton(kind) {
                    button.setFrameOrigin(NSPoint(x: button.frame.minX, y: (headerHeight - button.frame.height) / 2))
                }
            }
        }
    }

    func makeNSView(context: Context) -> Holder {
        Holder()
    }

    func updateNSView(_ view: Holder, context: Context) {}
}

/** Name of the app beside the window buttons, and the cleaning. */
struct WindowHeader: View {
    @ObservedObject var model: Model

    var body: some View {
        HStack(spacing: 8) {
            Text(appName).font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.windowTitle).lineLimit(1)
            Spacer(minLength: 8)
            Button { model.isChoosingRule.toggle() } label: {
                HStack(spacing: 8) {
                    Text(model.schedule.label)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                }
            }
            .buttonStyle(ControlStyle())
            .anchorPreference(key: MenuAnchor.self, value: .bounds) { $0 }
            Button(model.isCleaning ? tr("Cleaning…", "Ачышчаю…", "Очищаю…") : tr("Clean now", "Ачысціць зараз", "Очистить сейчас")) { model.question = .clean }
                .buttonStyle(ControlStyle(isMain: model.hasAccess))
                .disabled(model.isCleaning || model.cleanable == 0)
                .opacity(model.isCleaning || model.cleanable == 0 ? 0.5 : 1)
        }
        .padding(.leading, 88)
        .padding(.trailing, 24)
        .frame(height: headerHeight)
    }
}

/** Place of the button that opens the list of the cleaning rules. */
struct MenuAnchor: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/** List of the cleaning rules in the look of the menus of the products. */
struct RuleMenu: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Schedule.allCases, id: \.self) { rule in
                Hover { isHovered in
                    Button {
                        model.isChoosingRule = false
                        model.choose(rule)
                    } label: {
                        HStack(spacing: 8) {
                            Text(rule.title).typography(14)
                            Spacer(minLength: 16)
                            Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).opacity(model.schedule == rule ? 1 : 0)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(isHovered ? Palette.hover : .clear, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.schedule == rule ? .isSelected : [])
                }
            }
        }
        .padding(6)
        .fixedSize()
        .foregroundStyle(Palette.text)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 8)
        .background(Button("") { model.isChoosingRule = false }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true))
    }
}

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
        }
    }

    private var title: String {
        switch question {
        case .background: return tr("Allow \(appName) to work in the background?", "Дазволіць \(appName) працаваць у фоне?", "Разрешить \(appName) работать в фоне?")
        case .clean: return tr("Clean \(formatSize(model.cleanable))?", "Ачысціць \(formatSize(model.cleanable))?", "Очистить \(formatSize(model.cleanable))?")
        }
    }

    private var message: String {
        switch question {
        case .clean:
            return tr("Deleted forever: \(model.cleanableNames). The Trash and your own files stay.", "Выдаліцца назаўсёды: \(model.cleanableNames). Сметніца і вашы файлы застануцца.", "Удалится навсегда: \(model.cleanableNames). Корзина и ваши файлы останутся.")
        case .background:
            return tr("\(appName) will start with the Mac, work with its window closed and delete everything in “\(cleanableTitle)” without asking. The Trash and your own files stay.", "\(appName) будзе запускацца разам з Mac, працаваць з закрытым акном і сам выдаляць усё з раздзела «\(cleanableTitle)», без пытанняў. Сметніца і вашы файлы застануцца.", "\(appName) будет запускаться вместе с Mac, работать с закрытым окном и сам удалять всё из раздела «\(cleanableTitle)», без вопросов. Корзина и ваши файлы останутся.")
        }
    }
}

/** Shows the questions and the list of the cleaning rules over the window. */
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

/** Content that knows whether the pointer is over it. */
struct Hover<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    private var isHovered = State(initialValue: false)

    init(@ViewBuilder content: @escaping (Bool) -> Content) {
        self.content = content
    }

    var body: some View {
        content(isHovered.wrappedValue).onHover { isHovered.wrappedValue = $0 }
    }
}

/** Button of the products: filled when it is the main one, without a border when it is quiet. */
struct ControlStyle: ButtonStyle {
    var isMain = false
    var isQuiet = false
    var isDanger = false

    /** Tells that the button is filled with a color. */
    private var isFilled: Bool {
        isMain || isDanger
    }

    func makeBody(configuration: Configuration) -> some View {
        Hover { isHovered in
            configuration.label
                .typography(14, isQuiet ? .medium : .semibold).lineLimit(1).fixedSize()
                .foregroundStyle(isFilled ? Palette.background : isQuiet && !isHovered ? Palette.muted : Palette.text)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(isFilled ? (isDanger ? Palette.warning : Palette.text).opacity(isHovered ? 0.8 : 1) : !isQuiet ? Palette.card : isHovered ? Palette.hover : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isFilled || isQuiet ? Color.clear : Palette.control))
                .opacity(configuration.isPressed ? 0.7 : 1)
                .contentShape(Rectangle())
        }
    }
}

extension View {
    /** Draws the panel that holds sections. */
    func panel() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
    }
}

/** Symbol with its color, or a spinner while the section is being collected. */
struct Mark: View {
    /** Name of the SF symbol, empty for the spinner. */
    let symbol: String
    var color = Palette.muted

    var body: some View {
        Group {
            if symbol.isEmpty {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(color)
            }
        }
        .frame(width: 20, height: 20, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/** Formats the time of a day in the current language. */
func clock(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Language.current.locale))
}

/** Time of the last check, after the result of the last cleaning. */
struct CheckTime: View {
    let date: Date?
    var cleaned: (date: Date, size: Int64)?

    var body: some View {
        if let date {
            Text(cleaning + tr("Checked at \(clock(date))", "Праверана ў \(clock(date))", "Проверено в \(clock(date))"))
                .typography(12).monospacedDigit().foregroundStyle(Palette.muted)
        }
    }
}

extension CheckTime {
    /** Result of the last cleaning with its time, or its day when it was not today. */
    private var cleaning: String {
        guard let cleaned else {
            return ""
        }
        let isToday = Calendar.current.isDateInToday(cleaned.date)
        let time = isToday ? tr("at ", "у ", "в ") + clock(cleaned.date) : cleaned.date.formatted(.dateTime.day().month().locale(Language.current.locale))
        return tr("Cleaned \(formatSize(cleaned.size)) \(time) · ", "Ачышчана \(formatSize(cleaned.size)) \(time) · ", "Очищено \(formatSize(cleaned.size)) \(time) · ")
    }
}

/** First panel with the state of the disk and the facts about the Mac. */
struct Summary: View {
    let title: String
    let report: Report?
    /** Bytes that can be cleaned, once they are known. */
    let cleanable: Int64?
    /** Time of the last check of the sections that read little. */
    let checked: Date?
    /** Time and result of the last cleaning. */
    let cleaned: (date: Date, size: Int64)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Mark(
                    symbol: report == nil ? "" : isBad ? "exclamationmark.circle.fill" : "checkmark.circle.fill",
                    color: isBad ? Palette.warning : Palette.good)
                Text(title).typography(12, .medium).foregroundStyle(Palette.muted)
                Spacer()
                CheckTime(date: checked, cleaned: cleaned)
            }
            Text(headline).typography(24, .semibold).foregroundStyle(isBad ? Palette.warning : Palette.text)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            if !advice.isEmpty {
                Text(advice).typography(14).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
            if let disk = report?.disk {
                diskBar(free: disk.free, total: disk.total).padding(.top, 16)
                legend(free: disk.free, total: disk.total).padding(.top, 8)
            }
            if let rows = report?.rows, !rows.isEmpty {
                Palette.border.frame(height: 1).padding(.vertical, 20)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: 3), alignment: .leading, spacing: 16) {
                    ForEach(rows) { fact($0) }
                }
            }
        }
        .padding(20)
        .panel()
    }

    private var isBad: Bool {
        report?.isBad == true
    }

    /** First sentence of the verdict. */
    private var headline: String {
        guard let verdict = report?.verdict else {
            return tr("Checking…", "Правяраю…", "Проверяю…")
        }
        return verdict.range(of: ". ").map { String(verdict[..<$0.lowerBound]) + "." } ?? verdict
    }

    /** Verdict without its first sentence. */
    private var advice: String {
        let verdict = report?.verdict ?? ""
        return verdict.range(of: ". ").map { String(verdict[$0.upperBound...]) } ?? ""
    }

    /** Draws the used, the cleanable and the free part of the disk. */
    private func diskBar(free: Int64, total: Int64) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width / Double(max(total, 1))
            let clean = min(cleanable ?? 0, total - free)
            HStack(spacing: 2) {
                Palette.used.frame(width: max(0, Double(total - free - clean) * width))
                if clean > 0 {
                    Palette.cleanable.frame(width: Double(clean) * width)
                }
                Palette.free
            }
        }
        .frame(height: 12)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }

    /** Names the parts of the disk bar. */
    private func legend(free: Int64, total: Int64) -> some View {
        HStack(spacing: 16) {
            if let cleanable, cleanable > 0 {
                legendItem(cleanableTitle, formatSize(cleanable), Palette.cleanable)
            }
            Spacer(minLength: 0)
            legendItem(tr("Free disk space", "Вольна на дыску", "Свободно на диске"), tr("\(formatSize(free)) of \(formatSize(total))", "\(formatSize(free)) з \(formatSize(total))", "\(formatSize(free)) из \(formatSize(total))"), Palette.free)
        }
    }

    private func legendItem(_ name: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            (Text(name + " ").foregroundStyle(Palette.muted) + Text(value).font(Font(brandFont(12, .semibold)))).typography(12).monospacedDigit().fixedSize()
        }
    }

    private func fact(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.title).typography(12).foregroundStyle(Palette.muted)
            Text(row.value).typography(14, .medium).monospacedDigit().foregroundStyle(row.warning ? Palette.warning : Palette.text)
            if !row.detail.isEmpty {
                Text(row.detail).typography(12).foregroundStyle(Palette.muted)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/** One section of a panel: the verdict, and the rows when it is open. */
struct SectionView: View {
    let kind: SectionKind
    let report: Report?
    let isLoading: Bool
    /** Tells that the button of the report is being carried out. */
    let isActing: Bool
    let isOpen: Bool
    let hidesPersonal: Bool
    let excluded: Set<String>
    let openedRows: Set<String>
    let toggle: () -> Void
    let press: () -> Void
    let toggleExclusion: (Row) -> Void
    let toggleRow: (String) -> Void
    let allow: (Access) -> Void
    /** Tells that the pointer is over the section. */
    private let isHovered = State(initialValue: false)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            if !shownRows.isEmpty {
                details
            }
        }
    }

    /** Tells that nothing but the progress is shown. */
    private var isWaiting: Bool {
        isLoading && (report == nil || kind.buttonPhrase?.text != nil || isActing)
    }

    private var rows: [Row] {
        isWaiting ? [] : report?.rows ?? []
    }

    private var isBad: Bool {
        !isWaiting && report?.isBad == true
    }

    private var isShowingAll: Bool {
        kind.isFixed || isOpen
    }

    private var shownRows: [Row] {
        isShowingAll ? rows : rows.filter(\.warning)
    }

    /** Tells whether the closed section hides rows, explanations or the notice. */
    private var folds: Bool {
        !kind.isFixed && !rows.isEmpty
            && (rows.contains { !$0.warning } || report?.notice != nil || report?.access != nil || (kind.purpose != .space && rows.contains { !$0.detail.isEmpty }))
    }

    /** Tells that there is nothing to clean. */
    private var isQuiet: Bool {
        kind.purpose == .space && report != nil && report?.state == nil && !isWaiting && !isBad && rows.isEmpty
    }

    private var verdict: String {
        if isWaiting {
            return isActing ? tr("Starting, this may take a couple of minutes…", "Запускаю, гэта можа заняць пару хвілін…", "Запускаю, это может занять пару минут…") : tr("Checking…", "Правяраю…", "Проверяю…")
        }
        return report?.verdict ?? (kind.introPhrase?.text ?? "")
    }

    private var mark: Mark {
        if isLoading {
            return Mark(symbol: "")
        }
        if isBad {
            return Mark(symbol: "exclamationmark.circle.fill", color: Palette.warning)
        }
        switch report?.state {
        case .closed: return Mark(symbol: "lock.fill")
        case .unchecked: return Mark(symbol: "circle.dashed")
        case .informing: return Mark(symbol: "info.circle")
        case nil: break
        }
        guard report != nil else {
            return Mark(symbol: "circle.dashed")
        }
        switch kind.purpose {
        case .health: return Mark(symbol: "checkmark.circle.fill", color: Palette.good)
        case .advice: return Mark(symbol: "info.circle")
        case .space: return isQuiet ? Mark(symbol: "checkmark") : Mark(symbol: "internaldrive", color: Palette.text)
        }
    }

    private var head: some View {
        HStack(spacing: 12) {
            mark
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).typography(12, .medium).foregroundStyle(Palette.muted)
                if !verdict.isEmpty {
                    Text(verdict).typography(14, isBad || (kind.purpose == .space && !rows.isEmpty) ? .medium : .regular)
                        .foregroundStyle(isBad ? Palette.warning : isWaiting || isQuiet ? Palette.muted : Palette.text)
                }
                if rows.isEmpty, !isWaiting, let notice = report?.notice {
                    Text(notice).typography(12).foregroundStyle(Palette.muted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !rows.isEmpty, let size = report?.size, size > 0 {
                Text(formatSize(size)).typography(14, .semibold).monospacedDigit().fixedSize()
            }
            if !isWaiting, rows.isEmpty, let access = report?.access {
                accessButton(access)
            }
            if !isWaiting, let label = report?.action?.label ?? kind.buttonPhrase?.text {
                Button(label, action: press).buttonStyle(ControlStyle())
            }
            if folds {
                Button(action: toggle) {
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                        .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12, height: 20)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(kind.title)
                .accessibilityValue(isOpen ? tr("expanded", "разгорнута", "раскрыто") : tr("collapsed", "згорнута", "свёрнуто"))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, isQuiet ? 8 : 12)
        .padding(.bottom, isQuiet ? 8 : verdict.isEmpty && !shownRows.isEmpty ? 4 : 12)
        .background(folds && isHovered.wrappedValue ? Palette.hover : .clear)
        .contentShape(Rectangle())
        .onHover { isHovered.wrappedValue = $0 }
        .onTapGesture {
            if folds {
                toggle()
            }
        }
    }

    /** Opens the step of the access wizard for one permission. */
    private func accessButton(_ access: Access) -> some View {
        Button(tr("Allow…", "Дазволіць…", "Разрешить…")) { allow(access) }.buttonStyle(ControlStyle())
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(shownRows) { row in
                line(row)
                if let key = row.keys.first, openedRows.contains(key) {
                    ForEach(row.children) { line($0, parent: row).padding(.leading, 20) }
                }
            }
            if shownRows.count < rows.count {
                Button(tr("and \(rows.count - shownRows.count) more", "і яшчэ \(rows.count - shownRows.count)", "и ещё \(rows.count - shownRows.count)"), action: toggle)
                    .buttonStyle(.plain).typography(14, .medium).foregroundStyle(Palette.muted)
            }
            if isShowingAll, let access = report?.access {
                HStack(spacing: 12) {
                    Text(access.gap).typography(12).foregroundStyle(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    accessButton(access)
                }
            }
            if isShowingAll, let notice = report?.notice {
                Text(notice).typography(12).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(EdgeInsets(top: 4, leading: 52, bottom: 16, trailing: 44))
    }

    /** Button that excludes a row from the cleaning or returns it. */
    private func exclusionButton(_ row: Row, isExcluded: Bool) -> some View {
        Button { toggleExclusion(row) } label: {
            Image(systemName: isExcluded ? "arrow.uturn.backward" : "minus.circle").font(.system(size: 14)).foregroundStyle(Palette.muted)
                .frame(width: 24, height: 20).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isExcluded ? tr("Remove from exclusions", "Вярнуць з выключэнняў", "Вернуть из исключений") : tr("Exclude: the cleaning will skip it", "Дадаць у выключэнні: ачыстка гэта прапусціць", "Добавить в исключения: очистка это пропустит"))
        .accessibilityLabel((isExcluded ? tr("Remove from exclusions: ", "Вярнуць з выключэнняў: ", "Вернуть из исключений: ") : tr("Exclude: ", "Дадаць у выключэнні: ", "Добавить в исключения: ")) + row.title)
        .offset(x: 28)
    }

    /** Button under a row that shows or hides the items it sums up. */
    private func childrenButton(_ row: Row) -> some View {
        let isShown = openedRows.contains(row.keys.first ?? "")
        return Button(isShown ? tr("Hide the list", "Схаваць спіс", "Скрыть список") : tr("Show the list: \(row.children.count)", "Паказаць спіс: \(row.children.count)", "Показать список: \(row.children.count)")) { toggleRow(row.keys.first ?? "") }
            .buttonStyle(.plain).typography(12, .medium).foregroundStyle(Palette.muted)
    }

    /** Draws a row, with the exclusion of its parent when it has one. */
    private func line(_ row: Row, parent: Row? = nil) -> some View {
        let isInherited = parent?.isExcluded(in: excluded) ?? false
        let isExcluded = isInherited || row.isExcluded(in: excluded)
        let isTail = row.detail.isEmpty && row.value.isEmpty
        let isHidden = hidesPersonal && row.personal
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Text(row.title).typography(isTail ? 12 : 14).foregroundStyle(isTail || isExcluded ? Palette.muted : Palette.text)
                    .lineLimit(1).truncationMode(.middle)
                    .blur(radius: isHidden && !row.detail.isEmpty ? 4 : 0)
                if isExcluded {
                    Text(tr("Excluded", "У выключэннях", "В исключениях")).typography(12, .medium).foregroundStyle(Palette.muted)
                } else if !row.detail.isEmpty, isShowingAll || kind.purpose == .space {
                    Text(row.detail).typography(12).foregroundStyle(Palette.muted).lineLimit(2).truncationMode(.middle)
                }
                if !row.children.isEmpty {
                    childrenButton(row).padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let size = row.size {
                Capsule().fill(Palette.border).frame(width: 64, height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(kind.isCleanable ? Palette.cleanable : Palette.bar)
                            .frame(width: max(4, 64 * Double(size) / Double(largestSize)))
                    }
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                    .accessibilityHidden(true)
            }
            if !row.value.isEmpty {
                Text(row.value).typography(14).monospacedDigit().multilineTextAlignment(.trailing).fixedSize()
                    .foregroundStyle(isExcluded ? Palette.muted : isBad && row.warning ? Palette.warning : Palette.text)
                    .blur(radius: isHidden && row.detail.isEmpty ? 4 : 0)
                    .frame(minWidth: 80, alignment: .trailing)
            }
        }
        .overlay(alignment: .topTrailing) {
            if !row.keys.isEmpty, !isInherited {
                exclusionButton(row, isExcluded: isExcluded)
            }
        }
    }

    private var largestSize: Int64 {
        max(rows.compactMap(\.size).max() ?? 1, 1)
    }
}

/** All sections from top to bottom. */
struct Content: View {
    @ObservedObject var model: Model
    var hidesPersonal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !model.hasAccess {
                access.padding(.top, 8)
            }
            Summary(
                title: sections[0].title, report: model.reports[0],
                cleanable: sections.firstIndex { $0.isCleanable }.flatMap { model.reports[$0]?.size },
                checked: model.checkTime(isDisk: false), cleaned: model.cleaned
            )
            .padding(.top, model.hasAccess ? 8 : 16)
            ForEach(groups, id: \.lowerBound) { group in
                if let heading = sections[group.lowerBound].headingPhrase?.text {
                    HStack(alignment: .firstTextBaseline) {
                        Text(heading).typography(18, .semibold)
                        Spacer()
                        if sections[group.lowerBound].purpose == .space {
                            CheckTime(date: model.checkTime(isDisk: true)).padding(.trailing, 20)
                        }
                    }
                    .padding(.top, 32).padding(.bottom, 12)
                } else {
                    Spacer().frame(height: 16)
                }
                VStack(spacing: 0) {
                    ForEach(group, id: \.self) { index in
                        if index > group.lowerBound {
                            Palette.border.frame(height: 1)
                        }
                        section(index)
                    }
                }
                .panel()
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .frame(maxWidth: 896)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Palette.text)
        .background(Palette.background)
    }

    /** Ranges of the sections after the first one that share a panel. */
    private var groups: [Range<Int>] {
        let starts = [1] + sections.indices.filter { sections[$0].headingPhrase != nil }
        return zip(starts, starts.dropFirst() + [sections.count]).map { $0..<$1 }
    }

    /** Request for the full disk access. */
    private var access: some View {
        HStack(spacing: 12) {
            Text(model.needsRestart ? tr("Turn on \(appName) in the list, come back and press “Restart”", "Уключыце \(appName) у спісе, вярніцеся сюды і націсніце «Перазапусціць»", "Включите \(appName) в списке, вернитесь сюда и нажмите «Перезапустить»") : tr("A deep check needs full disk access: \(appName) will show attachments and forgotten tabs", "Для глыбокай праверкі патрэбны поўны доступ да дыска: \(appName) пакажа ўкладанні і забытыя ўкладкі", "Для глубокой проверки нужен полный доступ к диску: \(appName) покажет вложения и забытые вкладки"))
                .typography(14).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(tr("Request access", "Запытаць доступ", "Запросить доступ"), action: model.openAccessSettings).buttonStyle(ControlStyle(isMain: !model.needsRestart))
            if model.needsRestart {
                Button(tr("Restart", "Перазапусціць", "Перезапустить"), action: model.restart).buttonStyle(ControlStyle(isMain: true))
            }
        }
        .padding(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 12))
        .background(Palette.selected, in: RoundedRectangle(cornerRadius: 12))
    }

    private func section(_ index: Int) -> some View {
        SectionView(
            kind: sections[index], report: model.reports[index], isLoading: model.loading.contains(index), isActing: model.acting.contains(index),
            isOpen: model.opened.contains(index), hidesPersonal: hidesPersonal,
            excluded: model.excluded, openedRows: model.openedRows, toggle: { model.opened.formSymmetricDifference([index]) }, press: { model.load(index, pressing: true) },
            toggleExclusion: { model.toggleExclusion($0, in: index) }, toggleRow: { model.openedRows.formSymmetricDifference([$0]) },
            allow: { model.openSteps([$0]) })
    }
}
