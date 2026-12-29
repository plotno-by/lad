/**
 * @see https://developer.apple.com/documentation/swiftui/lazyvgrid
 */
import SwiftUI

/** First section with the state of the disk and the facts about the Mac. */
struct Summary: View {
    let report: Report?
    /** Title of the fact that the search has found. */
    let found: String?
    @ObservedObject private var load = SystemLoad.shared

    init(report: Report?, found: String?) {
        self.report = report
        self.found = found
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitleLine(
                title: tr("Disk space", "Месца на дыску", "Место на диске"), state: report.map { $0.disk.map { freeText(formatSize($0.free), of: formatSize($0.total)) } ?? "" } ?? tr("Checking…", "Правяраю…", "Проверяю…"),
                mark: report == nil ? Mark(symbol: "") : nil, color: report == nil ? Palette.muted : Palette.text, hasEqualDigits: true
            ) {}
            // The bar stands empty during the first check, so the lines under it do not move.
            if report == nil || report?.disk != nil {
                UsageBar(share: report?.disk.map { Double($0.total - $0.free) / Double(max($0.total, 1)) } ?? 0).padding(.top, 12)
            }
            LoadBars().padding(.top, 20)
            if let rows = report?.rows, !rows.isEmpty {
                Palette.line.frame(height: 1).padding(.vertical, 20)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: 3), alignment: .leading, spacing: 16) {
                    ForEach(rows) { fact($0.title, $0.value, isWarning: $0.warning) }
                    if let memory = load.memory {
                        fact(tr("Swap file", "Файл падпампоўкі", "Файл подкачки"), formatMemory(memory.swap))
                    }
                }
            }
        }
    }

    private func fact(_ title: String, _ value: String, isWarning: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).typography(14, .semibold)
            ValueText(text: value, color: isWarning ? Palette.warning : Palette.muted, hasEqualDigits: true)
        }
        .fixedSize(horizontal: false, vertical: true)
        .marksFound(found == title, padding: 8)
    }
}
