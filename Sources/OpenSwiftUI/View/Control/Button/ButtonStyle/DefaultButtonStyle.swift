// Copyright (C) 2026 Darling contributors

@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

/// The default button style.
///
/// It makes a button look as it does without a style, whatever style a view around it sets. You can also use
/// ``PrimitiveButtonStyle/automatic`` to construct this style.
@available(OpenSwiftUI_v1_0, *)
public struct DefaultButtonStyle: PrimitiveButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        // OpenSwiftUI's `Button` still draws its bare label without a style, also on macOS, where that should be bordered.
        Button(configuration)
            .transformEnvironment(\.self) { environment in
                environment.buttonStyles = environment.groupedButtonMetrics == nil ? [] : [BorderedButtonStyle()]
            }
    }
}

@available(*, unavailable)
extension DefaultButtonStyle: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension PrimitiveButtonStyle where Self == DefaultButtonStyle {
    /// The default button style, which depends on where the button is.
    @_alwaysEmitIntoClient
    public static var automatic: DefaultButtonStyle { .init() }
}
