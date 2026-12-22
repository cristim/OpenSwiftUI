//
//  AccessoryBarButtonStyle.swift
//  OpenSwiftUI

public import OpenSwiftUICore

@available(OpenSwiftUI_v5_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension PrimitiveButtonStyle where Self == AccessoryBarButtonStyle {
    /// A button style for buttons in an accessory toolbar that narrow the focus of an operation.
    @MainActor @preconcurrency
    public static var accessoryBar: AccessoryBarButtonStyle { .init() }
}

/// A button style that you use for actions in an accessory toolbar.
///
/// It is drawn as the bordered style.
@available(OpenSwiftUI_v5_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct AccessoryBarButtonStyle: PrimitiveButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        BorderedButtonSurface(label: configuration.label, role: configuration.role, action: configuration.trigger, prominent: false)
    }
}

@available(*, unavailable)
extension AccessoryBarButtonStyle: Sendable {}
