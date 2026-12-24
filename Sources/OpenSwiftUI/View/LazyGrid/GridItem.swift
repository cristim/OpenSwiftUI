// Copyright (C) 2026 Lubos Dolezel

public import OpenCoreGraphicsShims
public import OpenSwiftUICore

/// A description of a row or a column in a lazy grid.
@available(OpenSwiftUI_v2_0, *)
public struct GridItem: Sendable {
    /// The size of a row or a column of a lazy grid, along the grid's cross axis.
    public enum Size: Sendable {
        /// A single item with the specified fixed size.
        case fixed(_ size: CGFloat)

        /// A single flexible item whose size lies between the minimum and the maximum.
        case flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity)

        /// Multiple items in the space of a single flexible item. As many items as fit the space are
        /// created, each at least as large as the minimum and at most as large as the maximum.
        case adaptive(minimum: CGFloat, maximum: CGFloat = .infinity)
    }

    /// The size of the item, which is the width of a column or the height of a row.
    public var size: GridItem.Size

    /// The spacing to the next item.
    public var spacing: CGFloat?

    /// The alignment to use when placing each view.
    public var alignment: Alignment?

    /// Creates a grid item with the specified size, spacing and alignment.
    public init(_ size: GridItem.Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {
        self.size = size
        self.spacing = spacing
        self.alignment = alignment
    }
}

@available(OpenSwiftUI_v7_0, *)
extension GridItem.Size: Equatable {
    public static func == (a: GridItem.Size, b: GridItem.Size) -> Bool {
        switch (a, b) {
        case let (.fixed(x), .fixed(y)):
            x == y
        case let (.flexible(minimum: x0, maximum: x1), .flexible(minimum: y0, maximum: y1)):
            x0 == y0 && x1 == y1
        case let (.adaptive(minimum: x0, maximum: x1), .adaptive(minimum: y0, maximum: y1)):
            x0 == y0 && x1 == y1
        default:
            false
        }
    }
}

@available(OpenSwiftUI_v7_0, *)
extension GridItem: Equatable {
    public static func == (a: GridItem, b: GridItem) -> Bool {
        a.size == b.size && a.spacing == b.spacing && a.alignment == b.alignment
    }
}
