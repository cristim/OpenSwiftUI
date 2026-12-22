//
//  ButtonStyle.swift
//  OpenSwiftUI
//
//  Audited for 3.5.2
//  Status: Complete

public protocol ButtonStyle {
    associatedtype Body: View
    
    @ViewBuilder
    func makeBody(configuration: Configuration) -> Self.Body
    
    typealias Configuration = ButtonStyleConfiguration
}

extension View {
    nonisolated public func buttonStyle<S>(_ style: S) -> some View where S: ButtonStyle {
        self
    }

    @ViewBuilder
    nonisolated public func buttonStyle<S>(_ style: S) -> some View where S: PrimitiveButtonStyle {
        if #available(OpenSwiftUI_v3_0, *), style is BorderedButtonStyle || isAccessoryBarStyle(style) {
            environment(\.borderedButtonProminence, false)
                .environment(\.usesLinkButtonStyle, false)
        } else if #available(OpenSwiftUI_v3_0, *), style is BorderedProminentButtonStyle {
            environment(\.borderedButtonProminence, true)
                .environment(\.usesLinkButtonStyle, false)
        } else if style is LinkButtonStyle {
            environment(\.usesLinkButtonStyle, true)
        } else {
            self
        }
    }
}

private func isAccessoryBarStyle<S>(_ style: S) -> Bool {
    #if os(macOS)
    if #available(OpenSwiftUI_v5_0, *) {
        return style is AccessoryBarButtonStyle
    }
    #endif
    return false
}
