// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// The count a list row draws at its trailing edge; zero draws nothing.
struct BadgeTraitKey: _ViewTraitKey {
    static var defaultValue: Int { 0 }
}

@available(*, unavailable)
extension BadgeTraitKey: Sendable {}

@available(iOS 15.0, macOS 12.0, *)
@available(watchOS, unavailable)
@available(tvOS, unavailable)
extension View {
    /// Shows a count at the trailing edge of this view's list row. Zero shows nothing.
    nonisolated public func badge(_ count: Int) -> some View {
        modifier(_TraitWritingModifier<BadgeTraitKey>(value: count))
    }
}
