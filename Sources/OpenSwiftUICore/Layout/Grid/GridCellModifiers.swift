// Copyright (C) 2026 Lubos Dolezel

// Apps build these values themselves, so the types are frozen.
// GUESS: each holds only its argument.

/// Places the modified view at an anchor inside its grid cell.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct _GridAnchorModifier: ViewModifier {
    @usableFromInline
    var anchor: UnitPoint

    @inlinable
    nonisolated public init(anchor: UnitPoint) {
        self.anchor = anchor
    }

    nonisolated public func body(content: Content) -> some View {
        content.layoutValue(key: GridCellAnchor.self, value: anchor)
    }
}

@available(*, unavailable)
extension _GridAnchorModifier: Sendable {}

/// Keeps the modified view from asking its grid for more than its ideal size along some axes.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct _GridUnsizedAxesModifier: ViewModifier {
    @usableFromInline
    var axes: Axis.Set

    @inlinable
    nonisolated public init(axes: Axis.Set) {
        self.axes = axes
    }

    nonisolated public func body(content: Content) -> some View {
        content.layoutValue(key: GridCellUnsizedAxes.self, value: axes)
    }
}

@available(*, unavailable)
extension _GridUnsizedAxesModifier: Sendable {}

/// Aligns the column of the modified view horizontally.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct _GridAlignmentModifier: ViewModifier {
    @usableFromInline
    var guide: HorizontalAlignment

    @inlinable
    nonisolated public init(guide: HorizontalAlignment) {
        self.guide = guide
    }

    nonisolated public func body(content: Content) -> some View {
        content.layoutValue(key: GridColumnAlignment.self, value: guide)
    }
}

@available(*, unavailable)
extension _GridAlignmentModifier: Sendable {}

/// Makes the modified view span several columns of its grid.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct _GridCellSizeModifier: ViewModifier {
    @usableFromInline
    var columns: Int

    @inlinable
    nonisolated public init(columns: Int) {
        self.columns = columns
    }

    nonisolated public func body(content: Content) -> some View {
        content.layoutValue(key: GridCellColumns.self, value: max(1, columns))
    }
}

@available(*, unavailable)
extension _GridCellSizeModifier: Sendable {}
