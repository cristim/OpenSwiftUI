// Copyright (C) 2026 Lubos Dolezel

import OpenCoreGraphicsShims
@testable import OpenSwiftUICore
import Testing

/// 40 point lines, 10 apart, in a viewport of 500 points. SwiftUI on macOS 26.7.3 has the same windows, but not always the
/// one line more: at 60 it makes no line 12.
struct LazyLinesTests {
    private func measured(_ range: Range<Int>, extent: CGFloat = 40, gap: CGFloat? = nil) -> [Int: LazyLines.Measurement] {
        Dictionary(uniqueKeysWithValues: range.map { ($0, .init(extent: extent, gap: gap)) })
    }

    private func lines(count: Int, measured range: Range<Int>) -> LazyLines {
        var lines = LazyLines()
        lines.update(count: count, spacing: 10, measured: measured(range))
        return lines
    }

    @Test
    func nothingMeasured() {
        var lines = lines(count: 268, measured: 0 ..< 0)
        #expect(lines.window(visible: 0 ..< 500) == 0 ..< 2)
        var one = self.lines(count: 1, measured: 0 ..< 1)
        #expect(one.window(visible: 0 ..< 500) == 0 ..< 1)
        #expect(one.totalExtent == 40)
        var none = self.lines(count: 0, measured: 0 ..< 0)
        #expect(none.window(visible: 0 ..< 500).isEmpty)
        #expect(none.totalExtent == 0)
    }

    @Test(arguments: [
        (0, 0 ..< 11), (20, 0 ..< 12), (60, 1 ..< 13), (400, 8 ..< 19), (2000, 40 ..< 51), (12890, 258 ..< 268),
    ] as [(CGFloat, Range<Int>)])
    func visibleLinesAndOneMore(offset: CGFloat, window: Range<Int>) {
        var lines = lines(count: 268, measured: 0 ..< 2)
        #expect(lines.totalExtent == 13390)
        #expect(lines.window(visible: offset ..< offset + 500) == window)
    }

    @Test
    func outOfSight() {
        var lines = lines(count: 90, measured: 0 ..< 2)
        #expect(lines.window(visible: -3000 ..< -2500) == 0 ..< 2)
        #expect(lines.window(visible: 5000 ..< 5500) == 0 ..< 2)
        #expect(lines.window(visible: -300 ..< 200) == 0 ..< 5)
    }

    @Test(arguments: [
        (0, 0 ..< 10), (1, 0 ..< 11), (40, 1 ..< 11), (60, 1 ..< 12), (-300, 0 ..< 4), (-500, 0 ..< 0), (5000, 0 ..< 0),
    ] as [(CGFloat, Range<Int>)])
    func linesOnScreen(offset: CGFloat, seen: Range<Int>) {
        var lines = lines(count: 90, measured: 0 ..< 2)
        _ = lines.window(visible: offset ..< offset + 500)
        let result = lines.linesInSight(offset ..< offset + 500)
        #expect(seen.isEmpty ? result.isEmpty : result == seen)
    }

    /// Lines without extent at both ends: on the top edge, and on the bottom edge only at the end of the content.
    @Test
    func linesWithoutExtentOnTheEdges() {
        var lines = LazyLines()
        let empty = LazyLines.Measurement(extent: 0, gap: nil)
        lines.update(count: 5, spacing: 0, measured: measured(1 ..< 4).merging([0: empty, 4: empty]) { $1 })
        #expect(lines.linesInSight(0 ..< 80) == 0 ..< 3)
        #expect(lines.linesInSight(40 ..< 120) == 2 ..< 5)
    }

    @Test
    func visibleLinesStayInPlace() {
        var lines = lines(count: 100, measured: 0 ..< 19)
        #expect(lines.window(visible: 2000 ..< 2500) == 40 ..< 51)
        lines.update(count: 100, spacing: 10, measured: measured(0 ..< 19).merging(measured(40 ..< 51, extent: 120)) { $1 })
        #expect(lines.start(of: 39) == 1950)
        #expect(lines.start(of: 40) == 2000)
        #expect(lines.start(of: 41) == 2130)
        #expect(lines.window(visible: 2000 ..< 2500) == 40 ..< 45)
        // 21 lines before the visible ones keep 40 points, the 49 after the measured ones have the average
        let average = CGFloat(19 * 40 + 11 * 120) / 30
        #expect(abs(lines.totalExtent - (40 * 50 + 11 * 130 + 49 * (average + 10) - 10)) < 0.001)
    }

    @Test
    func unknownGapsAreTheAverageOfTheMeasured() {
        var lines = LazyLines()
        lines.update(count: 4, spacing: nil, measured: measured(0 ..< 2, extent: 16, gap: 0))
        #expect((0 ..< 4).map(lines.start(of:)) == [0, 16, 32, 48])
        #expect(lines.totalExtent == 64)
    }

    @Test
    func newSpacing() {
        var lines = LazyLines()
        lines.update(count: 100, spacing: nil, measured: measured(0 ..< 20, gap: 0))
        _ = lines.window(visible: 2000 ..< 2500)
        lines.update(count: 100, spacing: 10, measured: measured(0 ..< 20, gap: 0))
        #expect(lines.totalExtent == 4990)
        lines.update(count: 100, spacing: 4, measured: measured(0 ..< 20, gap: 0))
        #expect(lines.start(of: 99) == 4356)
        lines.update(count: 100, spacing: nil, measured: measured(0 ..< 20, gap: 0))
        #expect(lines.totalExtent == 4000)
    }

    /// Other rows can take the place of the measured ones.
    @Test
    func otherLinesOfTheSameNumber() {
        var lines = lines(count: 100, measured: 0 ..< 20)
        lines.update(count: 100, spacing: 10, measured: measured(0 ..< 2, extent: 90))
        #expect(lines.totalExtent == 9990)
    }

    @Test
    func fewerLines() {
        var lines = lines(count: 268, measured: 0 ..< 268)
        _ = lines.window(visible: 10000 ..< 10500)
        lines.update(count: 5, spacing: 10, measured: measured(0 ..< 2))
        #expect(lines.totalExtent == 240)
        #expect(lines.window(visible: 0 ..< 500) == 0 ..< 5)
        lines.update(count: 7, spacing: 10, measured: measured(0 ..< 2))
        #expect(lines.totalExtent == 340)
    }

    @Test
    func infiniteLine() {
        var lines = lines(count: 2, measured: 0 ..< 1)
        lines.update(count: 2, spacing: 10, measured: [0: .init(extent: .infinity, gap: nil)])
        #expect(lines.totalExtent == 10)
    }
}
