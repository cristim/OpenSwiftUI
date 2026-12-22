// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// Groups controls for data entry, such as settings and inspectors.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct Form<Content: View>: View {
    private let content: Content
    private let usesInheritedStyle: Bool

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
        usesInheritedStyle = true
    }

    @available(OpenSwiftUI_v4_0, *)
    public init(_ configuration: FormStyleConfiguration) where Content == FormStyleConfiguration.Content {
        content = configuration.content
        // A style can decorate a form built from its configuration without re-entering itself.
        usesInheritedStyle = false
    }

    @available(OpenSwiftUI_v4_0, *)
    public init<Fields: View, Footer: View>(
        @ViewBuilder content: () -> Fields,
        @ViewBuilder footer: () -> Footer
    ) where Content == FormFooterContent<Fields, Footer> {
        self.init { FormFooterContent(content: content(), footer: footer()) }
    }

    @MainActor
    public var body: some View {
        if #available(OpenSwiftUI_v4_0, *), usesInheritedStyle {
            StyledFormLayout(content: content)
        } else {
            AutomaticFormLayout(content: content)
        }
    }
}

@available(*, unavailable)
extension Form: Sendable {}

/// The fields and footer supplied to a form.
@available(OpenSwiftUI_v4_0, *)
public nonisolated struct FormFooterContent<Content: View, Footer: View>: View {
    let content: Content
    let footer: Footer

    @MainActor
    public var body: some View {
        content
        Section { EmptyView() } footer: { footer }
    }
}

@available(*, unavailable)
extension FormFooterContent: Sendable {}
