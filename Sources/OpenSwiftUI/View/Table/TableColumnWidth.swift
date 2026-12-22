// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import CoreGraphics

struct TableColumnWidth {
    private var minimum: CGFloat = 24
    private var ideal: CGFloat = 120
    private var maximum: CGFloat = .infinity

    mutating func update(minimum: CGFloat?, ideal: CGFloat?, maximum: CGFloat?) {
        if let minimum, minimum >= 0, minimum.isFinite { self.minimum = minimum }
        if let maximum, maximum >= 0 { self.maximum = maximum }
        self.maximum = max(self.minimum, self.maximum)
        if let ideal, ideal.isFinite { self.ideal = ideal }
        self.ideal = clamped(self.ideal)
    }

    var isResizable: Bool { minimum < maximum }

    func clamped(_ width: CGFloat) -> CGFloat {
        min(maximum, max(minimum, width))
    }

    static func widths(_ columns: [Self], resized: [Int: CGFloat], available: CGFloat) -> [CGFloat] {
        var widths = columns.indices.map { index in
            columns[index].clamped(resized[index] ?? columns[index].ideal)
        }
        guard available.isFinite else { return widths }
        var remaining = available - widths.reduce(0, +)
        var flexible = columns.indices.filter { resized[$0] == nil && widths[$0] < columns[$0].maximum }

        while remaining > 0, !flexible.isEmpty {
            let increment = remaining / CGFloat(flexible.count)
            var needsRedistribution = false
            for index in flexible {
                let width = widths[index] + increment
                let clamped = columns[index].clamped(width)
                needsRedistribution = needsRedistribution || clamped < width
                remaining -= clamped - widths[index]
                widths[index] = clamped
            }
            if !needsRedistribution { break }
            flexible.removeAll { widths[$0] >= columns[$0].maximum }
        }
        return widths
    }
}
#endif
