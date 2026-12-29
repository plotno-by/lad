/**
 * @see https://developer.apple.com/documentation/iokit/1514494-ioservicegetmatchingservices
 * @see https://developer.apple.com/documentation/iokit/1514293-ioregistryentrycreatecfproperty
 * @see https://developer.apple.com/documentation/swiftui/view/task(priority:_:)
 * @see https://github.com/exelban/stats/blob/HEAD/Kit/plugins/Charts.swift
 */
import AppKit
import IOKit
import SwiftUI

/** Seconds between two measurements of the load. */
let loadInterval = 1.0

/** Returns the share of the graphics processor time in use, or nil when the driver does not report it. */
func graphicsLoad() -> Double? {
    var iterator = io_iterator_t()
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
        return nil
    }
    defer { IOObjectRelease(iterator) }
    var shares: [Double] = []
    while case let service = IOIteratorNext(iterator), service != 0 {
        defer { IOObjectRelease(service) }
        let statistics = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any]
        if let percent = (statistics?["Device Utilization %"] as? NSNumber)?.doubleValue {
            shares.append(min(1, max(0, percent / 100)))
        }
    }
    return shares.max()
}

/** One measurement of the load, with parts from 0 to 1. */
struct LoadSample {
    var memory: Double?
    var processor: Double?
    var graphics: Double?
}

/** Number of the measurements that are kept, enough for a chart on a wide screen. */
private let historyLength = 400

/** Load of the processor and of the graphics and the use of the memory since the start of the app. */
final class SystemLoad: ObservableObject {
    static let shared = SystemLoad()

    /** Measurements from the oldest to the newest one, empty for the time when the window was not visible. */
    @Published private(set) var history: [LoadSample] = []
    /** Last measurement. */
    private(set) var current: LoadSample?
    private(set) var memory = readMemory()
    private let meter = LoadMeter()

    /**
     * Repeats the measurement until the window closes.
     *
     * The first one needs no wait, because the load is counted from the start of the app.
     */
    @MainActor func watch() async {
        while !Task.isCancelled {
            var sample = LoadSample()
            if current == nil || NSApp.occlusionState.contains(.visible) {
                memory = readMemory()
                sample = LoadSample(memory: memory.map { Double($0.total - $0.free) / Double(max($0.total, 1)) }, processor: meter.share(), graphics: graphicsLoad())
                current = sample
            }
            history = (history + [sample]).suffix(historyLength)
            try? await Task.sleep(nanoseconds: UInt64(loadInterval * 1_000_000_000))
        }
    }
}

/** Charts with the use of the memory and the load of the processor and of the graphics, side by side. */
struct LoadCharts: View {
    /** Leaves out the total memory, which does not fit into a narrow column. */
    let isNarrow: Bool
    @ObservedObject private var load = SystemLoad.shared

    init(isNarrow: Bool) {
        self.isNarrow = isNarrow
    }

    var body: some View {
        HStack(alignment: .top, spacing: SectionStyle.inset) {
            if let memory = load.memory {
                let (free, total) = (formatMemory(memory.free), formatMemory(memory.total))
                let text = isNarrow ? tr("\(free) free", "\(free) вольна", "\(free) свободно") : tr("\(free) free of \(total)", "\(free) вольна з \(total)", "\(free) свободно из \(total)")
                chart("RAM", text, \.memory)
            }
            chart("CPU", percent(load.current?.processor), \.processor)
            if load.current == nil || load.current?.graphics != nil {
                chart("GPU", percent(load.current?.graphics), \.graphics)
            }
        }
    }

    /** Formats a part, with a space that keeps the place until the first measurement. */
    private func percent(_ share: Double?) -> String {
        share.map { formatPercent(Int(($0 * 100).rounded())) } ?? " "
    }

    private func chart(_ title: String, _ state: String, _ value: KeyPath<LoadSample, Double?>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).typography(14, .semibold)
                ValueText(text: state, color: Palette.muted, hasEqualDigits: true)
            }
            .lineLimit(1)
            LoadChart(values: load.history.map { $0[keyPath: value] })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/** Embroidered chart in which a column of crosses is one measurement and the newest one stands at the right edge. */
private struct LoadChart: View {
    let values: [Double?]
    private let rows = 8

    var body: some View {
        Canvas { context, size in
            let columns = max(1, Int(size.width / Stitch.cell))
            let step = size.width / Double(columns)
            var (past, last, empty) = (Path(), Path(), Path())
            for column in 0..<columns {
                let index = values.count - columns + column
                let height = (index >= 0 ? values[index] : nil).map { min(rows, max(1, Int(($0 * Double(rows)).rounded(.up)))) } ?? 0
                for row in 0..<rows {
                    if row >= height {
                        empty.addCross(column: column, row: rows - 1 - row, step: step)
                    } else if column == columns - 1 {
                        last.addCross(column: column, row: rows - 1 - row, step: step)
                    } else {
                        past.addCross(column: column, row: rows - 1 - row, step: step)
                    }
                }
            }
            context.stroke(empty, with: .color(Palette.chartEmpty), style: Stitch.style)
            context.stroke(past, with: .color(Palette.chart), style: Stitch.style)
            context.stroke(last, with: .color(Palette.text), style: Stitch.style)
        }
        .frame(height: Double(rows) * Stitch.cell)
        .accessibilityHidden(true)
    }
}
