/**
 * @see https://developer.apple.com/documentation/swiftui/buttonstyle
 * @see https://developer.apple.com/documentation/appkit/nswindow/standardwindowbutton(_:)
 * @see https://developer.apple.com/documentation/swiftui/link
 * @see https://developer.apple.com/documentation/swiftui/layout
 * @see https://developer.apple.com/documentation/swiftui/accessibilityfocusstate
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
    static let accent = pair(0x9810FA, 0x9810FA)
    static let accentHover = pair(0x8200DB, 0x8200DB)
    static let accentText = pair(0xFFFFFF, 0xFFFFFF)
    static let tint = pair(0xE5E5E5, 0x404040)
    static let tintHover = pair(0xD4D4D4, 0x525252)
    static let selected = pair(0x0A0A0A, 0x262626, 0.05, 1)
    static let warning = pair(0xC10007, 0xFF6467)
    static let advice = pair(0xA65F00, 0xF0B100)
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
private let lineHeights: [CGFloat: CGFloat] = [12: 16, 14: 20, 18: 28, 20: 28]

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
            Text(appName).font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.windowTitle).lineLimit(1).resetsOnClicks(model)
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

/** Process of macOS that is explained, with the place of its button. */
struct Explanation {
    let title: String
    let process: SystemProcess
    let button: Anchor<CGRect>
}

/** Passes the explained process from its row to the window. */
struct ExplanationKey: PreferenceKey {
    static let defaultValue: Explanation? = nil

    static func reduce(value: inout Explanation?, nextValue: () -> Explanation?) {
        value = value ?? nextValue()
    }
}

/** Button beside the name of a process of macOS that opens its description. */
struct ExplanationButton: View {
    let title: String
    let process: SystemProcess
    let isOpen: Bool
    let toggle: () -> Void
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        Hover { isHovered in
            Button(action: toggle) {
                Image(systemName: "info.circle").font(.system(size: 14)).foregroundStyle(isHovered || isOpen ? Palette.text : Palette.muted)
                    .frame(width: 20, height: 20).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(tr("What this process does", "Што робіць гэты працэс", "Что делает этот процесс"))
            .accessibilityLabel(tr("What \(title) does", "Што робіць \(title)", "Что делает \(title)"))
            .accessibilityFocused($isFocused)
        }
        .anchorPreference(key: ExplanationKey.self, value: .bounds) { isOpen ? Explanation(title: title, process: process, button: $0) : nil }
        .onChange(of: isOpen) { _, isOpen in
            if !isOpen {
                isFocused = true
            }
        }
    }
}

/** Description of a process of macOS in the look of the menus of the products. */
struct ExplanationView: View {
    let explanation: Explanation
    let close: () -> Void
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(explanation.process.about.text).typography(14).accessibilityFocused($isFocused)
            Text(explanation.process.reason.text).typography(14).foregroundStyle(Palette.muted)
            Text(explanation.process.advice.text).typography(14).foregroundStyle(Palette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .frame(width: 320, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 8)
        .background(Button("", action: close).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(explanation.title)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .onAppear { isFocused = true }
        .onDisappear(perform: close)
    }
}

/**
 * Places a popup beside a button.
 *
 * - centers the popup on the button and keeps it inside the window
 * - puts it below the button, or above when there is no room below
 */
struct PopupLayout: Layout {
    let button: CGRect
    /** Distance from the button. */
    private let gap = 4.0
    /** Smallest distance from the edges of the window. */
    private let margin = 8.0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for popup in subviews {
            let size = popup.sizeThatFits(.unspecified)
            let x = max(margin, min(button.midX - size.width / 2, bounds.width - size.width - margin))
            let below = button.maxY + gap
            let y = below + size.height + margin <= bounds.height ? below : max(margin, button.minY - gap - size.height)
            popup.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: .unspecified)
        }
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
    /** Draws a light fill without a border, for a button in a heading. */
    var isTinted = false
    var isDanger = false
    /** Draws the main action of the window in a bright color. */
    var isAccent = false

    /** Tells that the button is filled with a color. */
    private var isFilled: Bool {
        isMain || isDanger
    }

    func makeBody(configuration: Configuration) -> some View {
        Hover { isHovered in
            configuration.label
                .typography(14, isQuiet ? .medium : .semibold).lineLimit(1).fixedSize()
                .foregroundStyle(isAccent ? Palette.accentText : isFilled ? Palette.background : isQuiet && !isHovered ? Palette.muted : Palette.text)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(isAccent ? (isHovered ? Palette.accentHover : Palette.accent) : isFilled ? (isDanger ? Palette.warning : Palette.text).opacity(isHovered ? 0.8 : 1) : isTinted ? (isHovered ? Palette.tintHover : Palette.tint) : !isQuiet ? Palette.card : isHovered ? Palette.hover : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isAccent || isFilled || isQuiet || isTinted ? Color.clear : Palette.control))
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

extension Mark {
    static let good = Mark(symbol: "checkmark.circle.fill", color: Palette.good)
    static let advice = Mark(symbol: "exclamationmark.triangle.fill", color: Palette.advice)
    static let problem = Mark(symbol: "exclamationmark.circle.fill", color: Palette.warning)
}

/** Recommendation with a mark that sets it apart from the other texts. */
struct Tip: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lightbulb").font(.system(size: 14)).foregroundStyle(Palette.advice).frame(width: 12, height: 20, alignment: .leading)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            Text(text).typography(14).foregroundStyle(Palette.text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Tip: ", "Парада: ", "Совет: ") + text)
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

/** Heading of a group of panels, with the time of its last check. */
struct GroupHeading: View {
    let title: String
    var time: CheckTime?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(title).typography(18, .semibold).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            time
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}

/** Title of a row with its state at the right edge. */
struct TitleLine<Accessory: View>: View {
    let title: String
    let state: String
    /** Mark of the state, nil when the state only informs. */
    var mark: Mark?
    var color = Palette.text
    /** Content right after the title. */
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 8) {
                Text(title).typography(14, .semibold)
                accessory
            }
            .layoutPriority(1)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                mark
                Text(state).typography(14).monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(color)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/** First panel with the state of the disk and the facts about the Mac. */
struct Summary: View {
    let report: Report?
    /** Bytes that can be cleaned, once they are known. */
    let cleanable: Int64?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitleLine(
                title: tr("Disk space", "Месца на дыску", "Место на диске"), state: report?.verdict ?? tr("Checking…", "Правяраю…", "Проверяю…"),
                mark: report == nil ? Mark(symbol: "") : isBad ? .problem : .good, color: isBad ? Palette.warning : report == nil ? Palette.muted : Palette.text
            ) {}
            if let advice = report?.advice {
                Text(advice).typography(14).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
            if let disk = report?.disk {
                diskBar(free: disk.free, total: disk.total).padding(.top, 12)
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
            legendItem(tr("Free", "Вольна", "Свободно"), tr("\(formatSize(free)) of \(formatSize(total))", "\(formatSize(free)) з \(formatSize(total))", "\(formatSize(free)) из \(formatSize(total))"), Palette.free)
        }
    }

    private func legendItem(_ name: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            (Text(name + " ").font(Font(brandFont(12, .semibold))) + Text(value).foregroundStyle(Palette.muted)).typography(12).monospacedDigit().fixedSize()
        }
    }

    private func fact(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.title).typography(14, .semibold)
            Text(row.value).typography(14).monospacedDigit().foregroundStyle(row.warning ? Palette.warning : Palette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/** One section of a panel: its title and its state, and when it is open, the advice and the rows. */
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
    let openSettings: () -> Void
    /** Title of the row whose process is explained. */
    let explained: String?
    let explain: (String) -> Void
    /** Tells that the pointer is over the section. */
    private let isHovered = State(initialValue: false)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            if isShowingAll, hasDetails {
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

    /** Tells whether the section has more to show than its state. */
    private var hasDetails: Bool {
        !isWaiting && ((kind.isFixed && intro != nil) || !rows.isEmpty || report?.advice != nil || report?.tip != nil || report?.notice != nil)
    }

    /** Text shown until the first check, nil after it starts. */
    private var intro: String? {
        report == nil && !isWaiting ? kind.introPhrase?.text : nil
    }

    /** Extra space between the rows and the text next to them in a section that is always open. */
    private var textGap: CGFloat {
        kind.isFixed && !rows.isEmpty ? 4 : 0
    }

    /** Space under the details, smaller when the last line holds a button. */
    private var bottomPadding: CGFloat {
        guard kind.isFixed else {
            return 16
        }
        return !rows.isEmpty && report?.access != nil && report?.notice == nil ? 12 : 20
    }

    /** Tells whether a click opens and closes the section. */
    private var folds: Bool {
        !kind.isFixed && hasDetails
    }

    /** Tells that there is nothing to look at. */
    private var isQuiet: Bool {
        isWaiting || report?.state == .unchecked || report?.state == .closed || (kind.purpose == .space && rows.isEmpty)
    }

    /** Tells that the open section shows its state in the rows. */
    private var isStateInRows: Bool {
        isShowingAll && report?.isVerdictInRows == true
    }

    private var state: String {
        if isWaiting {
            return isActing ? tr("Starting, this may take a couple of minutes…", "Запускаю, гэта можа заняць пару хвілін…", "Запускаю, это может занять пару минут…") : tr("Checking…", "Правяраю…", "Проверяю…")
        }
        return isStateInRows ? "" : report?.verdict ?? ""
    }

    /** Mark of the state, nil when the state only informs. */
    private var mark: Mark? {
        if isLoading {
            return Mark(symbol: "")
        }
        if isStateInRows {
            return nil
        }
        if isBad {
            return .problem
        }
        if report?.state == .advising {
            return .advice
        }
        return report != nil && report?.state == nil && kind.purpose == .health ? .good : nil
    }

    private var head: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                TitleLine(title: kind.title, state: state, mark: mark, color: isBad ? Palette.warning : isQuiet ? Palette.muted : Palette.text) {
                    if folds {
                        chevron
                    }
                }
                if !kind.isFixed, let intro {
                    introText(intro)
                }
            }
            .padding(.vertical, kind.isFixed ? 8 : 4)
            if !isWaiting, rows.isEmpty, let access = report?.access {
                accessButton(access)
            }
            if !isWaiting, let label = report?.action?.label ?? kind.buttonPhrase?.text {
                Button(label, action: press).buttonStyle(ControlStyle(isTinted: kind.isFixed))
            }
            if kind.settings != nil, !rows.isEmpty {
                Button(tr("Open Settings", "Адкрыць налады", "Открыть Настройки"), action: openSettings)
                    .buttonStyle(ControlStyle(isTinted: true))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, kind.isFixed ? 12 : 8)
        .frame(minHeight: kind.isFixed ? 60 : 52)
        .background(folds && isHovered.wrappedValue ? Palette.hover : .clear)
        .contentShape(Rectangle())
        .onHover { isHovered.wrappedValue = $0 }
        .onTapGesture {
            if folds {
                toggle()
            }
        }
    }

    /** Draws the text shown until the first check. */
    private func introText(_ text: String) -> some View {
        Text(text).typography(12).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
    }

    /** Button that points right when the section is closed and down when it is open. */
    private var chevron: some View {
        Button(action: toggle) {
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12, height: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.title)
        .accessibilityValue(isOpen ? tr("expanded", "разгорнута", "раскрыто") : tr("collapsed", "згорнута", "свёрнуто"))
    }

    /** Opens the step of the access wizard for one permission. */
    private func accessButton(_ access: Access) -> some View {
        Button(tr("Allow…", "Дазволіць…", "Разрешить…")) { allow(access) }.buttonStyle(ControlStyle())
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            if kind.isFixed, let intro {
                introText(intro)
            }
            if let advice = report?.advice {
                if kind.isFixed {
                    Tip(text: advice).padding(.bottom, textGap)
                } else {
                    Text(advice).typography(14).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let tip = report?.tip {
                Tip(text: tip).padding(.bottom, rows.isEmpty ? 0 : 4)
            }
            ForEach(rows) { row in
                line(row)
                if let key = row.keys.first, openedRows.contains(key) {
                    ForEach(row.children) { line($0, parent: row).padding(.leading, 20) }
                }
            }
            if !rows.isEmpty, let access = report?.access {
                HStack(spacing: 16) {
                    Text(access.gap).typography(14).foregroundStyle(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, kind.isFixed ? 8 : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    accessButton(access)
                }
            }
            if let notice = report?.notice {
                Text(notice).typography(14).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, textGap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: kind.isFixed ? 0 : 8, leading: 20, bottom: bottomPadding, trailing: 20))
    }

    /** Button that excludes a row from the cleaning or returns it. */
    private func exclusionButton(_ row: Row, isExcluded: Bool) -> some View {
        Button { toggleExclusion(row) } label: {
            Image(systemName: isExcluded ? "arrow.uturn.backward" : "minus.circle").font(.system(size: 14)).foregroundStyle(Palette.muted)
                .frame(width: 24, height: 20, alignment: .trailing).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isExcluded ? tr("Remove from exclusions", "Вярнуць з выключэнняў", "Вернуть из исключений") : tr("Exclude from cleaning", "Не ачышчаць", "Не очищать"))
        .accessibilityLabel((isExcluded ? tr("Remove from exclusions: ", "Вярнуць з выключэнняў: ", "Вернуть из исключений: ") : tr("Exclude: ", "Дадаць у выключэнні: ", "Добавить в исключения: ")) + row.title)
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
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
        let isHidden = hidesPersonal && row.personal
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(row.title).typography(14).foregroundStyle(isExcluded ? Palette.muted : Palette.text)
                        .lineLimit(1).truncationMode(.middle)
                        .fixedSize(horizontal: !row.addresses.isEmpty, vertical: false)
                        .blur(radius: isHidden && !row.detail.isEmpty ? 4 : 0)
                        .help(row.title)
                    if let process = row.process {
                        ExplanationButton(title: row.title, process: process, isOpen: explained == row.title) { explain(row.title) }
                            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                    }
                }
                if isExcluded {
                    Text(tr("Excluded", "У выключэннях", "В исключениях")).typography(12, .medium).foregroundStyle(Palette.muted)
                } else if !row.detail.isEmpty {
                    Text(row.detail).typography(12).foregroundStyle(Palette.muted).lineLimit(2).truncationMode(.middle)
                }
                if !row.children.isEmpty {
                    childrenButton(row).padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !row.keys.isEmpty, !isInherited {
                exclusionButton(row, isExcluded: isExcluded)
            }
            if let size = row.size {
                Capsule().fill(Palette.border).frame(width: 64, height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(kind.isCleanable ? Palette.cleanable : Palette.bar)
                            .frame(width: max(4, 64 * Double(size) / Double(largestSize)))
                    }
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                    .accessibilityHidden(true)
            }
            if !row.addresses.isEmpty {
                VStack(alignment: .trailing, spacing: 12) {
                    ForEach(row.addresses, id: \.self) { Text($0).typography(14).lineLimit(1).truncationMode(.middle).help($0) }
                }
                .blur(radius: isHidden ? 4 : 0)
                .layoutPriority(1)
            }
            if let measurement = row.measurement {
                Text(measurement).typography(14).monospacedDigit().foregroundStyle(Palette.muted).fixedSize()
                ZStack(alignment: .trailing) {
                    ForEach(rows) { Text($0.value).typography(14).fixedSize().hidden() }
                    Text(row.value).typography(14).fixedSize().foregroundStyle(valueColor(row))
                }
            } else if !row.value.isEmpty {
                valueText(row.value).multilineTextAlignment(.trailing).fixedSize()
                    .foregroundStyle(isExcluded ? Palette.muted : valueColor(row))
                    .blur(radius: isHidden && row.detail.isEmpty ? 4 : 0)
                    .frame(minWidth: 80, alignment: .trailing)
            }
        }
    }

    /** Draws a value, with digits of equal width in a section that folds. */
    @ViewBuilder
    private func valueText(_ value: String) -> some View {
        if kind.isFixed {
            Text(value).typography(14)
        } else {
            Text(value).typography(14).monospacedDigit()
        }
    }

    /** Color of a value: a problem, advice in a section that is always open, or plain text. */
    private func valueColor(_ row: Row) -> Color {
        guard row.warning else {
            return Palette.text
        }
        return isBad ? Palette.warning : kind.isFixed && report?.state == .advising ? Palette.advice : Palette.text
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
            GroupHeading(title: sections[0].title, time: CheckTime(date: model.checkTime(isDisk: false), cleaned: model.cleaned))
                .padding(.top, model.hasAccess ? 8 : 24)
            Summary(report: model.reports[0], cleanable: sections.firstIndex { $0.isCleanable }.flatMap { model.reports[$0]?.size })
            ForEach(groups, id: \.lowerBound) { group in
                GroupHeading(title: sections[group.lowerBound].headingPhrase?.text ?? "", time: sections[group.lowerBound].purpose == .space ? CheckTime(date: model.checkTime(isDisk: true)) : nil)
                    .padding(.top, 32)
                VStack(spacing: 0) {
                    let order = ordered(group)
                    ForEach(order, id: \.self) { index in
                        if index != order.first {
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

    /** Ranges of the sections that share a heading and a panel. */
    private var groups: [Range<Int>] {
        let starts = sections.indices.filter { sections[$0].headingPhrase != nil }
        return zip(starts, starts.dropFirst() + [sections.count]).map { $0..<$1 }
    }

    /**
     * Orders the sections of a panel.
     *
     * - keeps the order of display when the sections are always open
     * - otherwise puts problems first, then advice, then the rest in the order of display
     */
    private func ordered(_ group: Range<Int>) -> [Int] {
        if sections[group.lowerBound].isFixed {
            return Array(group)
        }
        func rank(_ index: Int) -> Int {
            let report = model.reports[index]
            return report?.isBad == true ? 0 : report?.state == .advising ? 1 : 2
        }
        return group.sorted { (rank($0), $0) < (rank($1), $1) }
    }

    /** Request for the full disk access. */
    private var access: some View {
        HStack(spacing: 12) {
            Text(model.needsRestart ? tr("Turn on \(appName) in the list and press “Restart”", "Уключыце \(appName) у спісе і націсніце «Перазапусціць»", "Включите \(appName) в списке и нажмите «Перезапустить»") : tr("A full check needs full disk access", "Для поўнай праверкі патрэбны поўны доступ да дыска", "Для полной проверки нужен полный доступ к диску"))
                .typography(14).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(tr("Request access", "Запытаць доступ", "Запросить доступ"), action: model.openAccessSettings).buttonStyle(ControlStyle(isAccent: !model.needsRestart))
            if model.needsRestart {
                Button(tr("Restart", "Перазапусціць", "Перезапустить"), action: model.restart).buttonStyle(ControlStyle(isMain: true))
            }
        }
        .padding(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
        .background(Palette.selected, in: RoundedRectangle(cornerRadius: 12))
    }

    private func section(_ index: Int) -> some View {
        SectionView(
            kind: sections[index], report: model.reports[index], isLoading: model.loading.contains(index), isActing: model.acting.contains(index),
            isOpen: model.opened.contains(index), hidesPersonal: hidesPersonal,
            excluded: model.excluded, openedRows: model.openedRows, toggle: { model.opened.formSymmetricDifference([index]) }, press: { model.load(index, pressing: true) },
            toggleExclusion: { model.toggleExclusion($0, in: index) }, toggleRow: { model.openedRows.formSymmetricDifference([$0]) },
            allow: { model.openSteps([$0]) }, openSettings: { model.openSettings(for: index) }, explained: model.explained, explain: { model.explained = model.explained == $0 ? nil : $0 })
    }
}
