// Copyright (C) 2026 Lubos Dolezel

public import OpenCoreGraphicsShims
public import OpenSwiftUICore

/// A container view that arranges its child views in a grid that grows vertically, creating items only as needed.
///
/// The grid has one column per entry of `columns` (an adaptive entry makes as many columns as fit); the
/// child views fill the columns row by row.
@available(OpenSwiftUI_v2_0, *)
public struct LazyVGrid<Content: View>: View {
    private let columns: [GridItem]
    private let alignment: HorizontalAlignment
    private let spacing: CGFloat?
    private let content: Content

    /// Creates a grid that grows vertically.
    ///
    /// - Parameters:
    ///   - columns: The columns of the grid.
    ///   - alignment: The guide for aligning the subviews in this grid. This guide has the same vertical
    ///     screen coordinate for every subview.
    ///   - spacing: The vertical distance between each row. If `nil`, a default spacing is used.
    ///   - pinnedViews: Views to pin to the bounds of a parent scroll view.
    ///   - content: The content of the grid.
    public init(
        columns: [GridItem],
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = .init(),
        @ViewBuilder content: () -> Content
    ) {
        self.columns = columns
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    @MainActor
    public var body: some View {
        LazyLinesView<NoStack, Content>(
            isVertical: true,
            tracks: columns,
            alignment: Alignment(horizontal: alignment, vertical: .center),
            spacing: spacing,
            content: content
        )
    }
}

@available(*, unavailable)
extension LazyVGrid: Sendable {}

/// A container view that arranges its child views in a grid that grows horizontally, creating items only as needed.
///
/// The grid has one row per entry of `rows`; the child views fill the rows column by column.
@available(OpenSwiftUI_v2_0, *)
public struct LazyHGrid<Content: View>: View {
    private let rows: [GridItem]
    private let alignment: VerticalAlignment
    private let spacing: CGFloat?
    private let content: Content

    /// Creates a grid that grows horizontally.
    ///
    /// - Parameters:
    ///   - rows: The rows of the grid.
    ///   - alignment: The guide for aligning the subviews in this grid. This guide has the same horizontal
    ///     screen coordinate for every subview.
    ///   - spacing: The horizontal distance between each column. If `nil`, a default spacing is used.
    ///   - pinnedViews: Views to pin to the bounds of a parent scroll view.
    ///   - content: The content of the grid.
    public init(
        rows: [GridItem],
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = .init(),
        @ViewBuilder content: () -> Content
    ) {
        self.rows = rows
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    @MainActor
    public var body: some View {
        LazyLinesView<NoStack, Content>(
            isVertical: false,
            tracks: rows,
            alignment: Alignment(horizontal: .center, vertical: alignment),
            spacing: spacing,
            content: content
        )
    }
}

@available(*, unavailable)
extension LazyHGrid: Sendable {}
