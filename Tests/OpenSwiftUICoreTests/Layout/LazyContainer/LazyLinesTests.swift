// Copyright (C) 2026 Lubos Dolezel

import OpenCoreGraphicsShims
import OpenAttributeGraphShims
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
        #expect(lines.linesInSight(40 ..< 120 - 0.001) == 2 ..< 5)
    }

    /// Only the number of views matters here.
    private struct CountedList: ViewList {
        let number: Int
        func count(style _: IteratorStyle) -> Int { number }
        func estimatedCount(style _: IteratorStyle) -> Int { number }
        var traitKeys: ViewTraitKeys? { nil }
        var viewIDs: ID.Views? { nil }
        var traits: ViewTraitCollection { .init() }
        func applyNodes(
            from _: inout Int, style _: IteratorStyle, list _: Attribute<any ViewList>?,
            transform _: inout SublistTransform, to _: ApplyBody
        ) -> Bool { true }
        func edit(forID _: ID, since _: TransactionID) -> Edit? { nil }
        func firstOffset<OtherID: Hashable>(forID _: OtherID, style _: IteratorStyle) -> Int? { nil }
    }

    /// The first two rows are 40 points high and the others 400, so the estimate of 40 has many more in sight than are.
    @Test(arguments: [1, 3])
    func estimatedPlacesPutNothingInSight(perLine: Int) {
        let state = LazyContainerState(isVertical: true)
        state.listChanged(to: CountedList(number: 20 * perLine), made: [0, 1])
        // Two of three columns are no line yet, so that nothing is measured.
        let first = perLine == 1 ? 2 : 0
        state.placed(lines: lines(count: 20, measured: 0 ..< first), childrenPerLine: perLine, isReversed: false)
        #expect(LazyContainerState.update([.init(state: state, visible: 0 ..< 500, length: 1000)]))
        #expect(state.inSight.isEmpty)
        // The same request again, before the views are there.
        #expect(!LazyContainerState.update([.init(state: state, visible: 0 ..< 500, length: 1000)]))
        #expect(state.inSight.isEmpty)
        var placed = LazyLines()
        placed.update(count: 20, spacing: 10, measured: measured(0 ..< 2).merging(measured(2 ..< 12, extent: 400)) { $1 })
        state.placed(lines: placed, childrenPerLine: perLine, isReversed: false)
        state.made = Array(0 ..< 12 * perLine)
        var updates = 0
        state.requestUpdate = { updates += 1 }
        #expect(!LazyContainerState.update([.init(state: state, visible: 0 ..< 500, length: 1000)]))
        #expect(state.inSight == Set(0 ..< 3 * perLine))
        #expect(updates == 1)
    }

    @Test
    func viewsInSightStaySoWhenOthersAreInserted() {
        let state = LazyContainerState(isVertical: true)
        state.listChanged(to: CountedList(number: 5), made: Array(0 ..< 5))
        state.placed(lines: lines(count: 5, measured: 0 ..< 5), childrenPerLine: 1, isReversed: false)
        _ = LazyContainerState.update([.init(state: state, visible: 0 ..< 500, length: 240)])
        #expect(state.inSight == Set(0 ..< 5))
        let old = ["a", "b", "c", "d", "e"]
        state.listChanged(to: CountedList(number: 6), ids: ["x"] + old, made: old)
        #expect(state.made == Array(1 ..< 6))
        #expect(state.inSight == Set(1 ..< 6))
        state.made = Array(0 ..< 6)
        state.listChanged(to: CountedList(number: 7), ids: ["x"] + old + ["y"], made: ["x"] + old)
        #expect(state.inSight == Set(1 ..< 6))
    }

    /// Six rows of which two are measured, 40 points high, and below them two rows.
    @Test(arguments: [false, true])
    func containerBelowWaitsForTheOneAbove(isAboveBeingRemoved: Bool) {
        let above = LazyContainerState(isVertical: true), below = LazyContainerState(isVertical: true)
        above.listChanged(to: CountedList(number: 6), made: [0, 1])
        above.placed(lines: lines(count: 6, measured: 0 ..< 2), childrenPerLine: 1, isReversed: false)
        below.listChanged(to: CountedList(number: 2), made: [0, 1])
        below.placed(lines: lines(count: 2, measured: 0 ..< 2), childrenPerLine: 1, isReversed: false)
        _ = LazyContainerState.update([
            .init(state: above, visible: 0 ..< 500, length: 290, isBeingRemoved: isAboveBeingRemoved),
            .init(state: below, visible: -290 ..< 210, length: 90),
        ])
        #expect(below.inSight == (isAboveBeingRemoved ? [0, 1] : []))
        guard !isAboveBeingRemoved else { return }
        // The other rows turn out 400 points high, which puts the container below out of sight.
        above.made = Array(0 ..< 6)
        var placed = LazyLines()
        placed.update(count: 6, spacing: 10, measured: measured(0 ..< 2).merging(measured(2 ..< 6, extent: 400)) { $1 })
        above.placed(lines: placed, childrenPerLine: 1, isReversed: false)
        _ = LazyContainerState.update([
            .init(state: above, visible: 0 ..< 500, length: 1730),
            .init(state: below, visible: -1730 ..< -1230, length: 90),
        ])
        #expect(above.inSight == [0, 1, 2])
        #expect(below.inSight.isEmpty)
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
