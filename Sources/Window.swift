/**
 * @see https://developer.apple.com/documentation/swiftui/scrollviewreader
 */
import SwiftUI

/** Sidebar with the sections and the open section beside it. */
struct Content: View {
    @ObservedObject var model: Model
    /** Draws the window for a picture: with the personal text hidden and without the views that a picture cannot hold. */
    var isPicture = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(appName).font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.windowTitle).lineLimit(1).resetsOnClicks(model)
                Spacer(minLength: 0)
            }
            .padding(.leading, 92)
            .frame(height: headerHeight)
            HStack(spacing: 0) {
                Sidebar(model: model, isPicture: isPicture)
                workbench
            }
        }
        .foregroundStyle(Palette.text)
        .background(Palette.background)
        .overlay {
            if model.isMenuOpen {
                ZStack(alignment: .bottomLeading) {
                    Color.clear.contentShape(Rectangle()).onTapGesture { model.isMenuOpen = false }
                    AppMenu(model: model)
                        .padding(.leading, SidebarStyle.padding)
                        .padding(.bottom, SidebarStyle.bottom + SidebarStyle.versionHeight + 4)
                }
            }
        }
    }

    private var workbench: some View {
        VStack(spacing: 8) {
            WorkbenchHeader(model: model)
            if !model.hasAccess {
                access
            }
            plate
        }
        .padding(.trailing, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    /** Rounded surface with the open section. */
    private var plate: some View {
        Group {
            if isPicture {
                page.frame(maxHeight: .infinity, alignment: .top)
            } else {
                ScrollViewReader { reader in
                    ScrollView { page }
                        .onAppear { reveal(reader) }
                        .onChange(of: model.found) { reveal(reader) }
                }
                .id(model.selected)
            }
        }
        .background(Palette.selected)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var page: some View {
        Group {
            if model.selected == 0 {
                Summary(report: model.reports[0], found: model.found)
            } else {
                section(model.selected)
            }
        }
        .padding(.horizontal, SectionStyle.inset)
        // The first line of the overview is a text without a button, so it needs the space that a button has around its text.
        .padding(.vertical, SectionStyle.verticalInset + (model.selected == 0 ? SectionStyle.textPadding : 0))
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /** Scrolls to the row that the search has found, after the page is drawn. */
    private func reveal(_ reader: ScrollViewProxy) {
        guard let found = model.found, let rows = model.reports[model.selected]?.rows,
            let row = rows.flatMap({ $0.isCard ? $0.children : [$0] + $0.children }).first(where: { $0.title == found })
        else {
            return
        }
        DispatchQueue.main.async { reader.scrollTo(row.id, anchor: .center) }
    }

    /** Request for the full disk access. */
    private var access: some View {
        HStack(spacing: 12) {
            Text(model.needsRestart ? tr("Turn on \(appName) in the list and press “Restart”", "Уключыце \(appName) у спісе і націсніце «Перазапусціць»", "Включите \(appName) в списке и нажмите «Перезапустить»") : tr("A full check needs full disk access", "Для поўнай праверкі патрэбны поўны доступ да дыска", "Для полной проверки нужен полный доступ к диску"))
                .typography(14).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if model.needsRestart {
                Button(tr("Restart", "Перазапусціць", "Перезапустить"), action: model.restart).buttonStyle(ControlStyle(isAccent: true))
            } else {
                Button(tr("Request access", "Запытаць доступ", "Запросить доступ"), action: model.openAccessSettings).buttonStyle(ControlStyle(isAccent: true))
            }
        }
        .padding(.horizontal, SectionStyle.inset)
        .padding(.vertical, 12)
        .background(Palette.selected, in: RoundedRectangle(cornerRadius: 12))
    }

    private func section(_ index: Int) -> some View {
        SectionView(
            kind: sections[index], report: model.reports[index], isLoading: model.loading.contains(index), isActing: model.acting.contains(index),
            hidesPersonal: isPicture, found: model.found,
            excluded: model.excluded, openedRows: model.openedRows, press: { model.load(index, pressing: true) },
            toggleExclusion: { model.toggleExclusion($0, in: index) }, toggleRow: { model.openedRows.formSymmetricDifference([$0]) },
            isRemoving: !model.removing.isEmpty, remove: model.askRemoval, erase: { model.question = .erasure($0) },
            allow: { model.openSteps([$0]) }, openSettings: { model.openSettings(for: index) }, explained: model.explained, explain: { model.explained = model.explained == $0 ? nil : $0 },
            actions: LineActions(ending: model.ending, closing: model.closing, quit: { model.startEnding($0, isForced: false) }, close: model.startClosing, changing: model.changing, changeStartup: model.askStartup))
    }
}
