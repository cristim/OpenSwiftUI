// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// Tells people that there is nothing to show, with an optional explanation and actions.
@available(OpenSwiftUI_v5_0, *)
public struct ContentUnavailableView<Label, Description, Actions>: View
    where Label: View, Description: View, Actions: View {
    private let label: Label
    private let description: Description
    private let actions: Actions

    nonisolated public init(
        @ViewBuilder label: () -> Label,
        @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    // GUESS: the fonts, colors, distances and alignment, and that it fills the space it is given.
    public var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 6) {
                label.labelStyle(ContentUnavailableLabelStyle())
                description
                    .font(.callout)
                    .foregroundColor(.secondary)
            }
            .multilineTextAlignment(.center)
            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@available(*, unavailable)
extension ContentUnavailableView: Sendable {}

@available(OpenSwiftUI_v5_0, *)
extension ContentUnavailableView
    where Label == OpenSwiftUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    nonisolated public init(_ title: LocalizedStringKey, image name: String, description: Text? = nil) {
        self.init { OpenSwiftUI.Label(title, image: name) } description: { description }
    }

    nonisolated public init(_ title: LocalizedStringKey, systemImage name: String, description: Text? = nil) {
        self.init { OpenSwiftUI.Label(title, systemImage: name) } description: { description }
    }

    @_disfavoredOverload
    nonisolated public init<S>(_ title: S, image name: String, description: Text? = nil) where S: StringProtocol {
        self.init { OpenSwiftUI.Label(title, image: name) } description: { description }
    }

    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S, systemImage name: String, description: Text? = nil
    ) where S: StringProtocol {
        self.init { OpenSwiftUI.Label(title, systemImage: name) } description: { description }
    }
}

/// A large icon above the title.
@available(OpenSwiftUI_v5_0, *)
private struct ContentUnavailableLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 8) {
            configuration.icon
                .font(.system(size: 36))
                .foregroundColor(.secondary)
            configuration.title
                .font(.title2.weight(.bold))
        }
    }
}
