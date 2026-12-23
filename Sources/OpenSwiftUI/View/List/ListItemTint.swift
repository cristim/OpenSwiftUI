// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// A tint for the content of a list item.
///
/// The value is recorded on the row and applied by `List` on macOS.
@available(OpenSwiftUI_v2_0, *)
public struct ListItemTint: Sendable {
    package enum Storage: Equatable, Sendable {
        case fixed(Color)
        case preferred(Color)
        case monochrome
    }

    package let storage: Storage

    /// A tint that keeps the given color.
    public static func fixed(_ tint: Color) -> ListItemTint {
        ListItemTint(storage: .fixed(tint))
    }

    /// A tint that the system may replace with a color the user chose.
    public static func preferred(_ tint: Color) -> ListItemTint {
        ListItemTint(storage: .preferred(tint))
    }

    /// The standard grayscale tint.
    public static let monochrome = ListItemTint(storage: .monochrome)
}

/// The view trait that holds a list item's tint.
@available(OpenSwiftUI_v2_0, *)
public struct ListItemTintTraitKey: _ViewTraitKey {
    public static var defaultValue: ListItemTint? { nil }
}

@available(*, unavailable)
extension ListItemTintTraitKey: Sendable {}

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Sets the tint of the list item that this view is in.
    nonisolated public func listItemTint(_ tint: ListItemTint?) -> some View {
        _trait(ListItemTintTraitKey.self, tint)
    }

    /// Sets a fixed tint color for the list item that this view is in.
    nonisolated public func listItemTint(_ tint: Color?) -> some View {
        listItemTint(tint.map(ListItemTint.fixed))
    }
}
