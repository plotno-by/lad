/**
 * @see https://developer.apple.com/documentation/swiftui/canvas
 * @see https://developer.apple.com/documentation/swiftui/animatable
 * @see https://github.com/plotno-by/lad/blob/HEAD/web/lib/ornament.ts
 * @see https://github.com/hrbrmstr/waffle
 */
import SwiftUI

/** Sizes of the cross-stitch, the same as on the site. */
enum Stitch {
    /** Side of the square that one cross takes. */
    static let cell = 6.0
    /** Half of the side of a cross, as a part of the cell. */
    static let half = 0.32
    /** Width of the thread, as a part of the cell. */
    static let thread = 0.29

    static let style = StrokeStyle(lineWidth: cell * thread, lineCap: .round)
}

extension Path {
    /** Adds the cross of a cell. The columns can stand wider apart to fill the whole width. */
    mutating func addCross(column: Int, row: Int, step: Double = Stitch.cell) {
        let x = (Double(column) + 0.5) * step
        let y = (Double(row) + 0.5) * Stitch.cell
        let half = Stitch.half * Stitch.cell
        move(to: CGPoint(x: x - half, y: y - half))
        addLine(to: CGPoint(x: x + half, y: y + half))
        move(to: CGPoint(x: x + half, y: y - half))
        addLine(to: CGPoint(x: x - half, y: y + half))
    }
}

/** Ornament of the marks of the product, whose crosses are put in the order in which the disk fills up. */
private enum Ornament {
    /** Cell with a cross. */
    struct Cell {
        let column: Int
        let row: Int
        /** Tells that the mark of the cell belongs to the shifted rows. */
        let isShifted: Bool
        let weight: Double
    }

    /** Mark of the product, a letter is a cross. */
    private static let mark = [
        ".....X.....",
        "....XXX....",
        "...XX.XX...",
        "..X.XXX.X..",
        ".XXXXXXXXX.",
        "XX.XX.XX.XX",
        ".XXXXXXXXX.",
        "..X.XXX.X..",
        "...XX.XX...",
        "....XXX....",
        ".....X.....",
    ].map { $0.map { $0 == "X" } }

    static let rows = 35
    /** Distance between the centers of two neighboring marks of one row. */
    private static let step = 12
    /** Distance from the center of a mark to its corner. */
    private static let radius = 5
    /** Cell in which the center of the first mark lies. */
    private static let origin = (column: 3, row: 5)
    /** Part of the width over which the edge of the stitched part is scattered. */
    private static let scatter = 0.12

    /** Cells of the last drawn width, because the order changes only with the width. */
    @MainActor private static var cache: (columns: Int, cells: [Cell]) = (0, [])

    /** Returns a number from 0 to 1 that is always the same for a cell. */
    private static func noise(_ column: Int, _ row: Int) -> Double {
        let value = sin(Double(column) * 127.1 + Double(row) * 311.7) * 43758.5453
        return value - value.rounded(.down)
    }

    /** Tells whether the mark over a cell is a shifted one, or returns nil when the cell has no cross. */
    private static func isShifted(_ column: Int, _ row: Int) -> Bool? {
        for shift in [0, step / 2] {
            let center = { (value: Int, start: Int) in
                Int((Double(value - start - shift) / Double(step)).rounded()) * step + start + shift
            }
            let x = column - center(column, origin.column)
            let y = row - center(row, origin.row)
            if abs(x) + abs(y) <= radius {
                return mark[y + radius][x + radius] ? shift > 0 : nil
            }
        }
        return nil
    }

    /** Returns the cells with crosses from the first to the last one to be stitched. */
    @MainActor static func cells(columns: Int) -> [Cell] {
        if cache.columns != columns {
            var cells: [Cell] = []
            for row in 0..<rows {
                for column in 0..<columns {
                    if let isShifted = isShifted(column, row) {
                        cells.append(Cell(column: column, row: row, isShifted: isShifted, weight: Double(column) + noise(column, row) * Double(columns) * scatter))
                    }
                }
            }
            cache = (columns, cells.sorted { $0.weight < $1.weight })
        }
        return cache.cells
    }
}

/**
 * Embroidered band that shows how full the disk is.
 *
 * - stitches the used part of the crosses
 * - draws the last of them bright for the caches
 * - leaves the rest dark for the free space
 */
struct Fabric: View, Animatable {
    /** Used part of the disk from 0 to 1. */
    var used: Double
    /** Part of the disk that the caches take, which belongs to the used one. */
    var caches: Double
    /** Tells that the disk is almost full. */
    let isFull: Bool

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(used, caches) }
        set { (used, caches) = (newValue.first, newValue.second) }
    }

    var body: some View {
        Canvas { context, size in
            let cells = MainActor.assumeIsolated { Ornament.cells(columns: Int((size.width / Stitch.cell).rounded(.up))) }
            let stitched = Int((Double(cells.count) * used).rounded())
            let kept = stitched - Int((Double(cells.count) * caches).rounded())
            var (main, shifted, bright, empty) = (Path(), Path(), Path(), Path())
            for (index, cell) in cells.enumerated() {
                if index >= stitched {
                    empty.addCross(column: cell.column, row: cell.row)
                } else if index >= kept {
                    bright.addCross(column: cell.column, row: cell.row)
                } else if cell.isShifted {
                    shifted.addCross(column: cell.column, row: cell.row)
                } else {
                    main.addCross(column: cell.column, row: cell.row)
                }
            }
            context.stroke(empty, with: .color(Palette.fabricEmpty), style: Stitch.style)
            context.stroke(main, with: .color(isFull ? Palette.fabricFull : Palette.fabric), style: Stitch.style)
            context.stroke(shifted, with: .color(isFull ? Palette.fabricFullShifted : Palette.fabricShifted), style: Stitch.style)
            context.stroke(bright, with: .color(isFull ? Palette.cleanable : Palette.fabricCaches), style: Stitch.style)
        }
        .frame(height: Double(Ornament.rows) * Stitch.cell)
        .background(Palette.card)
        .accessibilityHidden(true)
    }
}
