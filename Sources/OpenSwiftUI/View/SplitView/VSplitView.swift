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
        _VariadicView.Tree(SplitRoot()) { content }
    }
}

@available(*, unavailable)
extension VSplitView: Sendable {}

@available(OpenSwiftUI_v1_0, *)
private struct SplitRoot: _VariadicView.UnaryViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        SplitPanes(children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct SplitPanes: View {
    /// The heights of the last drag, by pane. Panes keep these proportions when the space changes.
    @State private var weights: [AnyHashable: CGFloat] = [:]
    @State private var tracker = SplitTracker()
    let children: _VariadicView.Children

    nonisolated init(children: _VariadicView.Children) {
        self.children = children
    }

    var body: some View {
        let ids = children.map(\.id)
        // A pane that was added after the drag gets the average height.
        let average = weights.isEmpty ? 1 : weights.values.reduce(0, +) / CGFloat(weights.count)
        let layout = SplitLayout(weights: ids.map { weights[$0] ?? average }, tracker: tracker)
        _VariadicView.Tree(_LayoutRoot(layout)) {
            ForEach(children) { child in
                child
                if child.id != ids.last {
                    SplitDivider().gesture(drag(below: child.id, ids: ids))
                }
            }
        }
    }

    // The divider moves under the pointer, so the distance is measured in global coordinates.
    private func drag(below id: AnyHashable, ids: [AnyHashable]) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { value in
                // A cancelled drag never ends, so another start location means another drag.
                if tracker.drag?.location != value.startLocation {
                    tracker.drag = SplitDrag(location: value.startLocation, panes: tracker.panes)
                }
                // A click keeps the weights; a drag back to its start must still restore the heights.
                if value.translation.height != 0 {
                    tracker.drag?.moved = true
                }
                guard let drag = tracker.drag, drag.moved,
                      let index = ids.firstIndex(of: id), drag.panes.count == ids.count
                else { return }
                let heights = drag.panes.movingDivider(below: index, by: value.translation.height)
                weights = Dictionary(zip(ids, heights), uniquingKeysWith: { first, _ in first })
            }
            .onEnded { _ in tracker.drag = nil }
    }
}

/// What the layout tells the drag gesture. Nothing is drawn from it.
private final class SplitTracker {
    var panes: [SplitPane] = []
    var drag: SplitDrag?
}

/// The panes as they were when a drag started.
private struct SplitDrag {
    let location: CGPoint
    let panes: [SplitPane]
    var moved = false
}

@available(OpenSwiftUI_v1_0, *)
private struct SplitDivider: View {
    var body: some View {
        // The stack makes the divider horizontal whatever contains the split view.
        VStack(spacing: 0) { Divider() }
            // The thickness is a guess: enough to grab a line of one point.
            .frame(height: 7)
            .contentShape(Rectangle())
            .background { ResizeCursor() }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ResizeCursor: NSViewRepresentable {
    func makeNSView(context: Context) -> CursorView { CursorView() }
    func updateNSView(_ view: CursorView, context: Context) {}

    final class CursorView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .resizeUpDown)
        }
    }
}

struct SplitPane: Equatable {
    var minimum: CGFloat
    var maximum: CGFloat
    var height: CGFloat = 0

    func clamp(_ height: CGFloat) -> CGFloat {
        max(minimum, min(height, maximum))
    }
}

extension [SplitPane] {
    /// Shares `available` in proportion to `weights`, within the limits of each pane.
    func sharing(_ available: CGFloat, weights: [CGFloat]) -> [CGFloat] {
        guard available.isFinite else { return map(\.maximum) }
        var heights = map(\.minimum)
        var open = Array<Int>(indices)
        while !open.isEmpty {
            let isOpen = Set(open)
            let fixed = indices.reduce(0) { isOpen.contains($1) ? $0 : $0 + heights[$1] }
            let space = Swift.max(0, available - fixed)
            let total = open.reduce(0) { $0 + weights[$1] }
            func share(_ index: Int) -> CGFloat {
                total > 0 ? space * weights[index] / total : space / CGFloat(open.count)
            }
            let shares = open.map { (index: $0, wanted: share($0), given: self[$0].clamp(share($0))) }
            shares.forEach { heights[$0.index] = $0.given }
            // Settle the panes at the limit that costs the others most, then share again.
            let excess = shares.reduce(0) { $0 + $1.given - $1.wanted }
            let settled = shares.filter { excess > 0 ? $0.given > $0.wanted : $0.given < $0.wanted }
            if settled.isEmpty { break }
            open.removeAll { index in settled.contains { $0.index == index } }
        }
        return heights
    }

    /// The heights after a drag, which changes only the two panes next to the divider.
    func movingDivider(below index: Int, by distance: CGFloat) -> [CGFloat] {
        var heights = map(\.height)
        guard indices.contains(index + 1) else { return heights }
        let sum = heights[index] + heights[index + 1]
        let lower = self[index + 1].clamp(sum - self[index].clamp(heights[index] + distance))
        let upper = self[index].clamp(sum - lower)
        // With limits that cannot both hold, the divider stays.
        guard abs(upper + lower - sum) < 0.01 else { return heights }
        heights[index] = upper
        heights[index + 1] = lower
        return heights
    }
}

/// Lays out panes and the dividers between them: pane, divider, pane and so on.
@available(OpenSwiftUI_v1_0, *)
private struct SplitLayout: Layout {
    let weights: [CGFloat]
    let tracker: SplitTracker

    private func panes(_ subviews: Subviews, width: CGFloat?) -> [SplitPane] {
        stride(from: 0, to: subviews.count, by: 2).map {
            let minimum = subviews[$0].sizeThatFits(.init(width: width, height: 0)).height
            let maximum = subviews[$0].sizeThatFits(.init(width: width, height: .infinity)).height
            return SplitPane(minimum: minimum, maximum: max(minimum, maximum))
        }
    }

    private func dividerHeights(_ subviews: Subviews, width: CGFloat?) -> [CGFloat] {
        stride(from: 1, to: subviews.count, by: 2).map {
            subviews[$0].sizeThatFits(.init(width: width, height: nil)).height
        }
    }

    private func heights(_ panes: [SplitPane], in available: CGFloat) -> [CGFloat] {
        let weights = weights.count == panes.count ? weights : panes.map { _ in 1 }
        return panes.sharing(available, weights: weights)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let dividers = dividerHeights(subviews, width: proposal.width).reduce(0, +)
        let heights: [CGFloat?] = if let height = proposal.height {
            self.heights(panes(subviews, width: proposal.width), in: height - dividers)
        } else {
            stride(from: 0, to: subviews.count, by: 2).map { _ in nil }
        }
        let sizes = heights.enumerated().map {
            subviews[$0.offset * 2].sizeThatFits(.init(width: proposal.width, height: $0.element))
        }
        return CGSize(
            width: sizes.map(\.width).max() ?? 0,
            height: sizes.map(\.height).reduce(dividers, +)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let dividers = dividerHeights(subviews, width: bounds.width)
        var panes = panes(subviews, width: bounds.width)
        for (index, height) in heights(panes, in: bounds.height - dividers.reduce(0, +)).enumerated() {
            panes[index].height = height
        }
        tracker.panes = panes
        var y = bounds.minY
        for (index, subview) in subviews.enumerated() {
            let height = index.isMultiple(of: 2) ? panes[index / 2].height : dividers[index / 2]
            subview.place(
                at: CGPoint(x: bounds.midX, y: y),
                anchor: .top,
                proposal: .init(width: bounds.width, height: height)
            )
            y += height
        }
    }
}
#endif
