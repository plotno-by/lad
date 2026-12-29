/**
 * @see https://developer.apple.com/documentation/swiftui/scrollviewreader
 * @see https://developer.apple.com/documentation/swiftui/view/ongeometrychange(for:of:action:)
 */
import SwiftUI

/** Width of the open section under which the size bars leave their place to the names. */
private let narrowSection = 640.0

/** Sidebar with the sections and the open section beside it. */
struct Content: View {
    @ObservedObject var model: Model
    /** Draws the window for a picture: with the personal text hidden and without the views that a picture cannot hold. */
    var isPicture = false
    /** Tells that the open section is too narrow for the size bars. */
    private var isNarrow = State(initialValue: false)

    init(model: Model, isPicture: Bool = false) {
        self.model = model
        self.isPicture = isPicture
    }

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
        .task { await SystemLoad.shared.watch() }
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
        .onGeometryChange(for: Bool.self) { $0.size.width < narrowSection } action: { isNarrow.wrappedValue = $0 }
        .background(Palette.selected)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private var page: some View {
        if model.selected == 0 {
            Summary(report: model.reports[0], caches: cachesIndex.flatMap { model.reports[$0]?.size } ?? 0, found: model.found) {
                cachesIndex.map { model.show($0) }
            }
        } else {
            section(model.selected)
                .padding(.horizontal, SectionStyle.inset)
                .padding(.vertical, SectionStyle.verticalInset)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var cachesIndex: Int? {
        sections.firstIndex { $0.name.en == cachesPhrase.en }
    }

    /** Scrolls to the row that the search has found, after the page is drawn. */
    private func reveal(_ reader: ScrollViewProxy) {
        guard let found = model.found, let rows = model.reports[model.selected]?.rows,
            let row = rows.flatMap({ $0.isCard ? $0.children : [$0] }).first(where: { $0.title == found })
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
            kind: sections[index], report: model.reports[index], isWaiting: model.isWaiting(index), isActing: model.acting.contains(index), commands: model.commands(index), context: context(index))
    }

    private func context(_ index: Int) -> RowContext {
        let kind = sections[index]
        return RowContext(
            hidesPersonal: isPicture, isNarrow: isNarrow.wrappedValue, hasEqualDigits: kind.purpose == .space || kind.hasEqualDigits,
            barColor: kind.isCleanable ? Palette.cleanable : Palette.bar,
            warningColor: model.reports[index]?.isBad == true ? Palette.warning : [.advising, .limited].contains(model.reports[index]?.state) ? Palette.advice : Palette.text,
            found: model.found, excluded: model.excluded, explained: model.explained, isRemoving: !model.removing.isEmpty || model.isCleaning,
            ending: model.ending, closing: model.closing, changing: model.changing,
            explain: { model.explained = model.explained == $0 ? nil : $0 }, allow: { model.openSteps([$0]) },
            toggleExclusion: { model.toggleExclusion($0, in: index) }, remove: model.askRemoval, erase: { model.question = .erasure($0) },
            quit: { model.startEnding($0, isForced: false) }, close: model.startClosing, changeStartup: model.askStartup, perform: { model.perform($0, in: index) })
    }
}
