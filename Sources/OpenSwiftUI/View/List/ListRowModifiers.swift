// Copyright (C) 2026 Lubos Dolezel

import Foundation
public import OpenSwiftUICore

// MARK: - listRowInsets

@available(OpenSwiftUI_v1_0, *)
@usableFromInline
struct ListRowInsetsTraitKey: _ViewTraitKey {
    @inlinable
    static var defaultValue: EdgeInsets? { nil }

    @usableFromInline
    typealias Value = EdgeInsets?
}

@available(*, unavailable)
extension ListRowInsetsTraitKey: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Sets the space around this view in a list row; nil uses the list's own.
    @inlinable
    nonisolated public func listRowInsets(_ insets: EdgeInsets?) -> some View {
        _trait(ListRowInsetsTraitKey.self, insets)
    }
}

// MARK: - listRowBackground

@available(OpenSwiftUI_v1_0, *)
@usableFromInline
struct ListRowBackgroundTraitKey: _ViewTraitKey {
    @inlinable
    static var defaultValue: AnyView? { nil }

    @usableFromInline
    typealias Value = AnyView?
}

@available(*, unavailable)
extension ListRowBackgroundTraitKey: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Places `view` behind this view's list row; nil uses the list's own background.
    @inlinable
    nonisolated public func listRowBackground<V>(_ view: V?) -> some View where V: View {
        _trait(ListRowBackgroundTraitKey.self, view.map { AnyView($0) })
    }
}

// MARK: - listRowSeparator

struct ListRowSeparatorTraitKey: _ViewTraitKey {
    struct Value: Equatable {
        var top: Visibility = .automatic
        var bottom: Visibility = .automatic
    }

    static var defaultValue: Value { Value() }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Shows or hides the separators at the given edges of this view's list row.
    ///
    /// They run between the `listRowSeparatorLeading` and `listRowSeparatorTrailing` guides.
    nonisolated public func listRowSeparator(
        _ visibility: Visibility,
        edges: VerticalEdge.Set = .all
    ) -> some View {
        transformTrait(ListRowSeparatorTraitKey.self) { value in
            if edges.contains(VerticalEdge.Set.top) { value.top = visibility }
            if edges.contains(VerticalEdge.Set.bottom) { value.bottom = visibility }
        }
    }
}

/// Draws a row's separators inside its top and bottom edge. The first subview is the row.
@available(OpenSwiftUI_v4_0, *)
struct ListRowSeparatorLayout: Layout {
    // GUESS
    static let thickness: CGFloat = 1

    var edges: [VerticalEdge]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let row = subviews[0]
        let rowProposal = ProposedViewSize(bounds.size)
        row.place(at: bounds.origin, proposal: rowProposal)
        let dimensions = row.dimensions(in: rowProposal)
        let leading = dimensions[HorizontalAlignment.listRowSeparatorLeading]
        let width = max(0, dimensions[HorizontalAlignment.listRowSeparatorTrailing] - leading)
        for (separator, edge) in zip(subviews.dropFirst(), edges) {
            separator.place(
                at: CGPoint(
                    x: bounds.minX + leading,
                    y: edge == .top ? bounds.minY : bounds.maxY - Self.thickness
                ),
                proposal: ProposedViewSize(width: width, height: Self.thickness)
            )
        }
    }
}
