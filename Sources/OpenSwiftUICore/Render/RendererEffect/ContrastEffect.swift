// Copyright (C) 2026 Lubos Dolezel

public import Foundation

// MARK: - _ContrastEffect

/// An effect that changes the contrast of a view's colors.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _ContrastEffect: RendererEffect, Equatable {
    public var amount: Double

    @inlinable
    public init(amount: Double) {
        self.amount = amount
    }

    public var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    package var descriptionAttributes: [(name: String, value: String)] {
        [("amount", amount.description)]
    }

    package func effectValue(size: CGSize) -> DisplayList.Effect {
        .filter(.contrast(amount))
    }

    nonisolated public static func == (a: _ContrastEffect, b: _ContrastEffect) -> Bool {
        a.amount == b.amount
    }
}

// MARK: - _ColorInvertEffect

/// An effect that inverts a view's colors.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _ColorInvertEffect: RendererEffect, Equatable {
    @inlinable
    public init() {}

    package func effectValue(size: CGSize) -> DisplayList.Effect {
        .filter(.colorInvert)
    }

    nonisolated public static func == (a: _ColorInvertEffect, b: _ColorInvertEffect) -> Bool {
        true
    }
}

// MARK: - View + contrast and colorInvert

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Applies a contrast effect; 1 leaves the view as it is.
    @inlinable
    nonisolated public func contrast(_ amount: Double) -> some View {
        modifier(_ContrastEffect(amount: amount))
    }

    /// Inverts the colors of this view.
    @inlinable
    nonisolated public func colorInvert() -> some View {
        modifier(_ColorInvertEffect())
    }
}
