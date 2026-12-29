/**
 * @see https://developer.apple.com/documentation/swiftui/lazyvgrid
 */
import SwiftUI

/** First part of the first panel with the state of the disk and the facts about the Mac. */
struct Summary: View {
    let report: Report?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitleLine(
                title: tr("Disk space", "Месца на дыску", "Место на диске"), state: report == nil ? tr("Checking…", "Правяраю…", "Проверяю…") : "",
                mark: report == nil ? Mark(symbol: "") : nil, color: Palette.muted
            ) {}
            if let disk = report?.disk {
                UsageBar(share: Double(disk.total - disk.free) / Double(max(disk.total, 1))).padding(.top, 12)
                FreeLegend(free: formatSize(disk.free), total: formatSize(disk.total)).padding(.top, 8)
            }
            LoadBars().padding(.top, 20)
            if let rows = report?.rows, !rows.isEmpty {
                Palette.border.frame(height: 1).padding(.vertical, 20)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: 3), alignment: .leading, spacing: 16) {
                    ForEach(rows) { fact($0) }
                }
            }
        }
        .padding(SectionStyle.inset)
    }

    private func fact(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.title).typography(14, .semibold)
            ValueText(text: row.value, color: row.warning ? Palette.warning : Palette.muted, hasEqualDigits: true)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
