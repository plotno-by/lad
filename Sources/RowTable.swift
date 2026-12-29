/**
 * @see https://developer.apple.com/documentation/swiftui/lazyvstack
 * @see https://developer.apple.com/documentation/appkit/nsworkspace/icon(forfile:)
 */
import SwiftUI

/** Sizes of the tables, the same for all sections. */
enum TableStyle {
    /** Height of the head and smallest height of a line. It leaves the same space above and below a button and two lines of text. */
    static let lineHeight = 52.0
    /** Space above and below the contents of a line. */
    static let padding = 8.0
    /** Size of the icon in a line. */
    static let iconSize = 20.0
    /** Size of the icon in the head. */
    static let headIconSize = 24.0
    static let iconGap = 12.0
}

/** State of the window that the lines of the tables show, and what their buttons do. */
struct RowContext {
    /** Blurs the personal text. */
    let hidesPersonal: Bool
    /** Leaves out the size bars, because the names need their place. */
    let isNarrow: Bool
    /** Draws the values with digits of equal width. */
    let hasEqualDigits: Bool
    let barColor: Color
    /** Color of the values that need attention. */
    let warningColor: Color
    /** Title of the line that the search has found. */
    let found: String?
    /** Keys of the items that the cleaning skips. */
    let excluded: Set<String>
    /** Key of the line whose process is explained. */
    let explained: String?
    /** Tells that something is being removed, so the buttons for that wait. */
    let isRemoving: Bool
    /** Processes that have been asked to end. */
    let ending: Set<pid_t>
    /** Tabs that are being closed. */
    let closing: [TabTarget]
    /** Key of the program whose startup is being changed. */
    let changing: String?
    let explain: (String) -> Void
    let allow: (Access) -> Void
    let toggleExclusion: (Row) -> Void
    /** Asks to remove the item of a row. */
    let remove: (Removal) -> Void
    /** Asks to delete the files of a row forever. */
    let erase: (Erasure) -> Void
    /** Asks a process to quit. */
    let quit: (ProcessTarget) -> Void
    let close: (TabTarget) -> Void
    /** Removes a program from the startup, turns it off or restores it. */
    let changeStartup: (StartupProgram) -> Void
    /** Starts the work of the whole section. */
    let perform: (SectionCommand) -> Void
}

/** Columns of a table. A line without a value or a button keeps their place, so the columns stay straight. */
struct RowColumns {
    let hasValue: Bool
    /** Width of the column with the values, which holds the widest one. */
    let valueWidth: Double
    let hasExclusion: Bool
    /** Labels of the action buttons. The widest one sets the width of the column. */
    let actions: Set<String>
    /** Smallest width of the column with the values. */
    private static let smallestValueWidth = 80.0

    /**
     * Finds the columns of a table.
     *
     * - gives the tables with buttons the same columns through the whole section
     * - leaves a table without buttons and a button without a value as they are
     */
    init(_ rows: [Row], section: [Row], _ context: RowContext) {
        func hasButton(_ row: Row) -> Bool {
            !row.keys.isEmpty || row.action(context) != nil
        }
        func isAligned(_ row: Row) -> Bool {
            hasButton(row) && (row.command == nil || !row.value.isEmpty)
        }
        let peers = rows.contains(where: isAligned) ? rows + section.filter(isAligned) : rows
        hasValue = rows.contains { !$0.value.isEmpty }
        valueWidth = max(RowColumns.smallestValueWidth, ValueText.width(peers.map(\.value), hasEqualDigits: context.hasEqualDigits))
        hasExclusion = peers.contains { !$0.keys.isEmpty }
        actions = Set(peers.compactMap { $0.action(context)?.label })
    }
}

/** The only table of the sections: a head, when it has one, and lines with a divider between them. */
struct RowTable: View {
    /** Row with the texts of the head, nil for a table without a head. */
    var head: Row?
    let rows: [Row]
    /** Rows of all tables of the section, which share their columns. */
    let section: [Row]
    let context: RowContext
    /** Size that fills the whole bar. */
    let largestSize: Int64

    var body: some View {
        let columns = RowColumns(rows, section: section, context)
        LazyVStack(spacing: 0) {
            if let head {
                headLine(head)
            }
            ForEach(rows) { row in
                VStack(spacing: 0) {
                    if row.id != rows.first?.id {
                        Palette.border.frame(height: 1).padding(.horizontal, SectionStyle.boxPadding)
                    } else if head != nil {
                        Palette.line.frame(height: 1)
                    }
                    RowView(row: row, key: (head?.title ?? "") + "/" + row.title, context: context, columns: columns, largestSize: largestSize)
                        .background(context.found == row.title ? Palette.found : .clear)
                }
            }
        }
        .background(Palette.card)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line))
        .padding(.horizontal, -SectionStyle.boxPadding)
    }

    private func headLine(_ head: Row) -> some View {
        HStack(spacing: TableStyle.iconGap) {
            if let app = head.app {
                ProgramIcon(app: app, size: TableStyle.headIconSize)
            }
            Text(head.title).typography(14, .semibold).accessibilityAddTraits(.isHeader)
            if !head.detail.isEmpty {
                Note(text: head.detail)
            }
            Spacer(minLength: 0)
            if !head.value.isEmpty {
                ValueText(text: head.value, color: rows.isEmpty && head.app == nil ? Palette.muted : Palette.text)
            }
            if let access = head.access {
                Button(tr("Allow…", "Дазволіць…", "Разрешить…")) { context.allow(access) }.buttonStyle(ControlStyle())
            }
            if head.hasMonitor {
                Button(tr("Activity Monitor", "Маніторынг сістэмы", "Мониторинг системы"), action: openActivityMonitor).buttonStyle(ControlStyle())
            }
        }
        .padding(.horizontal, SectionStyle.boxPadding)
        .frame(height: TableStyle.lineHeight)
    }
}

/** Icon of an app, or a gear for a program without one. */
struct ProgramIcon: View {
    /** Path of the app. */
    let app: String?
    var size = TableStyle.iconSize

    var body: some View {
        Group {
            if let app {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app)).resizable()
            } else {
                Image(systemName: "gearshape.fill").font(.system(size: 16)).foregroundStyle(Palette.muted)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
