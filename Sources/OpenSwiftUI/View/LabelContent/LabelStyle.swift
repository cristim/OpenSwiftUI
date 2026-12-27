// Copyright (C) 2026 Lubos Dolezel

@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

/// Controls the appearance of labels in a view hierarchy.
@available(OpenSwiftUI_v2_0, *)
@MainActor
@preconcurrency
public protocol LabelStyle {
    associatedtype Body: View

    @ViewBuilder
    func makeBody(configuration: Configuration) -> Body

    typealias Configuration = LabelStyleConfiguration
}

@available(OpenSwiftUI_v2_0, *)
public struct LabelStyleConfiguration {
    public struct Title: ViewAlias {
        init() {}
    }

    public struct Icon: ViewAlias {
        init() {}
    }

    public let title: Title
    public let icon: Icon

    init() {
        title = Title()
        icon = Icon()
    }
}

@available(*, unavailable)
extension LabelStyleConfiguration: Sendable {}

@available(*, unavailable)
extension LabelStyleConfiguration.Title: Sendable {}

@available(*, unavailable)
extension LabelStyleConfiguration.Icon: Sendable {}

@available(OpenSwiftUI_v2_0, *)
extension View {
    nonisolated public func labelStyle<S>(_ style: S) -> some View where S: LabelStyle {
        modifier(LabelStyleModifier(style: style))
    }
}

@available(OpenSwiftUI_v2_0, *)
struct LabelStyleModifier<Style: LabelStyle>: StyleModifier {
    var style: Style

    init(style: Style) {
        self.style = style
    }

    func styleBody(configuration: LabelStyleConfiguration) -> Style.Body {
        style.makeBody(configuration: configuration)
    }
}

@available(OpenSwiftUI_v2_0, *)
struct ResolvedLabelStyle: StyleableView {
    var configuration: LabelStyleConfiguration

    static var defaultStyleModifier: LabelStyleModifier<DefaultLabelStyle> {
        LabelStyleModifier(style: DefaultLabelStyle())
    }
}

@available(OpenSwiftUI_v2_0, *)
public struct DefaultLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        // Decided inside the stack: the options of a picker get their context only where they are placed.
        HStack {
            configuration.icon
            StaticIf(in: .toolbar) {
                EmptyView()
            } else: {
                configuration.title
            }
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
public struct IconOnlyLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.icon
    }
}

@available(OpenSwiftUI_v2_0, *)
public struct TitleOnlyLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.title
    }
}

@available(OpenSwiftUI_v2_0, *)
public struct TitleAndIconLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.icon
            configuration.title
        }
    }
}

@available(OpenSwiftUI_v3_0, *)
extension LabelStyle where Self == DefaultLabelStyle {
    public static var automatic: Self { .init() }
}

@available(OpenSwiftUI_v3_0, *)
extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var iconOnly: Self { .init() }
}

@available(OpenSwiftUI_v3_0, *)
extension LabelStyle where Self == TitleOnlyLabelStyle {
    public static var titleOnly: Self { .init() }
}

@available(OpenSwiftUI_v3_0, *)
extension LabelStyle where Self == TitleAndIconLabelStyle {
    public static var titleAndIcon: Self { .init() }
}
