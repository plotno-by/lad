/**
 * @see https://developer.apple.com/documentation/iokit/1514494-ioservicegetmatchingservices
 * @see https://developer.apple.com/documentation/iokit/1514293-ioregistryentrycreatecfproperty
 * @see https://developer.apple.com/documentation/swiftui/view/task(priority:_:)
 */
import AppKit
import IOKit
import SwiftUI

/** Seconds between two measurements of the load. */
let loadInterval = 2.0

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

/** Current load of the processor and of the graphics and the use of the memory, measured while the window is visible. */
final class SystemLoad: ObservableObject {
    static let shared = SystemLoad()

    @Published private(set) var processor: Double?
    @Published private(set) var graphics: Double?
    @Published private(set) var memory = readMemory()
    private let meter = LoadMeter()

    /** Repeats the measurement until the view disappears. */
    @MainActor func watch() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64((processor == nil ? 0.5 : loadInterval) * 1_000_000_000))
            if processor == nil || NSApp.occlusionState.contains(.visible) {
                processor = meter.share()
                graphics = graphicsLoad()
                memory = readMemory()
            }
        }
    }
}

/** Rows with the use of the memory and the load of the processor and of the graphics. */
struct LoadBars: View {
    @ObservedObject private var load = SystemLoad.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let memory = load.memory {
                VStack(alignment: .leading, spacing: 8) {
                    row(tr("Memory", "Аператыўная памяць", "Оперативная память"), Double(memory.total - memory.free) / Double(max(memory.total, 1)), state: "")
                    FreeLegend(free: formatMemory(memory.free), total: formatMemory(memory.total), swap: formatMemory(memory.swap))
                }
            }
            row(tr("CPU", "Працэсар (CPU)", "Процессор (CPU)"), load.processor)
            if load.processor == nil || load.graphics != nil {
                row(tr("GPU", "Графіка (GPU)", "Графика (GPU)"), load.graphics)
            }
        }
        .task { await load.watch() }
    }

    private func row(_ title: String, _ share: Double?, state: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TitleLine(title: title, state: state ?? share.map { formatPercent(Int(($0 * 100).rounded())) } ?? "", hasEqualDigits: true) {}
            UsageBar(share: share ?? 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/** Names the free part of a bar, with the size of the swap file when it is given. */
struct FreeLegend: View {
    let free: String
    let total: String
    var swap: String?

    var body: some View {
        HStack(spacing: 16) {
            Spacer(minLength: 0)
            if let swap {
                text(tr("Swap file", "Файл падпампоўкі", "Файл подкачки"), swap)
            }
            HStack(spacing: 8) {
                Circle().fill(Palette.free).frame(width: 8, height: 8)
                text(tr("Free", "Вольна", "Свободно"), tr("\(free) of \(total)", "\(free) з \(total)", "\(free) из \(total)"))
            }
        }
    }

    private func text(_ name: String, _ value: String) -> some View {
        (Text(name + " ").font(Font(brandFont(12, .semibold))) + Text(value).foregroundStyle(Palette.muted)).typography(12).monospacedDigit().fixedSize()
    }
}

/** Bar with the used and the free part of something. */
struct UsageBar: View {
    /** Used part from 0 to 1. */
    let share: Double

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 2) {
                Palette.used.frame(width: max(0, share * geometry.size.width))
                Palette.free
            }
        }
        .frame(height: 12)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }
}
