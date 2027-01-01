// Copyright (C) 2026 Lubos Dolezel

package import OpenCoreGraphicsShims

/// What a lazy container has made and measured. It is only used under the update lock.
package final class LazyContainerState {
    /// Makes the container update its children.
    package var requestUpdate: (() -> Void)?
    /// The indices of the children that exist, or `nil` if all do.
    package internal(set) var made: [Int]?
    /// The children in sight; the others are away. None is before the container has been seen.
    package private(set) var inSight: Set<Int> = []
    package private(set) var childCount = 0
    /// Where the lines are, as last placed.
    package private(set) var lines = LazyLines()
    /// The number of children in a line.
    package private(set) var childrenPerLine = 1
    /// Whether the first line is at the end, as in a horizontal container that runs from right to left.
    private var isReversed = false
    private var list: (any ViewList)?
    private var wanted: Set<Int> = []
    /// What was asked for last, so that children which the list does not have are not asked for again and again.
    private var lastRequest: Set<Int> = []

    /// Whether the lines are below each other.
    package let isVertical: Bool

    package init(isVertical: Bool) {
        self.isVertical = isVertical
    }

    /// The first two children tell the size of the container before anything is known about the visible area.
    var childrenToMake: Set<Int> {
        wanted.union(0 ..< min(2, childCount))
    }

    func listChanged(to list: any ViewList, made: [Int]?) {
        self.list = list
        self.made = made
        childCount = list.count
        // A list can change in the very update that was to make the requested children, so these are still wanted.
        lastRequest = lastRequest.filter { $0 < childCount }
        wanted = lastRequest.union(made ?? [])
    }

    /// Takes over a list whose views have the identities `ids`. `old` are those of the views made before, in the order of
    /// `made`. Views stay made, and in sight, when others come before them.
    func listChanged<ID: Hashable>(to list: any ViewList, ids: [ID], made old: [ID]) {
        let seen = Set(zip(made ?? [], old).filter { inSight.contains($0.0) }.map(\.1))
        let kept = Set(old)
        let indices = ids.indices.filter { kept.contains(ids[$0]) }
        inSight = Set(indices.filter { seen.contains(ids[$0]) })
        listChanged(to: list, made: indices)
    }

    package func placed(lines: LazyLines, childrenPerLine: Int, isReversed: Bool) {
        self.lines = lines
        self.childrenPerLine = childrenPerLine
        self.isReversed = isReversed
    }

    /// Asks for the children of the visible lines. `visible` is relative to the container, `length` is its extent.
    /// Returns whether any of them do not exist yet.
    func update(visible: Range<CGFloat>, length: CGFloat) -> Bool {
        guard made != nil else { return false }
        let visible = isReversed ? length - visible.upperBound ..< length - visible.lowerBound : visible
        let window = children(ofLines: lines.window(visible: visible))
        // The first line tells the ideal size across.
        let needed = window.union(children(ofLines: 0 ..< 1))
        let isMissing = request(needed)
        // Lines not made yet have estimated places, by which views that are never visible would be in sight. The layout
        // that follows their making measures them, and comes here again.
        guard needed.isSubset(of: made ?? []) else { return isMissing }
        let previous = inSight
        // A container that is out of sight as a whole leaves its children as they were, as on macOS.
        let seen = lines.linesInSight(visible)
        if !seen.isEmpty { inSight = children(ofLines: seen) }
        // Going away and coming back changes no size, so it must not ask for another layout.
        if inSight != previous { requestUpdate?() }
        return isMissing
    }

    /// Asks for the line of the child that `id` identifies. Returns whether there is one that does not exist yet.
    func request<ID: Hashable>(childWithID id: ID) -> Bool {
        guard made != nil, let list else { return false }
        let index = list.viewIDs.map { ids in ids.firstIndex { $0.containsID(id) } } ?? list.firstOffset(forID: id, style: .init())
        guard let index, index < childCount else { return false }
        let line = index / childrenPerLine
        let children = children(ofLines: line ..< line + 1)
        // It may have been asked for already.
        return request(children) || !children.subtracting(made ?? []).isEmpty
    }

    private func children(ofLines lines: Range<Int>) -> Set<Int> {
        let start = min(childCount, lines.lowerBound * childrenPerLine)
        return Set(start ..< max(start, min(childCount, lines.upperBound * childrenPerLine)))
    }

    private func request(_ children: Set<Int>) -> Bool {
        guard children != lastRequest, !children.subtracting(made ?? []).isEmpty else { return false }
        lastRequest = children
        wanted.formUnion(children)
        requestUpdate?()
        return true
    }
}
