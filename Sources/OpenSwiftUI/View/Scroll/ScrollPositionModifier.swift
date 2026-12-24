// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Associates a position with the first scroll view in this view. Setting the position scrolls; when the user
    /// scrolls, the position says so and has the ID of the visible view nearest to `anchor`, or of the top-most
    /// one without an anchor.
    nonisolated public func scrollPosition(_ position: Binding<ScrollPosition>, anchor: UnitPoint? = nil) -> some View {
        modifier(ScrollPositionModifier(position: position, anchor: anchor))
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Sets the part of the content that the scroll views in this view show at first and keep showing when sizes
    /// change, until something scrolls away from it. Content smaller than the scroll view is aligned to it.
    nonisolated public func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View {
        environment(\.defaultScrollAnchor, anchor)
    }
}

private struct DefaultScrollAnchorKey: EnvironmentKey {
    static var defaultValue: UnitPoint? { nil }
}

extension EnvironmentValues {
    var defaultScrollAnchor: UnitPoint? {
        get { self[DefaultScrollAnchorKey.self] }
        set { self[DefaultScrollAnchorKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v6_0, *)
private struct ScrollPositionModifier: ViewModifier {
    @Binding var position: ScrollPosition
    var anchor: UnitPoint?
    @State private var tracker = Tracker()
    @Environment(\.scrollAnchorRegistry) private var enclosingRegistry
    @Environment(\.layoutDirection) private var layoutDirection
    private var graph = ContainingViewGraph()

    nonisolated init(position: Binding<ScrollPosition>, anchor: UnitPoint?) {
        self._position = position
        self.anchor = anchor
    }

    func body(content: Content) -> some View {
        let tracker = self.tracker
        let registry = tracker.registry
        registry.parent = enclosingRegistry
        registry.readerGraph = graph.value
        let binding = $position
        registry.userDidScroll = { [unowned tracker, anchor, layoutDirection] viewport in
            var new = binding.wrappedValue
            new.setByUser(viewID: tracker.registry.viewID(
                ofType: new.idType, nearest: anchor, in: viewport, layoutDirection: layoutDirection
            ))
            tracker.applied = new
            if binding.wrappedValue != new {
                binding.wrappedValue = new
            }
        }
        if tracker.applied != position {
            tracker.applied = position
            position.apply(to: registry, anchor: anchor, layoutDirection: layoutDirection)
        }
        return content.environment(\.scrollAnchorRegistry, registry)
    }

    private final class Tracker {
        let registry = ScrollAnchorRegistry()
        var applied: ScrollPosition?
    }
}
#endif
