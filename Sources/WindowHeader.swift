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
        // A narrow window has no room for the whole name of the rule beside the button of the section.
        ViewThatFits(in: .horizontal) {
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
            ForEach(model.sectionButtons.indices, id: \.self) { model.sectionButtons[$0] }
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
                .disabled(model.isCleaning || !model.canClean)
                .opacity(model.isCleaning || !model.canClean ? 0.5 : 1)
        }
    }
}

extension Model {
    /** Tells that a section shows nothing but the progress. */
    func isWaiting(_ index: Int) -> Bool {
        loading.contains(index) && (reports[index] == nil || sections[index].isManual || acting.contains(index))
    }

    /** Buttons of the open section, which stand in one place in all sections. */
    var sectionButtons: [SectionButton] {
        let index = selected
        let kind = sections[index]
        let report = reports[index]
        var buttons: [SectionButton] = []
        guard !isWaiting(index) else {
            return buttons
        }
        if let label = report?.action?.label ?? kind.buttonPhrase?.text {
            buttons.append(SectionButton(label: label) { self.load(index, pressing: true) })
        }
        if let erasure = report?.erasure {
            buttons.append(SectionButton(label: erasure.label) { self.question = .erasure(erasure) })
        }
        if kind.settings != nil, report?.rows.isEmpty == false || report?.notice != nil {
            buttons.append(SectionButton(label: tr("Open settings", "Адкрыць налады", "Открыть настройки")) { self.openSettings(for: index) })
        }
        return buttons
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
