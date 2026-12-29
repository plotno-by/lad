/**
 * @see https://developer.apple.com/documentation/swiftui/lazyvgrid
 * @see https://developer.apple.com/documentation/swiftui/viewthatfits
 * @see https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion
 */
import SwiftUI

/** Part of the disk below which the free space counts as almost gone. */
private let lowSpace = 0.1

/** Smallest width of the open section at which the facts stand in four columns. */
private let wideSummary = 640.0

/** Seconds in which the crosses of the fabric appear or disappear. */
private let stitchingTime = 0.6

/** First section with the state of the disk, the load and the facts about the Mac. */
struct Summary: View {
    let report: Report?
    /** Size of the caches in bytes, 0 when there are none or they are not checked yet. */
    let caches: Int64
    /** Title of the fact that the search has found. */
    let found: String?
    let openCaches: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    init(report: Report?, caches: Int64, found: String?, openCaches: @escaping () -> Void) {
        self.report = report
        self.caches = caches
        self.found = found
        self.openCaches = openCaches
    }

    var body: some View {
        VStack(spacing: 0) {
            // The fabric stands empty during the first check, so the lines under it do not move.
            if report == nil || report?.disk != nil {
                disk.padding(.horizontal, SectionStyle.inset).padding(.top, 24).padding(.bottom, 16)
                Fabric(used: share(used), caches: share(min(caches, used)), isFull: isFull)
                    .animation(reducesMotion ? nil : .easeInOut(duration: stitchingTime), value: [used, caches])
            }
            ViewThatFits(in: .horizontal) {
                details(isNarrow: false).frame(minWidth: wideSummary)
                details(isNarrow: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var used: Int64 {
        report?.disk.map { max(0, $0.total - $0.free) } ?? 0
    }

    private var isFull: Bool {
        report?.disk.map { Double($0.free) < Double($0.total) * lowSpace } ?? false
    }

    /** Returns the part of the disk that a size takes. */
    private func share(_ size: Int64) -> Double {
        Double(size) / Double(max(report?.disk?.total ?? 1, 1))
    }

    /** Free space with the size of the caches at the right edge. */
    private var disk: some View {
        HStack(alignment: .bottom, spacing: SectionStyle.columnGap) {
            VStack(alignment: .leading, spacing: 0) {
                Text(freeText).typography(32, .semibold).tracking(-0.32).monospacedDigit()
                    .foregroundStyle(report == nil ? Palette.muted : isFull ? Palette.warning : Palette.text)
                ValueText(text: totalText, color: Palette.muted, hasEqualDigits: true)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if report != nil, caches > 0 {
                CachesLink(size: caches, color: isFull ? Palette.cleanable : Palette.fabricCaches, action: openCaches)
            }
        }
    }

    private var freeText: String {
        guard let disk = report?.disk else {
            return tr("Checking…", "Праверка…", "Проверка…")
        }
        return tr("\(formatSize(disk.free)) free", "Вольна \(formatSize(disk.free))", "Свободно \(formatSize(disk.free))")
    }

    /** Size of the disk, with a space that keeps the place during the first check. */
    private var totalText: String {
        guard let disk = report?.disk else {
            return " "
        }
        return tr("of \(formatSize(disk.total)) on disk", "з \(formatSize(disk.total)) на дыску", "из \(formatSize(disk.total)) на диске")
    }

    private func details(isNarrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            LoadCharts(isNarrow: isNarrow)
            if let rows = report?.rows, !rows.isEmpty {
                Palette.line.frame(height: 1)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: isNarrow ? 2 : 4), alignment: .leading, spacing: 16) {
                    ForEach(rows) { Fact(title: $0.title, value: $0.value, isWarning: $0.warning).marksFound(found == $0.title, padding: 8) }
                    SwapFact()
                }
            }
        }
        .padding(SectionStyle.inset)
    }
}

/** Name of a fact with its value under it. */
private struct Fact: View {
    let title: String
    let value: String
    var isWarning = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).typography(14, .semibold)
            ValueText(text: value, color: isWarning ? Palette.warning : Palette.muted, hasEqualDigits: true)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/** Size of the swap file, apart from the other facts, so a new measurement does not draw the whole page again. */
private struct SwapFact: View {
    @ObservedObject private var load = SystemLoad.shared

    var body: some View {
        if let memory = load.memory {
            Fact(title: tr("Swap file", "Файл падпампоўкі", "Файл подкачки"), value: formatMemory(memory.swap))
        }
    }
}

/** Button with the size of the caches, which explains the bright crosses and opens their section. */
private struct CachesLink: View {
    let size: Int64
    let color: Color
    let action: () -> Void
    /** Space around the text, which makes the button easier to hit. */
    private let padding = 4.0

    var body: some View {
        Button(action: action) {
            Hover { isHovered in
                HStack(spacing: 8) {
                    Path { path in
                        path.move(to: CGPoint(x: 2, y: 2))
                        path.addLine(to: CGPoint(x: 8, y: 8))
                        path.move(to: CGPoint(x: 8, y: 2))
                        path.addLine(to: CGPoint(x: 2, y: 8))
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .frame(width: 10, height: 10)
                    ValueText(text: "\(cachesPhrase.text) \(formatSize(size))", hasEqualDigits: true)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(isHovered ? Palette.text : Palette.muted)
                }
                .fixedSize()
                .padding(padding)
                .background(isHovered ? Palette.tint : .clear, in: RoundedRectangle(cornerRadius: 8).inset(by: -4))
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .padding(-padding)
    }
}
