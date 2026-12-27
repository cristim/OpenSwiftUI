// Copyright (C) 2026 Darling contributors

#if os(macOS)
import Foundation
public import OpenSwiftUICore

@available(OpenSwiftUI_v6_0, *)
private struct ScrollPositionModifier: ViewModifier {
    @State private var registry = ScrollAnchorRegistry()
    @State private var applied = MutableBox<ScrollPosition?>(nil)
    @Environment(\.scrollAnchorRegistry) private var enclosingRegistry
    private var graph = ContainingViewGraph()
    @Binding var position: ScrollPosition

    init(position: Binding<ScrollPosition>) {
        _position = position
    }

    func body(content: Content) -> some View {
        registry.parent = enclosingRegistry
        registry.readerGraph = graph.value
        // Setting the same offset again after the user has scrolled is a change.
        registry.onUserScroll = { [$position] in
            if $position.wrappedValue.storage != .user {
                $position.wrappedValue.storage = .user
            }
        }
        if applied.value != position {
            applied.value = position
            if case let .y(y) = position.storage {
                registry.scroll(toContentOffset: CGPoint(x: 0, y: y))
            }
        }
        return content.environment(\.scrollAnchorRegistry, registry)
    }
}

extension View {
    /// Associates a binding to a scroll position with the first scroll view in this hierarchy.
    ///
    /// The scroll view scrolls when the position is set. When the user scrolls, the position
    /// is updated to no longer have an offset. Animations are not applied.
    ///
    /// - Parameters:
    ///   - position: The position of the scroll view.
    ///   - anchor: The alignment of a view that the position identifies. Positions do not
    ///     identify views yet, so it has no effect.
    @available(OpenSwiftUI_v6_0, *)
    nonisolated public func scrollPosition(
        _ position: Binding<ScrollPosition>,
        anchor: UnitPoint? = nil
    ) -> some View {
        modifier(ScrollPositionModifier(position: position))
    }
}
#endif
