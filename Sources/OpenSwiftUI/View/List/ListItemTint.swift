//
//  ListItemTint.swift
//  OpenSwiftUI

public import OpenSwiftUICore

/// The tint effect applied to a list item.
@available(OpenSwiftUI_v2_0, *)
public struct ListItemTint: Sendable {
    package enum Effect: Equatable, Sendable {
        case fixed(Color)
        case preferred(Color)
        case monochrome
    }

    package var effect: Effect

    package init(effect: Effect) {
        self.effect = effect
    }

    /// Creates a tint effect that ignores the system tint preference.
    public static func fixed(_ tint: Color) -> ListItemTint {
        ListItemTint(effect: .fixed(tint))
    }

    /// Creates a tint effect that prefers the given color when allowed.
    public static func preferred(_ tint: Color) -> ListItemTint {
        ListItemTint(effect: .preferred(tint))
    }

    /// A monochrome tint effect for list items.
    public static let monochrome: ListItemTint = ListItemTint(effect: .monochrome)
}

@available(OpenSwiftUI_v2_0, *)
@usableFromInline
internal struct ListItemTintTraitKey: _ViewTraitKey {
    @inlinable
    internal static var defaultValue: ListItemTint? {
        nil
    }

    @usableFromInline
    internal typealias Value = ListItemTint?
}

@available(*, unavailable)
extension ListItemTintTraitKey: Sendable {}

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Sets the tint effect associated with this content in a list.
    @inlinable
    nonisolated public func listItemTint(_ tint: ListItemTint?) -> some View {
        _trait(ListItemTintTraitKey.self, tint)
    }

    /// Sets a fixed tint color associated with this content in a list.
    @inlinable
    nonisolated public func listItemTint(_ tint: Color?) -> some View {
        listItemTint(tint.map { .fixed($0) })
    }
}
