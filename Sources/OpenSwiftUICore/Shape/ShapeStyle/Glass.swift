// Copyright (C) 2026 Darling contributors

public import Foundation

/// A variant of the Liquid Glass material, for ``View/glassEffect(_:in:)``.
///
/// See https://developer.apple.com/documentation/swiftui/glass
@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
public struct Glass: Equatable, Sendable {
    internal enum Variant: Equatable, Sendable {
        case regular
        case clear
        case identity
    }

    internal let variant: Variant
    internal let tintColor: Color?
    internal let isInteractive: Bool
    internal let isFlexible: Bool

    /// The regular variant of Liquid Glass.
    public static var regular: Glass { Glass(variant: .regular) }

    /// The clear, higher-transparency variant of Liquid Glass.
    public static var clear: Glass { Glass(variant: .clear) }

    /// The identity variant, representing no glass effect.
    public static var identity: Glass { Glass(variant: .identity) }

    private init(variant: Variant, tintColor: Color? = nil, isInteractive: Bool = false, isFlexible: Bool = false) {
        self.variant = variant
        self.tintColor = tintColor
        self.isInteractive = isInteractive
        self.isFlexible = isFlexible
    }

    /// Returns a copy of the glass configured with the given tint color.
    public func tint(_ color: Color?) -> Glass {
        Glass(variant: variant, tintColor: color, isInteractive: isInteractive, isFlexible: isFlexible)
    }

    /// Returns a copy of the glass configured to be interactive or non-interactive.
    public func interactive(_ isEnabled: Bool = true) -> Glass {
        Glass(variant: variant, tintColor: tintColor, isInteractive: isEnabled, isFlexible: isFlexible)
    }
}

// Apple does not document this, so it stays out of the public interface.
@_spi(Private)
@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
extension Glass {
    // GUESS: only the name and type are known, from an app that imports it. It is taken to be an option
    // like `interactive(_:)`, and like that one and the tint it is stored and not drawn.
    public func flexible(_ isEnabled: Bool) -> Glass {
        Glass(variant: variant, tintColor: tintColor, isInteractive: isInteractive, isFlexible: isEnabled)
    }
}

@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
internal struct GlassShapeStyle: ShapeStyle, Equatable {
    let glass: Glass

    internal var material: Material? {
        switch glass.variant {
        case .regular:
            return .regular
        case .clear:
            return .ultraThin
        case .identity:
            return nil
        }
    }

    func _apply(to shape: inout _ShapeStyle_Shape) {
        if let material {
            material._apply(to: &shape)
        } else {
            Color.clear._apply(to: &shape)
        }
    }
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
    /// The glass is simplified: `.regular` uses ``Material/regular``, `.clear` uses ``Material/ultraThin``,
    /// and `.identity` renders transparently with no glass backdrop. Tint and interactivity are stored on
    /// ``Glass`` but are not visually rendered yet. What is behind the view shows through without blur or
    /// refraction, and the view in front of it gets no highlights.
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
        background(GlassShapeStyle(glass: glass), in: shape)
    }
}
