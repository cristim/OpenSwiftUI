// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// Arranges its children from top to bottom, with dividers that the user can drag to resize them.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct VSplitView<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    @MainActor
    public var body: some View {
        _VariadicView.Tree(SplitRoot(axis: .vertical)) { content }
    }
}

@available(*, unavailable)
extension VSplitView: Sendable {}

@available(OpenSwiftUI_v1_0, *)
struct SplitRoot: _VariadicView.UnaryViewRoot {
    /// The direction the panes follow each other in.
    let axis: Axis

    func body(children: _VariadicView.Children) -> some View {
        SplitPanes(axis: axis, children: children)
    }
}

private struct PaneKey: Hashable {
    let id: AnyHashable
    let occurrence: Int
}

@available(OpenSwiftUI_v1_0, *)
private struct SplitPanes: View {
    /// The lengths of the last drag, by pane. Panes keep these proportions when the space changes.
    @State private var weights: [PaneKey: CGFloat] = [:]
    @State private var tracker = SplitTracker()
    @GestureState private var drag: SplitDrag?
    @Environment(\.layoutDirection) private var layoutDirection
    let axis: Axis
    let children: _VariadicView.Children

    nonisolated init(axis: Axis, children: _VariadicView.Children) {
        self.axis = axis
        self.children = children
    }

    var body: some View {
        var counts: [AnyHashable: Int] = [:]
        let items: [(key: PaneKey, child: _VariadicView.Children.Element)] = children.map { child in
            let occurrence = counts[child.id, default: 0]
            counts[child.id] = occurrence + 1
            return (PaneKey(id: child.id, occurrence: occurrence), child)
        }
        let keys = items.map(\.key)
        // A pane that was added after the drag gets the average length of active panes.
        let activeWeights = keys.compactMap { weights[$0] }
        let average = activeWeights.isEmpty ? 1 : activeWeights.reduce(0, +) / CGFloat(activeWeights.count)
        let layout = SplitLayout(axis: axis, weights: keys.map { weights[$0] ?? average }, tracker: tracker)
        // Not `layout { }`: the opaque result type of callAsFunction lives in SwiftUICore, and Darling links this file
        // into SwiftUI, where ld64 cannot refer to it relatively.
        _VariadicView.Tree(_LayoutRoot(layout)) {
            ForEach(Array(items.enumerated()), id: \.element.key) { offset, item in
                item.child
                if offset + 1 < items.count {
                    SplitDivider(axis: axis).gesture(drag(after: offset, keys: keys))
                }
            }
        }
    }

    // The divider moves under the pointer, so the distance is measured in global coordinates.
    private func drag(after index: Int, keys: [PaneKey]) -> some Gesture {
        // A layout is mirrored for a right-to-left language, the coordinates of a gesture are not.
        let sign: CGFloat = axis == .horizontal && layoutDirection == .rightToLeft ? -1 : 1
        return DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($drag) { value, state, _ in
                if state == nil {
                    state = SplitDrag(panes: tracker.panes, keys: keys)
                }
                if value.translation[axis] != 0 {
                    state?.moved = true
                }
            }
            .onChanged { value in
                // A click keeps the weights; a drag back to its start must still restore the lengths.
                guard let drag, drag.moved || value.translation[axis] != 0,
                      drag.keys == keys, drag.panes.count == keys.count
                else { return }
                let lengths = drag.panes.movingDivider(after: index, by: sign * value.translation[axis])
                weights = Dictionary(zip(keys, lengths), uniquingKeysWith: { first, _ in first })
            }
    }
}

/// What the layout tells the drag gesture. Nothing is drawn from it.
private final class SplitTracker {
    var panes: [SplitPane] = []
}

/// The panes as they were when a drag started.
private struct SplitDrag {
    let panes: [SplitPane]
    let keys: [PaneKey]
    var moved = false
}

@available(OpenSwiftUI_v1_0, *)
private struct SplitDivider: View {
    let axis: Axis

    var body: some View {
        // The stack directs the divider whatever contains the split view.
        // The thickness is a guess: enough to grab a line of one point.
        if axis == .vertical {
            area(VStack(spacing: 0) { Divider() }.frame(height: 7))
        } else {
            area(HStack(spacing: 0) { Divider() }.frame(width: 7))
        }
    }

    private func area(_ divider: some View) -> some View {
        divider
            .contentShape(Rectangle())
            .background { CursorArea(cursor: axis == .vertical ? .resizeUpDown : .resizeLeftRight) }
    }
}

struct SplitPane: Equatable {
    var minimum: CGFloat
    var maximum: CGFloat
    var length: CGFloat = 0

    func clamp(_ length: CGFloat) -> CGFloat {
        max(minimum, min(length, maximum))
    }
}

extension [SplitPane] {
    /// Shares `available` in proportion to `weights`, within the limits of each pane.
    func sharing(_ available: CGFloat, weights: [CGFloat]) -> [CGFloat] {
        guard available.isFinite else { return map(\.maximum) }
        var lengths = map(\.minimum)
        var open = Array<Int>(indices)
        while !open.isEmpty {
            let isOpen = Set(open)
            let fixed = indices.reduce(0) { isOpen.contains($1) ? $0 : $0 + lengths[$1] }
            let space = Swift.max(0, available - fixed)
            let total = open.reduce(0) { $0 + weights[$1] }
            func share(_ index: Int) -> CGFloat {
                total > 0 ? space * weights[index] / total : space / CGFloat(open.count)
            }
            let shares = open.map { (index: $0, wanted: share($0), given: self[$0].clamp(share($0))) }
            shares.forEach { lengths[$0.index] = $0.given }
            // Settle the panes at the limit that costs the others most, then share again.
            let excess = shares.reduce(0) { $0 + $1.given - $1.wanted }
            let settled = shares.filter { excess > 0 ? $0.given > $0.wanted : $0.given < $0.wanted }
            if settled.isEmpty { break }
            open.removeAll { index in settled.contains { $0.index == index } }
        }
        return lengths
    }

    /// The lengths after a drag, which changes only the two panes next to the divider.
    func movingDivider(after index: Int, by distance: CGFloat) -> [CGFloat] {
        var lengths = map(\.length)
        guard indices.contains(index + 1) else { return lengths }
        let sum = lengths[index] + lengths[index + 1]
        let lower = self[index + 1].clamp(sum - self[index].clamp(lengths[index] + distance))
        let upper = self[index].clamp(sum - lower)
        // With limits that cannot both hold, the divider stays.
        guard abs(upper + lower - sum) < 0.01 else { return lengths }
        lengths[index] = upper
        lengths[index + 1] = lower
        return lengths
    }
}

/// Lays out panes and the dividers between them: pane, divider, pane and so on.
@available(OpenSwiftUI_v1_0, *)
private struct SplitLayout: Layout {
    let axis: Axis
    let weights: [CGFloat]
    let tracker: SplitTracker

    private func panes(_ subviews: Subviews, breadth: CGFloat?) -> [SplitPane] {
        stride(from: 0, to: subviews.count, by: 2).map {
            let minimum = subviews[$0].sizeThatFits(.init(0, in: axis, by: breadth))[axis]
            let maximum = subviews[$0].sizeThatFits(.init(.infinity, in: axis, by: breadth))[axis]
            return SplitPane(minimum: minimum, maximum: max(minimum, maximum))
        }
    }

    private func dividerLengths(_ subviews: Subviews, breadth: CGFloat?) -> [CGFloat] {
        stride(from: 1, to: subviews.count, by: 2).map {
            subviews[$0].sizeThatFits(.init(nil, in: axis, by: breadth))[axis]
        }
    }

    private func lengths(_ panes: [SplitPane], in available: CGFloat) -> [CGFloat] {
        let weights = weights.count == panes.count ? weights : panes.map { _ in 1 }
        return panes.sharing(available, weights: weights)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let breadth = proposal[axis.otherAxis]
        let dividers = dividerLengths(subviews, breadth: breadth).reduce(0, +)
        let lengths: [CGFloat?] = if let length = proposal[axis] {
            self.lengths(panes(subviews, breadth: breadth), in: length - dividers)
        } else {
            stride(from: 0, to: subviews.count, by: 2).map { _ in nil }
        }
        let sizes = lengths.enumerated().map {
            subviews[$0.offset * 2].sizeThatFits(.init($0.element, in: axis, by: breadth))
        }
        return CGSize(
            sizes.map { $0[axis] }.reduce(dividers, +),
            in: axis,
            by: sizes.map { $0[axis.otherAxis] }.max() ?? 0
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let breadth = bounds.size[axis.otherAxis]
        let dividers = dividerLengths(subviews, breadth: breadth)
        var panes = panes(subviews, breadth: breadth)
        for (index, length) in lengths(panes, in: bounds.size[axis] - dividers.reduce(0, +)).enumerated() {
            panes[index].length = length
        }
        tracker.panes = panes
        var position = bounds.origin[axis]
        for (index, subview) in subviews.enumerated() {
            let length = index.isMultiple(of: 2) ? panes[index / 2].length : dividers[index / 2]
            subview.place(
                at: CGPoint(position, in: axis, by: axis == .vertical ? bounds.midX : bounds.midY),
                anchor: axis == .vertical ? .top : .leading,
                proposal: .init(length, in: axis, by: breadth)
            )
            position += length
        }
    }
}
#endif
