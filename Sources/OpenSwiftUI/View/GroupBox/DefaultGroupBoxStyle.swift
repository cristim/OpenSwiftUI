//
//  DefaultGroupBoxStyle.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 8BD69E28E99EC8876BD2292361C4AA8C (SwiftUI)

public import OpenSwiftUICore

// MARK: - GroupBoxStyle + DefaultGroupBoxStyle

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension GroupBoxStyle where Self == DefaultGroupBoxStyle {
    /// The default style for a group box.
    @_alwaysEmitIntoClient
    @MainActor
    @preconcurrency
    public static var automatic: DefaultGroupBoxStyle { .init() }
}

// MARK: - DefaultGroupBoxStyle

/// The platform's default group box style.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct DefaultGroupBoxStyle: GroupBoxStyle {
    public init() {
        _openSwiftUIEmptyStub()
    }

    public func makeBody(configuration: Configuration) -> some View {
        GroupBox {
            configuration.content.groupBoxStyle(self)
        } label: {
            configuration.label
        }
        #if os(macOS)
        .groupBoxStyle(MacIdiomGroupBoxStyle())
        #else
        .groupBoxStyle(PhoneIdiomGroupBoxStyle())
        #endif
    }
}

@available(*, unavailable)
extension DefaultGroupBoxStyle: Sendable {}
