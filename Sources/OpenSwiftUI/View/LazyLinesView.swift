// Copyright (C) 2026 Lubos Dolezel

import OpenCoreGraphicsShims
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

/// The orientation that dividers and spacers in a lazy container follow.
protocol LazyLinesOrientation {
    static var stackOrientation: Axis? { get }
}

enum VerticalStack: LazyLinesOrientation {
    static var stackOrientation: Axis? { .vertical }
}

enum HorizontalStack: LazyLinesOrientation {
    static var stackOrientation: Axis? { .horizontal }
}

enum NoStack: LazyLinesOrientation {
    static var stackOrientation: Axis? { nil }
}

/// The lazy grids and stacks: lines of children along the main axis, made as they become visible.
@available(OpenSwiftUI_v2_0, *)
struct LazyLinesView<Orientation: LazyLinesOrientation, Content: View>: View {
    private let isVertical: Bool
    private let tracks: [GridItem]?
    private let alignment: Alignment
    private let spacing: CGFloat?
    private let content: Content
    @State private var state: LazyContainerState
    @State private var revision = 0
    #if os(macOS)
    @Environment(\.enclosingScrollViewport) private var viewport
    private var graph = ContainingViewGraph()
    #endif

    /// - Parameter tracks: The columns or rows of a grid, `nil` for a stack.
    init(isVertical: Bool, tracks: [GridItem]?, alignment: Alignment, spacing: CGFloat?, content: Content) {
        self.isVertical = isVertical
        self.tracks = tracks
        self.alignment = alignment
        self.spacing = spacing
        self.content = content
        _state = State(initialValue: LazyContainerState(isVertical: isVertical))
    }

    private var makesAll: Bool {
        #if os(macOS)
        // A sheet opened from scrolled content inherits the environment, but is not in that scroll view.
        guard let scrolled = viewport.value?.anchorGraph else { return true }
        return scrolled !== graph.value
        #else
        return true
        #endif
    }

    var body: some View {
        let revision = $revision
        state.requestUpdate = {
            var transaction = Transaction()
            transaction.disableAnimations()
            withTransaction(transaction) { revision.wrappedValue += 1 }
        }
        return _VariadicView.Tree(_LayoutRoot(LazyLinesLayout<Orientation>(
            isVertical: isVertical,
            tracks: tracks,
            alignment: alignment,
            spacing: spacing,
            state: state,
            revision: self.revision,
            makesAll: makesAll
        ))) { content }
    }
}

/// The layout of the lazy grids and stacks.
///
/// A grid has "tracks" across its cross axis (the columns of a vertical grid), described by `GridItem`s, and
/// fills them with the children in order, starting a new line along the main axis after the last track.
/// A stack has one track.
@available(OpenSwiftUI_v2_0, *)
private struct LazyLinesLayout<Orientation: LazyLinesOrientation>: LazyLayout {
    /// The distance between tracks when none is given.
    static var defaultSpacing: CGFloat { 8 }

    let isVertical: Bool
    let tracks: [GridItem]?
    let alignment: Alignment
    let spacing: CGFloat?
    let state: LazyContainerState
    let revision: Int
    let makesAll: Bool

    /// Which children the subviews are. It is taken together with the subviews, so that it always fits them.
    struct Cache {
        var indices: [Int]?
        var childCount: Int
    }

    static var layoutProperties: LayoutProperties {
        var properties = LayoutProperties()
        properties.stackOrientation = Orientation.stackOrientation
        return properties
    }

    static func _makeLayoutView(
        root: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: (_Graph, _ViewInputs) -> _ViewListOutputs
    ) -> _ViewOutputs {
        makeLazyLayoutView(root: root, inputs: inputs, body: body)
    }

    func makeCache(subviews: Subviews) -> Cache {
        Cache(indices: state.made, childCount: state.childCount)
    }

    // MARK: - Tracks

    /// One resolved track: its offset and extent across the cross axis, and the alignment of its cells.
    struct Track {
        var offset: CGFloat
        var extent: CGFloat
        var alignment: Alignment
    }

    /// Resolves the tracks inside `available` points along the cross axis. An adaptive item is expanded to as
    /// many tracks as fit in the share of the space it receives.
    private func resolve(_ tracks: [GridItem], available: CGFloat) -> [Track] {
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
            let alignment = item.alignment ?? self.alignment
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

    /// The extent across the cross axis when nothing limits it: each track takes the ideal size of its cell in the first line.
    private func idealCrossExtent(of tracks: [GridItem], subviews: Subviews, cache: Cache) -> CGFloat {
        var ideal = [CGFloat](repeating: 0, count: tracks.count)
        for (position, subview) in subviews.enumerated() where index(of: position, in: cache) < tracks.count {
            ideal[index(of: position, in: cache)] = crossLength(subview.sizeThatFits(.unspecified))
        }
        var total: CGFloat = 0
        for (index, item) in tracks.enumerated() {
            switch item.size {
            case let .fixed(length): total += length
            case let .flexible(minimum: low, maximum: high), let .adaptive(minimum: low, maximum: high):
                total += min(max(ideal[index], low), high)
            }
            if index < tracks.count - 1 { total += item.spacing ?? Self.defaultSpacing }
        }
        return total
    }

    // MARK: - Lines

    private func crossLength(_ size: ProposedViewSize) -> CGFloat? {
        isVertical ? size.width : size.height
    }

    private func crossLength(_ size: CGSize) -> CGFloat {
        isVertical ? size.width : size.height
    }

    private func proposal(for track: Track) -> ProposedViewSize {
        isVertical ? ProposedViewSize(width: track.extent, height: nil) : ProposedViewSize(width: nil, height: track.extent)
    }

    private func resolvedTracks(cross: CGFloat?, subviews: Subviews, cache: Cache) -> [Track] {
        guard let tracks else {
            let extent = cross ?? subviews.first.map { crossLength($0.sizeThatFits(.unspecified)) } ?? 0
            return [Track(offset: 0, extent: extent, alignment: alignment)]
        }
        return resolve(tracks, available: cross ?? idealCrossExtent(of: tracks, subviews: subviews, cache: cache))
    }

    /// The lines as last placed, with what the existing children measure in `resolved`.
    private func measuredLines(in resolved: [Track], subviews: Subviews, cache: Cache) -> LazyLines {
        let perLine = max(1, resolved.count)
        let count = (cache.childCount + perLine - 1) / perLine
        var lines = state.childrenPerLine == perLine ? state.lines : LazyLines()
        var measured: [Int: LazyLines.Measurement] = [:]
        var position = 0
        while position < subviews.count {
            let line = index(of: position, in: cache) / perLine
            var extent: CGFloat = 0
            var end = position
            while end < subviews.count, index(of: end, in: cache) / perLine == line {
                let size = subviews[end].sizeThatFits(proposal(for: resolved[index(of: end, in: cache) % perLine]))
                extent = max(extent, isVertical ? size.height : size.width)
                end += 1
            }
            // A line without all of its children may still grow.
            if end - position == min(perLine, cache.childCount - line * perLine) {
                measured[line] = .init(extent: extent, gap: gap(before: position ..< end, perLine: perLine, subviews: subviews, cache: cache))
            }
            position = end
        }
        lines.update(count: count, spacing: spacing, measured: measured)
        return lines
    }

    private func index(of position: Int, in cache: Cache) -> Int {
        cache.indices?[position] ?? position
    }

    /// The largest distance that children of a line prefer from their neighbours in the line before, if that one exists.
    private func gap(before line: Range<Int>, perLine: Int, subviews: Subviews, cache: Cache) -> CGFloat? {
        let previous = line.lowerBound - perLine
        guard spacing == nil, previous >= 0,
              index(of: previous, in: cache) == index(of: line.lowerBound, in: cache) - perLine else { return nil }
        return line.map { position in
            subviews[position - perLine].spacing.distance(to: subviews[position].spacing, along: isVertical ? .vertical : .horizontal)
        }.max()
    }

    // MARK: - Layout

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard cache.childCount > 0 || tracks != nil else { return .zero }
        let resolved = resolvedTracks(cross: crossLength(proposal), subviews: subviews, cache: cache)
        guard !resolved.isEmpty else { return .zero }
        let main = measuredLines(in: resolved, subviews: subviews, cache: cache).totalExtent
        let cross = resolved.last.map { $0.offset + $0.extent } ?? 0
        return isVertical ? CGSize(width: cross, height: main) : CGSize(width: main, height: cross)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let resolved = resolvedTracks(cross: isVertical ? bounds.width : bounds.height, subviews: subviews, cache: cache)
        guard !resolved.isEmpty else { return }
        let lines = measuredLines(in: resolved, subviews: subviews, cache: cache)
        state.placed(
            lines: lines,
            childrenPerLine: resolved.count,
            isReversed: !isVertical && subviews.layoutDirection == .rightToLeft
        )
        let stackGuide = tracks == nil ? guidePosition(in: resolved[0].extent, subviews: subviews) : nil
        for (position, subview) in subviews.enumerated() {
            let index = index(of: position, in: cache)
            let line = index / resolved.count, track = resolved[index % resolved.count]
            let start = lines.start(of: line)
            var cell = isVertical
                ? CGRect(x: bounds.minX + track.offset, y: bounds.minY + start, width: track.extent, height: lines.extent(of: line))
                : CGRect(x: bounds.minX + start, y: bounds.minY + track.offset, width: lines.extent(of: line), height: track.extent)
            if let stackGuide {
                let dimensions = subview.dimensions(in: self.proposal(for: track))
                if isVertical {
                    cell.origin.x += stackGuide - dimensions[alignment.horizontal]
                } else {
                    cell.origin.y += stackGuide - dimensions[alignment.vertical]
                }
                subview.place(at: cell.origin, proposal: self.proposal(for: track))
                continue
            }
            let anchor = UnitPoint(
                x: track.alignment.horizontal == .leading ? 0 : (track.alignment.horizontal == .trailing ? 1 : 0.5),
                y: track.alignment.vertical == .top ? 0 : (track.alignment.vertical == .bottom ? 1 : 0.5)
            )
            subview.place(
                at: CGPoint(x: cell.minX + cell.width * anchor.x, y: cell.minY + cell.height * anchor.y),
                anchor: anchor,
                proposal: self.proposal(for: track)
            )
        }
    }

    /// Where across a stack the alignment guides of its children meet.
    private func guidePosition(in extent: CGFloat, subviews: Subviews) -> CGFloat {
        switch (isVertical, alignment.horizontal, alignment.vertical) {
        case (true, .leading, _), (false, _, .top): return 0
        case (true, .center, _), (false, _, .center): return extent / 2
        case (true, .trailing, _), (false, _, .bottom): return extent
        default: break
        }
        // Other guides, such as text baselines, have no place in the stack: the children together are centered.
        var before: CGFloat = 0, after: CGFloat = 0
        for subview in subviews {
            let dimensions = subview.dimensions(in: proposal(for: Track(offset: 0, extent: extent, alignment: alignment)))
            let guide = isVertical ? dimensions[alignment.horizontal] : dimensions[alignment.vertical]
            before = max(before, guide)
            after = max(after, (isVertical ? dimensions.width : dimensions.height) - guide)
        }
        return (extent - before - after) / 2 + before
    }

    // The default implementations would place the children at sizes that are only asked about. A lazy container has no
    // guides of its children: these change as it scrolls.
    func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache
    ) -> CGFloat? { nil }

    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache
    ) -> CGFloat? { nil }
}
