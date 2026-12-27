// Copyright (C) 2026 Darling contributors

public import OpenSwiftUICore

/// The last geometry of a scroll view and the value made from it.
final class ScrollGeometryTracker<Value: Equatable> {
    private(set) var geometry: ScrollGeometry?
    private var value: Value?

    /// The old and the new value if it changed. For the first geometry both are the new one.
    func change(to geometry: ScrollGeometry, transform: (ScrollGeometry) -> Value) -> (old: Value, new: Value)? {
        self.geometry = geometry
        let newValue = transform(geometry)
        guard newValue != value else { return nil }
        defer { value = newValue }
        return (value ?? newValue, newValue)
    }
}

#if os(macOS)
@available(OpenSwiftUI_v6_0, *)
private struct ScrollGeometryActionModifier<Value: Equatable>: ViewModifier {
    @State private var registry = ScrollAnchorRegistry()
    @State private var tracker = ScrollGeometryTracker<Value>()
    @Environment(\.scrollAnchorRegistry) private var enclosingRegistry
    let transform: (ScrollGeometry) -> Value
    let action: (Value, Value) -> Void

    init(transform: @escaping (ScrollGeometry) -> Value, action: @escaping (Value, Value) -> Void) {
        self.transform = transform
        self.action = action
    }

    func body(content: Content) -> some View {
        registry.parent = enclosingRegistry
        let update = { [tracker, transform, action] (geometry: ScrollGeometry) in
            guard let change = tracker.change(to: geometry, transform: transform) else { return }
            Update.enqueueAction(reason: nil) { action(change.old, change.new) }
        }
        registry.onGeometryChange = update
        // The new closure can give another value for the same geometry.
        if let geometry = tracker.geometry { update(geometry) }
        return content.environment(\.scrollAnchorRegistry, registry)
    }
}

extension View {
    /// Adds an action to perform when a value made from the geometry of a scroll view changes.
    ///
    /// The geometry changes whenever the scroll view scrolls. The action only runs when
    /// `transform` returns another value than before, and once at first, with that value
    /// as both the old and the new one.
    ///
    ///     ScrollView {
    ///         // ...
    ///     }
    ///     .onScrollGeometryChange(for: Bool.self) { geometry in
    ///         geometry.contentOffset.y > 0
    ///     } action: { _, isScrolled in
    ///         showsShadow = isScrolled
    ///     }
    ///
    /// Only the first scroll view in this hierarchy is followed.
    ///
    /// - Parameters:
    ///   - type: The type of the value.
    ///   - transform: Makes the value from a ``ScrollGeometry``.
    ///   - action: Runs with the old and the new value.
    @available(OpenSwiftUI_v6_0, *)
    nonisolated public func onScrollGeometryChange<T>(
        for type: T.Type,
        of transform: @escaping (ScrollGeometry) -> T,
        action: @escaping (_ oldValue: T, _ newValue: T) -> Void
    ) -> some View where T: Equatable {
        modifier(ScrollGeometryActionModifier(transform: transform, action: action))
    }
}
#endif
