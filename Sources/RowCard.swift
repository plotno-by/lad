/**
 * @see https://developer.apple.com/documentation/appkit/nsworkspace/icon(forfile:)
 */
import SwiftUI

/** What the lines of the cards do with the processes and the tabs that they show. */
struct LineActions {
    /** Processes that have been asked to end. */
    let ending: Set<pid_t>
    /** Tabs that are being closed. */
    let closing: [TabTarget]
    /** Asks a process to quit. */
    let quit: (ProcessTarget) -> Void
    let close: (TabTarget) -> Void
    /** Key of the program whose startup is being changed. */
    let changing: String?
    /** Removes a program from the startup, turns it off or restores it. */
    let changeStartup: (StartupProgram) -> Void
}

/** Turns buttons off while their action is being carried out. */
private struct Waiting: ViewModifier {
    let isOn: Bool

    func body(content: _ViewModifier_Content<Waiting>) -> some View {
        content.disabled(isOn).opacity(isOn ? 0.5 : 1)
    }
}

/** Card of a row: its icon, name and value in the head, and a line for each item, such as a tab of a browser or a process. */
struct RowCard: View {
    let row: Row
    /** Blurs the personal text. */
    let hidesPersonal: Bool
    let allow: (Access) -> Void
    /** Key of the line whose process is explained. */
    let explained: String?
    let explain: (String) -> Void
    let actions: LineActions
    /** Title of the line that the search has found. */
    let found: String?
    private let iconSize = 24.0
    /** Smallest width of the column with the values. */
    private let valueWidth = 64.0
    /** Smallest width of the column with the times when the tabs were last shown. */
    private let dateWidth = 80.0
    /** Smallest width of the text in a button, which keeps the buttons equal. */
    private let buttonWidth = 56.0
    /** Radius that makes a personal text unreadable. */
    private let blurRadius = 4.0

    var body: some View {
        Card(items: row.children, hasHead: true) {
            head
        } line: { item in
            line(item).background(found == item.title ? Palette.found : .clear)
        }
    }

    private var head: some View {
        HStack(spacing: CardStyle.iconGap) {
            if let app = row.app {
                ProgramIcon(app: app, size: iconSize)
            }
            Text(row.title).typography(14, .semibold).accessibilityAddTraits(.isHeader)
            if !row.detail.isEmpty {
                Note(text: row.detail)
            }
            Spacer(minLength: 0)
            if !row.value.isEmpty {
                ValueText(text: row.value, color: row.app == nil && row.children.isEmpty ? Palette.muted : Palette.text)
            }
            if let access = row.access {
                Button(tr("Allow…", "Дазволіць…", "Разрешить…")) { allow(access) }.buttonStyle(ControlStyle())
            }
            if row.hasMonitor {
                let text = "Activity Monitor"
                Button(tr(text, text, text), action: openActivityMonitor).buttonStyle(ControlStyle())
            }
        }
    }

    /** Tells the lines of two cards apart, because one process can stand in both. */
    private func key(_ item: Row) -> String {
        row.title + "/" + item.title
    }

    private func line(_ item: Row) -> some View {
        HStack(spacing: SectionStyle.columnGap) {
            HStack(spacing: CardStyle.iconGap) {
                if item.app != nil || item.isProcess {
                    ProgramIcon(app: item.app)
                }
                HStack(spacing: 4) {
                    if item.isPrivate {
                        IncognitoMark()
                    }
                    Text(item.title).typography(14).foregroundStyle(Palette.text)
                        .lineLimit(1).truncationMode(.tail)
                        .help(item.title)
                        .blur(radius: hidesPersonal && item.personal ? blurRadius : 0)
                    if let process = item.process {
                        ExplanationButton(title: item.title, process: process, isOpen: explained == key(item)) { explain(key(item)) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.source).typography(14).foregroundStyle(Palette.muted)
                .lineLimit(1).truncationMode(.middle).frame(maxWidth: item.startup == nil ? 200 : 280, alignment: .trailing).fixedSize(horizontal: true, vertical: false)
                .blur(radius: hidesPersonal && item.personal ? blurRadius : 0)
            if !item.detail.isEmpty {
                ValueText(text: item.detail, color: Palette.advice).fixedSize()
            }
            if !item.value.isEmpty || item.tab != nil {
                ValueText(text: item.value, hasEqualDigits: item.isProcess).fixedSize().frame(minWidth: item.tab == nil ? valueWidth : dateWidth, alignment: .trailing)
            }
            if let tab = item.tab {
                let text = "Close"
                Button { actions.close(tab) } label: { Text(tr(text, text, text)).frame(minWidth: buttonWidth) }
                    .buttonStyle(ControlStyle())
                    .modifier(Waiting(isOn: actions.closing.contains(tab)))
            }
            if let program = item.startup, let action = program.action {
                let text = action == .remove ? "Remove" : action == .turnOff ? "Turn off" : "Restore"
                Button { actions.changeStartup(program) } label: { Text(tr(text, text, text)).frame(minWidth: buttonWidth) }
                    .buttonStyle(ControlStyle())
                    .modifier(Waiting(isOn: actions.changing != nil))
            }
            if row.children.contains(where: { $0.target != nil }) {
                control(item).frame(minWidth: buttonWidth + ControlStyle.sidePadding * 2, alignment: .trailing).fixedSize()
            }
        }
        .padding(.horizontal, SectionStyle.boxPadding)
        .frame(height: CardStyle.lineHeight)
    }

    /** Button that ends a process, empty for a process that this app does not end. */
    @ViewBuilder
    private func control(_ item: Row) -> some View {
        if let target = item.target {
            let text = "Quit"
            Button { actions.quit(target) } label: { Text(tr(text, text, text)).frame(minWidth: buttonWidth) }
                .buttonStyle(ControlStyle())
                .modifier(Waiting(isOn: actions.ending.contains(target.pid)))
        } else {
            Color.clear.frame(height: 1)
        }
    }
}
