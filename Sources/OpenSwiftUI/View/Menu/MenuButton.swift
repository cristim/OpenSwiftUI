//
//  MenuButton.swift
//  OpenSwiftUI
//
//  Status: WIP
//
//  The deprecated name for a Menu. Guess: it looks and behaves as one, menu styles included.
//  MenuButtonStyle is left out.

#if os(macOS)
public import OpenSwiftUICore

/// The older name of `Menu`: a label that opens a menu of `content` on a click.
@available(OpenSwiftUI_v2_0, *)
@available(macOS, deprecated: 100000.0, message: "Use `Menu` instead.")
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct MenuButton<Label, Content>: View where Label: View, Content: View {
    private let label: Label
    private let content: Content

    nonisolated public init(label: Label, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    public var body: some View {
        Menu {
            content
        } label: {
            label
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
@available(macOS, deprecated: 100000.0, message: "Use `Menu` instead.")
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension MenuButton where Label == Text {
    /// Takes the label from a localization key.
    nonisolated public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(label: Text(titleKey), content: content)
    }

    /// Takes the label from a string.
    @_disfavoredOverload
    nonisolated public init<S>(_ title: S, @ViewBuilder content: () -> Content) where S: StringProtocol {
        self.init(label: Text(title), content: content)
    }
}

@available(*, unavailable)
extension MenuButton: Sendable {}
#endif
