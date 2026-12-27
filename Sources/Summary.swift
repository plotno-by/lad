/**
 * @see https://developer.apple.com/documentation/swiftui/lazyvgrid
 */
import SwiftUI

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
