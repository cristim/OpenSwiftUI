// Copyright (C) 2026 Lubos Dolezel

#if canImport(Darwin)
public import CoreGraphics
#else
public import Foundation
#endif
import OpenAttributeGraphShims

/// A container that places views in rows and shared columns.
@available(OpenSwiftUI_v4_0, *)
@frozen
public nonisolated struct Grid<Content>: View, UnaryView, PrimitiveView where Content: View {
    @usableFromInline
    var _tree: _VariadicView.Tree<GridLayout, Content>

    nonisolated public init(
        alignment: Alignment = .center,
        horizontalSpacing: CGFloat? = nil,
        verticalSpacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        _tree = .init(GridLayout(alignment: alignment, horizontalSpacing: horizontalSpacing, verticalSpacing: verticalSpacing),
                      content: content)
    }

    nonisolated public static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        _VariadicView.Tree.makeDebuggableView(view: view[\._tree], inputs: inputs)
    }
}

/// A group whose children occupy successive cells in a grid row.
@available(OpenSwiftUI_v4_0, *)
@frozen
public nonisolated struct GridRow<Content>: View, MultiView, PrimitiveView where Content: View {
    @usableFromInline
    var alignment: VerticalAlignment?

    @usableFromInline
    var content: Content

    nonisolated public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }

    nonisolated public static func _makeViewList(view: _GraphValue<Self>, inputs: _ViewListInputs) -> _ViewListOutputs {
        var inputs = inputs
        inputs.addTraitKey(GridRowTrait.self)
        inputs.traits = Attribute(RowTraits(
            row: view.value.identifier,
            alignment: view[\.alignment].value,
            traits: OptionalAttribute(inputs.traits)
        ))
        return Content.makeDebuggableViewList(view: view[\.content], inputs: inputs)
    }

    nonisolated public static func _viewListCount(inputs: _ViewListCountInputs) -> Int? {
        Content._viewListCount(inputs: inputs)
    }

    private struct RowTraits: Rule {
        var row: AnyAttribute
        @Attribute var alignment: VerticalAlignment?
        @OptionalAttribute var traits: ViewTraitCollection?

        var value: ViewTraitCollection {
            var traits = traits ?? .init()
            traits[GridRowTrait.self] = .init(id: row, alignment: alignment)
            return traits
        }
    }
}

@available(*, unavailable)
extension Grid: Sendable {}

@available(*, unavailable)
extension GridRow: Sendable {}

@available(OpenSwiftUI_v4_0, *)
struct GridRowTrait: _ViewTraitKey {
    struct Row {
        var id: AnyAttribute
        var alignment: VerticalAlignment?
    }

    static var defaultValue: Row? { nil }
}

@available(OpenSwiftUI_v4_0, *)
struct GridCellColumns: LayoutValueKey {
    static let defaultValue = 1
}

@available(OpenSwiftUI_v4_0, *)
struct GridCellAnchor: LayoutValueKey {
    static var defaultValue: UnitPoint? { nil }
}

@available(OpenSwiftUI_v4_0, *)
struct GridCellUnsizedAxes: LayoutValueKey {
    static var defaultValue: Axis.Set { [] }
}

@available(OpenSwiftUI_v4_0, *)
struct GridColumnAlignment: LayoutValueKey {
    static var defaultValue: HorizontalAlignment? { nil }
}

/// Sets the horizontal alignment of the grid column that the modified cell is in.
///
/// Apps built for macOS create this value themselves from an inlined
/// `gridColumnAlignment(_:)`, so its stored properties are those of SwiftUI's public module interface.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct _GridAlignmentModifier: ViewModifier {
    @usableFromInline
    internal var alignment: AlignmentKey

    @inlinable
    internal init(alignment: AlignmentKey) {
        self.alignment = alignment
    }

    nonisolated public func body(content: Content) -> some View {
        content.layoutValue(key: GridColumnAlignment.self, value: HorizontalAlignment(alignment.id))
    }
}

@available(*, unavailable)
extension _GridAlignmentModifier: Sendable {}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Makes a cell span multiple columns.
    nonisolated public func gridCellColumns(_ count: Int) -> some View {
        layoutValue(key: GridCellColumns.self, value: max(1, count))
    }

    /// Aligns the cell to the same anchor within its allotted rectangle.
    nonisolated public func gridCellAnchor(_ anchor: UnitPoint) -> some View {
        layoutValue(key: GridCellAnchor.self, value: anchor)
    }

    /// Keeps the cell from making its grid grow along the given axes.
    nonisolated public func gridCellUnsizedAxes(_ axes: Axis.Set) -> some View {
        layoutValue(key: GridCellUnsizedAxes.self, value: axes)
    }

    /// Overrides the horizontal alignment of the cell's column.
    @inlinable
    nonisolated public func gridColumnAlignment(_ guide: HorizontalAlignment) -> some View {
        modifier(_GridAlignmentModifier(alignment: guide.key))
    }
}
