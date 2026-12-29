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
    let excluded: Set<String>
    /** Blurs the personal text. */
    let hidesPersonal: Bool
    let toggleExclusion: (Row) -> Void
    let allow: (Access) -> Void
    /** Key of the line whose process is explained. */
    let explained: String?
    let explain: (String) -> Void
    let actions: LineActions
    private let iconSize = 24.0
    private let lineIconSize = 20.0
    private let headHeight = 48.0
    private let lineHeight = 44.0
    /** Smallest width of the column with the values. */
    private let valueWidth = 64.0
    /** Smallest width of the text in a button, which keeps the buttons equal. */
    private let buttonWidth = 56.0
    /** Radius that makes a personal text unreadable. */
    private let blurRadius = 4.0

    var body: some View {
        VStack(spacing: 0) {
            head
            ForEach(row.children) { item in
                if item.id != row.children.first?.id {
                    Palette.border.frame(height: 1).padding(.horizontal, SectionStyle.boxPadding)
                }
                line(item)
            }
        }
        .background(Palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.border))
        .padding(.horizontal, -SectionStyle.boxPadding)
    }

    private var head: some View {
        HStack(spacing: 12) {
            if let app = row.app {
                icon(app, size: iconSize)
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
        .padding(.horizontal, SectionStyle.boxPadding)
        .frame(height: headHeight)
        .background(Palette.border)
    }

    private func icon(_ app: String, size: CGFloat) -> some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: app)).resizable().frame(width: size, height: size).accessibilityHidden(true)
    }

    /** Tells the lines of two cards apart, because one process can stand in both. */
    private func key(_ item: Row) -> String {
        row.title + "/" + item.title
    }

    private func line(_ item: Row) -> some View {
        let isExcluded = item.isExcluded(in: excluded)
        return HStack(spacing: SectionStyle.columnGap) {
            HStack(spacing: 12) {
                if let app = item.app {
                    icon(app, size: lineIconSize)
                } else if item.isProcess {
                    Image(systemName: "gearshape.fill").font(.system(size: 16)).foregroundStyle(Palette.muted).frame(width: lineIconSize, height: lineIconSize).accessibilityHidden(true)
                }
                HStack(spacing: 4) {
                    Text(item.title).typography(14).foregroundStyle(isExcluded ? Palette.muted : Palette.text)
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
                .lineLimit(1).truncationMode(.middle).frame(maxWidth: 200, alignment: .trailing).fixedSize(horizontal: true, vertical: false)
                .blur(radius: hidesPersonal && item.personal ? blurRadius : 0)
            if !item.detail.isEmpty {
                ValueText(text: item.detail, color: isExcluded ? Palette.muted : Palette.advice).fixedSize()
            }
            if !item.value.isEmpty {
                ValueText(text: item.value, hasEqualDigits: item.isProcess).fixedSize().frame(minWidth: valueWidth, alignment: .trailing)
            }
            if !item.keys.isEmpty {
                Button { toggleExclusion(item) } label: {
                    Text(isExcluded ? tr("Include", "Вярнуць", "Вернуть") : tr("Exclude", "Не ачышчаць", "Не очищать")).frame(minWidth: buttonWidth)
                }
                .buttonStyle(ControlStyle())
            }
            if let tab = item.tab {
                let text = "Close"
                Button { actions.close(tab) } label: { Text(tr(text, text, text)).frame(minWidth: buttonWidth) }
                    .buttonStyle(ControlStyle())
                    .modifier(Waiting(isOn: actions.closing.contains(tab)))
            }
            if row.children.contains(where: { $0.target != nil }) {
                control(item).frame(minWidth: buttonWidth + ControlStyle.sidePadding * 2, alignment: .trailing).fixedSize()
            }
        }
        .padding(.horizontal, SectionStyle.boxPadding)
        .frame(height: lineHeight)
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
