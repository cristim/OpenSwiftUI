// Copyright (C) 2026 Darling contributors

public import Foundation

/// A variant of the Liquid Glass material, for ``View/glassEffect(_:in:)``.
///
/// See https://developer.apple.com/documentation/swiftui/glass
@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
public struct Glass: Equatable, Sendable {
    /// The regular variant, the only one there is so far.
    public static var regular: Glass { Glass() }

    private init() {}
}

/// The shape of a glass effect that is given none: a capsule.
///
/// See https://developer.apple.com/documentation/swiftui/defaultglasseffectshape
@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
public struct DefaultGlassEffectShape: Shape {
    public init() {}

    nonisolated public func path(in rect: CGRect) -> Path {
        Capsule().path(in: rect)
    }
}

@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
extension View {
    /// Puts a shape made of glass behind this view, as large as the bounds of the view.
    ///
    ///     Text("Hello, World!")
    ///         .padding()
    ///         .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12))
    ///
    /// The glass is simplified: it is the regular ``Material``, a translucent color. What is behind it shows through
    /// without blur or refraction, and the view in front of it gets no highlights.
    ///
    /// - Parameters:
    ///   - glass: The variant of the glass.
    ///   - shape: The shape of the glass.
    ///
    /// See https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)
    nonisolated public func glassEffect(
        _ glass: Glass = .regular,
        in shape: some Shape = DefaultGlassEffectShape()
    ) -> some View {
        background(Material.regular, in: shape)
    }
}
