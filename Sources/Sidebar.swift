/**
 * @see https://github.com/shadcn-ui/ui/blob/HEAD/apps/v4/registry/new-york-v4/ui/sidebar.tsx
 * @see https://github.com/CodeEditApp/CodeEdit/blob/HEAD/CodeEdit/Features/Settings/SettingsView.swift
 * @see https://github.com/Aeastr/SettingsKit/blob/HEAD/demo/SystemSettingsReplica/Sources/ReplicaWindow.swift
 */
import SwiftUI

/** Sizes of the sidebar. The heights, the gaps and the icons are those of the sidebar in System Settings of macOS, rounded to the scale of Tailwind. */
enum SidebarStyle {
    static let width = 256.0
    static let padding = 8.0
    static let bottom = 8.0
    /** Space between two groups of sections. */
    static let groupGap = 12.0
    /** Height of the line with a section. */
    static let rowHeight = 32.0
    /** Height of the line with the version. */
    static let versionHeight = 36.0
    /** Width of the menu above the line with the version. */
    static let menuWidth = width - padding * 2
    static let iconSize = 20.0
    /** Space between an icon and its text, which puts all texts of the sidebar on one axis. */
    static let iconGap = 8.0
}

/** Icons of the sections by the names of their files. */
private let sectionIcons: [String: NSImage] = Dictionary(
    uniqueKeysWithValues: sections.compactMap { section in
        Bundle.main.url(forResource: section.icon, withExtension: "svg", subdirectory: "icons").flatMap(NSImage.init).map { (section.icon, $0) }
    })

/** Section or a row of a section that the search has found. */
struct SearchResult: Identifiable {
    let section: Int
    /** Row of the section, nil for the section itself. */
    var row: Row?

    var id: String {
        "\(section)/\(row?.title ?? "")"
    }
}

/** List of all sections with the search above it and the version below it. */
struct Sidebar: View {
    @ObservedObject var model: Model
    /** Draws the sidebar for a picture, which cannot hold a text field and a scroll view. */
    var isPicture = false

    var body: some View {
        VStack(spacing: SidebarStyle.padding) {
            SearchField(text: $model.search, isPicture: isPicture)
            if isPicture {
                list
                Spacer(minLength: 0)
            } else {
                ScrollView { list }.scrollIndicators(.automatic)
            }
            version
        }
        .padding(.horizontal, SidebarStyle.padding)
        .padding(.bottom, SidebarStyle.bottom)
        .frame(width: SidebarStyle.width)
    }

    private var query: String {
        model.search.trimmingCharacters(in: .whitespaces)
    }

    @ViewBuilder
    private var list: some View {
        if query.isEmpty {
            VStack(spacing: 0) {
                ForEach(sections.indices, id: \.self) { index in
                    SidebarRow(isSelected: model.selected == index, height: SidebarStyle.rowHeight) { model.show(index) } content: { isSelected in
                        SectionIcon(section: sections[index])
                        Text(sections[index].title).typography(14).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        SectionBadge(section: sections[index], report: model.reports[index], isLoading: model.loading.contains(index), isSelected: isSelected)
                    }
                    .padding(.top, sections[index].startsGroup ? SidebarStyle.groupGap : 0)
                }
            }
        } else {
            let results = model.find(query)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(results) { result in
                    let isSelected = model.selected == result.section && model.found == result.row?.title
                    SidebarRow(isSelected: isSelected, height: result.row == nil ? SidebarStyle.rowHeight : 44) { model.show(result.section, row: result.row) } content: { _ in
                        SectionIcon(section: sections[result.section])
                        VStack(alignment: .leading, spacing: 0) {
                            matched(result.row?.title ?? sections[result.section].title).lineLimit(1).truncationMode(.tail)
                            if result.row != nil {
                                Note(text: sections[result.section].title, size: 12)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .help(result.row?.title ?? "")
                }
                if results.isEmpty {
                    let text = "Nothing found"
                    Note(text: tr(text, text, text)).padding(.horizontal, SidebarStyle.padding).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    /** Draws a text with its part that matches the search in bold. */
    private func matched(_ text: String) -> some View {
        guard let range = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) else {
            return Text(text).typography(14)
        }
        let match = Text(text[range]).font(Font(brandFont(14, .bold)))
        return (Text(text[..<range.lowerBound]) + match + Text(text[range.upperBound...])).typography(14)
    }

    /** Line with the version that opens the menu. */
    private var version: some View {
        SidebarRow(isSelected: model.isMenuOpen, height: SidebarStyle.versionHeight) { model.isMenuOpen.toggle() } content: { _ in
            // The icon of the app has empty edges, so it is drawn larger than its place.
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 24, height: 24).frame(width: SidebarStyle.iconSize, height: SidebarStyle.iconSize).accessibilityHidden(true)
            Text("\(appName) \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")").typography(14).lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted).frame(width: 16, height: 16)
        }
    }
}

/** Line of the sidebar that can be chosen. */
private struct SidebarRow<Content: View>: View {
    let isSelected: Bool
    let height: CGFloat
    let action: () -> Void
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        Hover { isHovered in
            Button(action: action) {
                HStack(spacing: SidebarStyle.iconGap) { content(isSelected) }
                    .padding(.horizontal, SidebarStyle.padding)
                    .frame(height: height)
                    .background(isSelected ? Palette.selected : isHovered ? Palette.hover : .clear, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

/** Colorful icon of a section. */
private struct SectionIcon: View {
    let section: SectionKind

    var body: some View {
        Group {
            if let image = sectionIcons[section.icon] {
                Image(nsImage: image).resizable()
            } else {
                Color.clear
            }
        }
        .frame(width: SidebarStyle.iconSize, height: SidebarStyle.iconSize)
        .accessibilityHidden(true)
    }
}

/** Warning of a section and its number: the size on the disk or the number of the items. */
private struct SectionBadge: View {
    let section: SectionKind
    let report: Report?
    let isLoading: Bool
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 4) {
            if report?.isBad == true {
                mark(.problem)
            } else if report?.state == .advising || report?.state == .limited {
                mark(.advice)
            }
            if section.hasNumber {
                if isLoading || (report == nil && !section.isManual) {
                    ProgressView().controlSize(.mini).accessibilityLabel(tr("Checking…", "Правяраю…", "Проверяю…"))
                } else {
                    Text(number ?? "–").typography(12).monospacedDigit().foregroundStyle(isSelected ? Palette.selectedMuted : Palette.muted).fixedSize()
                        .accessibilityLabel(number ?? unknown)
                        .help(number == nil ? unknown : "")
                }
            }
        }
    }

    /** Size or number of the items, nil when it is unknown. */
    private var number: String? {
        guard let report, report.state != .closed, report.state != .unchecked else {
            return nil
        }
        return report.size.map(formatSize) ?? report.count.map { String($0) }
    }

    /** Reason why there is no number. */
    private var unknown: String {
        let text = "Not checked yet"
        return report?.verdict ?? tr(text, text, text)
    }

    private func mark(_ mark: Mark) -> some View {
        Image(systemName: mark.symbol).font(.system(size: 14)).foregroundStyle(mark.color).accessibilityLabel(report?.verdict ?? "")
    }
}

/** Field of the search with a button that clears it. */
private struct SearchField: View {
    @Binding var text: String
    let isPicture: Bool
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: SidebarStyle.iconGap) {
            Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(Palette.muted).frame(width: SidebarStyle.iconSize, height: SidebarStyle.iconSize).accessibilityHidden(true)
            if isPicture {
                Text(text.isEmpty ? prompt : text).typography(14).foregroundStyle(text.isEmpty ? Palette.muted : Palette.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Palette.muted))
                    .textFieldStyle(.plain).font(Font(brandFont(14))).focused($isFocused).accessibilityLabel(prompt)
            }
            if !text.isEmpty {
                let label = "Clear"
                Button { text = "" } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted).frame(width: 16, height: 16).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr(label, label, label))
            }
        }
        .padding(.horizontal, SidebarStyle.padding)
        .frame(height: 36)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isFocused ? Palette.text : Palette.line))
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: 11).stroke(Palette.text.opacity(0.3), lineWidth: 3).padding(-1.5)
            }
        }
        // macOS puts the cursor into the first field of a new window, which would light up the search at every start.
        .onAppear { DispatchQueue.main.async { isFocused = false } }
    }

    private var prompt: String {
        let text = "Search"
        return tr(text, text, text)
    }
}

extension Model {
    /** Opens a section and marks the row that the search has found in it. */
    func show(_ section: Int, row: Row? = nil) {
        explained = nil
        selected = section
        found = row?.title
    }

    /**
     * Finds the sections and the rows whose names contain a text.
     *
     * - searches only the reports that are already collected, and nothing leaves the Mac
     * - puts the sections first
     * - shows equal names of one section once
     */
    func find(_ query: String) -> [SearchResult] {
        func matches(_ text: String) -> Bool {
            text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        let titles = sections.indices.filter { matches(sections[$0].title) }.map { SearchResult(section: $0) }
        let rows = sections.indices.flatMap { index -> [SearchResult] in
            var known = Set<String>()
            return (reports[index]?.rows ?? []).flatMap { $0.isCard ? $0.children : [$0] }
                .filter { matches($0.title) && known.insert($0.title).inserted }.map { SearchResult(section: index, row: $0) }
        }
        return titles + rows
    }
}
