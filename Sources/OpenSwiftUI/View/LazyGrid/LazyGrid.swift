// Copyright (C) 2026 Lubos Dolezel

public import OpenCoreGraphicsShims
public import OpenSwiftUICore

/// A container view that arranges its child views in a grid that grows vertically, creating items only as needed.
///
/// The grid has one column per entry of `columns` (an adaptive entry makes as many columns as fit); the
/// child views fill the columns row by row.
@available(OpenSwiftUI_v2_0, *)
public struct LazyVGrid<Content: View>: View {
    private let columns: [GridItem]
    private let alignment: HorizontalAlignment
    private let spacing: CGFloat?
    private let content: Content

    /// Creates a grid that grows vertically.
    ///
    /// - Parameters:
    ///   - columns: The columns of the grid.
    ///   - alignment: The guide for aligning the subviews in this grid. This guide has the same vertical
    ///     screen coordinate for every subview.
    ///   - spacing: The vertical distance between each row. If `nil`, a default spacing is used.
    ///   - pinnedViews: Views to pin to the bounds of a parent scroll view.
    ///   - content: The content of the grid.
    public init(
        columns: [GridItem],
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = .init(),
        @ViewBuilder content: () -> Content
    ) {
        self.columns = columns
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    @MainActor
    public var body: some View {
        // Layout.callAsFunction is emitted into its client, and its opaque result cannot be linked to from here.
        _VariadicView.Tree(_LayoutRoot(LazyGridLayout(
            isVertical: true,
            tracks: columns,
            crossAlignment: Alignment(horizontal: alignment, vertical: .center),
            mainSpacing: spacing
        ))) { content }
    }
}

@available(*, unavailable)
extension LazyVGrid: Sendable {}

/// A container view that arranges its child views in a grid that grows horizontally, creating items only as needed.
///
/// The grid has one row per entry of `rows`; the child views fill the rows column by column.
@available(OpenSwiftUI_v2_0, *)
public struct LazyHGrid<Content: View>: View {
    private let rows: [GridItem]
    private let alignment: VerticalAlignment
    private let spacing: CGFloat?
    private let content: Content

    /// Creates a grid that grows horizontally.
    ///
    /// - Parameters:
    ///   - rows: The rows of the grid.
    ///   - alignment: The guide for aligning the subviews in this grid. This guide has the same horizontal
    ///     screen coordinate for every subview.
    ///   - spacing: The horizontal distance between each column. If `nil`, a default spacing is used.
    ///   - pinnedViews: Views to pin to the bounds of a parent scroll view.
    ///   - content: The content of the grid.
    public init(
        rows: [GridItem],
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = .init(),
        @ViewBuilder content: () -> Content
    ) {
        self.rows = rows
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    @MainActor
    public var body: some View {
        _VariadicView.Tree(_LayoutRoot(LazyGridLayout(
            isVertical: false,
            tracks: rows,
            crossAlignment: Alignment(horizontal: .center, vertical: alignment),
            mainSpacing: spacing
        ))) { content }
    }
}

@available(*, unavailable)
extension LazyHGrid: Sendable {}

/// The geometry shared by the two lazy grids.
///
/// A grid has "tracks" across its cross axis (the columns of a vertical grid), described by `GridItem`s, and
/// fills them with the subviews in order, starting a new line along the main axis after the last track.
@available(OpenSwiftUI_v2_0, *)
private struct LazyGridLayout: Layout {
    /// The default distance between lines and between tracks when none is given.
    static let defaultSpacing: CGFloat = 8

    let isVertical: Bool
    let tracks: [GridItem]
    let crossAlignment: Alignment
    let mainSpacing: CGFloat?

    /// One resolved track: its offset and extent across the cross axis, and the alignment of its cells.
    struct Track {
        var offset: CGFloat
        var extent: CGFloat
        var alignment: Alignment
    }

    private func crossLength(_ size: ProposedViewSize) -> CGFloat? {
        isVertical ? size.width : size.height
    }

    /// Resolves the tracks inside `available` points along the cross axis. An adaptive item is expanded to as
    /// many tracks as fit in the share of the space it receives.
    func resolveTracks(available: CGFloat) -> [Track] {
        guard !tracks.isEmpty else { return [] }
        let gaps = tracks.map { $0.spacing ?? Self.defaultSpacing }
        var minimums = [CGFloat](), maximums = [CGFloat]()
        for item in tracks {
            switch item.size {
            case let .fixed(length):
                minimums.append(max(0, length)); maximums.append(max(0, length))
            case let .flexible(minimum: low, maximum: high):
                minimums.append(max(0, low)); maximums.append(max(max(0, low), high))
            case let .adaptive(minimum: low, maximum: _):
                // The maximum limits one cell of the item, not the item: it takes what it is given and splits it into cells.
                minimums.append(max(0, low)); maximums.append(.infinity)
            }
        }
        // Water-fill the space left over after the minimums and the gaps between the items.
        var extents = minimums
        let totalGaps = gaps.dropLast().reduce(0, +)
        var remaining = available - totalGaps - extents.reduce(0, +)
        var growable = (0 ..< tracks.count).filter { extents[$0] < maximums[$0] }
        while remaining > 0.001, !growable.isEmpty {
            let share = remaining / CGFloat(growable.count)
            var used: CGFloat = 0
            for index in growable {
                let grow = min(share, maximums[index] - extents[index])
                extents[index] += grow
                used += grow
            }
            remaining -= used
            growable.removeAll { extents[$0] >= maximums[$0] }
            if used <= 0.001 { break }
        }
        var result = [Track]()
        var offset: CGFloat = 0
        for (index, item) in tracks.enumerated() {
            let alignment = item.alignment ?? crossAlignment
            if case let .adaptive(minimum: low, maximum: high) = item.size {
                let gap = gaps[index]
                let width = extents[index]
                let count = max(1, Int(((width + gap) / (max(low, 0.001) + gap)).rounded(.down)))
                let each = min(high, (width - gap * CGFloat(count - 1)) / CGFloat(count))
                for part in 0 ..< count {
                    result.append(Track(offset: offset, extent: each, alignment: alignment))
                    offset += each
                    if part < count - 1 { offset += gap }
                }
            } else {
                result.append(Track(offset: offset, extent: extents[index], alignment: alignment))
                offset += extents[index]
            }
            if index < tracks.count - 1 { offset += gaps[index] }
        }
        return result
    }

    /// The extent across the cross axis when nothing limits it: each track takes the largest ideal size of its cells.
    private func idealCrossExtent(subviews: Subviews) -> CGFloat {
        let count = max(1, tracks.count)
        var longest = [CGFloat](repeating: 0, count: count)
        for (index, subview) in subviews.enumerated() {
            let ideal = subview.sizeThatFits(.unspecified)
            let length = isVertical ? ideal.width : ideal.height
            longest[index % count] = max(longest[index % count], length)
        }
        var total: CGFloat = 0
        for (index, item) in tracks.enumerated() {
            switch item.size {
            case let .fixed(length): total += length
            case let .flexible(minimum: low, maximum: high): total += min(max(longest[index], low), high)
            case let .adaptive(minimum: low, maximum: high): total += min(max(longest[index], low), high)
            }
            if index < tracks.count - 1 { total += item.spacing ?? Self.defaultSpacing }
        }
        return total
    }

    struct Line {
        var range: Range<Int>
        var extent: CGFloat
    }

    /// Splits the subviews into lines of one subview per track and measures each line along the main axis.
    private func lines(subviews: Subviews, resolved: [Track]) -> [Line] {
        let perLine = max(1, resolved.count)
        var result = [Line]()
        var start = 0
        while start < subviews.count {
            let end = min(subviews.count, start + perLine)
            var extent: CGFloat = 0
            for index in start ..< end {
                let track = resolved[index - start]
                let proposal = isVertical
                    ? ProposedViewSize(width: track.extent, height: nil)
                    : ProposedViewSize(width: nil, height: track.extent)
                let size = subviews[index].sizeThatFits(proposal)
                extent = max(extent, isVertical ? size.height : size.width)
            }
            result.append(Line(range: start ..< end, extent: extent))
            start = end
        }
        return result
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let cross = crossLength(proposal) ?? idealCrossExtent(subviews: subviews)
        let resolved = resolveTracks(available: cross)
        let lines = lines(subviews: subviews, resolved: resolved)
        let gap = mainSpacing ?? Self.defaultSpacing
        let main = lines.reduce(0) { $0 + $1.extent } + gap * CGFloat(max(0, lines.count - 1))
        let usedCross = resolved.last.map { $0.offset + $0.extent } ?? 0
        let crossExtent = crossLength(proposal) == nil ? usedCross : max(usedCross, min(cross, usedCross))
        return isVertical ? CGSize(width: crossExtent, height: main) : CGSize(width: main, height: crossExtent)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cross = isVertical ? bounds.width : bounds.height
        let resolved = resolveTracks(available: cross)
        let lines = lines(subviews: subviews, resolved: resolved)
        let gap = mainSpacing ?? Self.defaultSpacing
        var mainOffset: CGFloat = 0
        for line in lines {
            for index in line.range {
                let track = resolved[index - line.range.lowerBound]
                let cellOrigin = isVertical
                    ? CGPoint(x: bounds.minX + track.offset, y: bounds.minY + mainOffset)
                    : CGPoint(x: bounds.minX + mainOffset, y: bounds.minY + track.offset)
                let cellSize = isVertical
                    ? CGSize(width: track.extent, height: line.extent)
                    : CGSize(width: line.extent, height: track.extent)
                let anchor = UnitPoint(
                    x: track.alignment.horizontal == .leading ? 0 : (track.alignment.horizontal == .trailing ? 1 : 0.5),
                    y: track.alignment.vertical == .top ? 0 : (track.alignment.vertical == .bottom ? 1 : 0.5)
                )
                subviews[index].place(
                    at: CGPoint(x: cellOrigin.x + cellSize.width * anchor.x, y: cellOrigin.y + cellSize.height * anchor.y),
                    anchor: anchor,
                    proposal: isVertical
                        ? ProposedViewSize(width: track.extent, height: nil)
                        : ProposedViewSize(width: nil, height: track.extent)
                )
            }
            mainOffset += line.extent + gap
        }
    }
}
