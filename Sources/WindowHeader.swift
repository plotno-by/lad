/**
 * @see https://developer.apple.com/documentation/appkit/nswindow/standardwindowbutton(_:)
 * @see https://developer.apple.com/documentation/swiftui/anchor
 */
import SwiftUI

/** Space between the left edge of the window and its buttons, the same as before the icons of the sidebar. */
private let buttonsInset: CGFloat = 16

/** Height of the window header. */
let headerHeight = 44.0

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
            let shift = buttonsInset - (window.standardWindowButton(.closeButton)?.frame.minX ?? buttonsInset)
            for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                if let button = window.standardWindowButton(kind) {
                    button.setFrameOrigin(NSPoint(x: button.frame.minX + shift, y: (headerHeight - button.frame.height) / 2))
                }
            }
        }
    }

    func makeNSView(context: Context) -> Holder {
        Holder()
    }

    func updateNSView(_ view: Holder, context: Context) {}
}

/** Title of the open section with the time of its check, and the cleaning. */
struct WorkbenchHeader: View {
    @ObservedObject var model: Model

    var body: some View {
        // A narrow window has no room for the whole name of the rule.
        ViewThatFits(in: .horizontal) {
            line(rule: model.schedule.fullLabel)
            line(rule: model.schedule.label)
            line(rule: model.schedule.label.components(separatedBy: ":")[0])
        }
        .padding(.leading, SectionStyle.inset)
        // Puts the right edge of the last button on one line with the buttons of the open section.
        .padding(.trailing, SectionStyle.inset)
        .frame(height: 36)
    }

    private func line(rule: String) -> some View {
        HStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(sections[model.selected].title).typography(18, .semibold).lineLimit(1).fixedSize().accessibilityAddTraits(.isHeader)
                // A narrow window has room only for the time of the check, or for neither.
                ViewThatFits(in: .horizontal) {
                    if model.selected == 0, model.cleaned != nil {
                        CheckTime(date: model.checked[0], cleaned: model.cleaned).fixedSize()
                    }
                    CheckTime(date: model.checked[model.selected]).fixedSize()
                    Color.clear.frame(width: 0, height: 0)
                }
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
            Button { model.isChoosingRule.toggle() } label: {
                HStack(spacing: 8) {
                    Text(rule)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                }
            }
            .buttonStyle(ControlStyle(isQuiet: true))
            .anchorPreference(key: MenuAnchor.self, value: .bounds) { $0 }
            Button(model.isCleaning ? tr("Cleaning…", "Ачыстка…", "Очистка…") : tr("Clean now", "Ачысціць зараз", "Очистить сейчас")) { model.question = .clean }
                .buttonStyle(ControlStyle())
                .disabled(model.isCleaning)
                .opacity(model.isCleaning ? 0.5 : 1)
        }
    }
}

extension Model {
    /** Tells that a section shows nothing but the progress. */
    func isWaiting(_ index: Int) -> Bool {
        loading.contains(index) && (reports[index] == nil || sections[index].isManual || acting.contains(index))
    }

    /**
     * Returns the first lines of a section, with the buttons for its whole work.
     *
     * - starts a search, or an app without which the section is empty
     * - deletes all files of the section
     * - moves all leftovers that are not excluded to the Trash
     * - opens the page of the macOS settings
     */
    func commands(_ index: Int) -> [Row] {
        let kind = sections[index]
        let report = reports[index]
        var rows: [Row] = []
        guard !isWaiting(index) else {
            return rows
        }
        if let label = report?.action?.label {
            rows.append(Row(title: report?.verdict ?? "", command: .start(label: label)))
        } else if let label = kind.buttonPhrase?.text {
            let size = formatSize(Int64(duplicateFileSize))
            let isClean = report?.rows.isEmpty == true && report?.state == nil
            rows.append(Row(
                title: tr("Files over \(size)", "Файлы больш за \(size)", "Файлы больше \(size)"),
                value: isClean ? nothing : report?.verdict ?? tr("Not checked", "Не праверана", "Не проверено"), command: .start(label: label)))
        }
        if let report, let erasure = report.erasure {
            rows.append(Row(title: tr("All files", "Усе файлы", "Все файлы"), value: report.verdict, command: .erase(erasure)))
        }
        let leftovers = report?.rows.filter { $0.removal?.kind == .leftover && !$0.isExcluded(in: excluded) } ?? []
        if !leftovers.isEmpty {
            let size = formatSize(leftovers.compactMap(\.size).reduce(0, +))
            let removal = Removal(kind: .allLeftovers, title: tr("all leftovers", "усе рэшткі праграм", "все остатки программ"), isPhrase: true, size: size, paths: leftovers.flatMap { $0.removal?.paths ?? [] })
            rows.append(Row(title: tr("All files", "Усе файлы", "Все файлы"), value: size, command: .remove(removal)))
        }
        if let title = kind.settingsPhrase?.text, report?.rows.isEmpty == false || report?.notice != nil {
            rows.append(Row(title: title, command: .settings))
        }
        return rows
    }

    /** Starts the work of a whole section. */
    func perform(_ command: SectionCommand, in index: Int) {
        switch command {
        case .settings: openSettings(for: index)
        case .start: load(index, pressing: true)
        case .erase(let erasure): question = .erasure(erasure)
        case .remove(let removal): askRemoval(removal)
        }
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
