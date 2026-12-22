// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension PrimitiveButtonStyle where Self == LinkButtonStyle {
    /// A button style that displays a link.
    @_alwaysEmitIntoClient
    public static var link: LinkButtonStyle { .init() }
}

/// A button style that displays a link.
@available(OpenSwiftUI_v1_0, *)
public struct LinkButtonStyle: PrimitiveButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        LinkButtonSurface(label: configuration.label, action: configuration.trigger)
    }
}

@available(*, unavailable)
extension LinkButtonStyle: Sendable {}

private struct LinkButtonStyleKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    var usesLinkButtonStyle: Bool {
        get { self[LinkButtonStyleKey.self] }
        set { self[LinkButtonStyleKey.self] = newValue }
    }
}

struct LinkButtonSurface<Label: View>: View {
    let label: Label
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .foregroundColor(.accentColor)
            .opacity(isEnabled ? 1 : 0.5)
            .onTapGesture {
                if isEnabled { action() }
            }
            .accessibilityAddTraits(.isLink)
    }
}
