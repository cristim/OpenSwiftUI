// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

// MARK: - MenuStyle

/// A type that applies standard interaction behavior and a custom appearance to all menus within a view hierarchy.
@available(OpenSwiftUI_v2_0, *)
@available(watchOS, unavailable)
public protocol MenuStyle {
    associatedtype Body: View

    @ViewBuilder
    func makeBody(configuration: Configuration) -> Body

    typealias Configuration = MenuStyleConfiguration
}

/// The properties of a menu.
@available(OpenSwiftUI_v2_0, *)
@available(watchOS, unavailable)
public struct MenuStyleConfiguration {
    /// The label of the menu.
    public struct Label: ViewAlias {
        public typealias Body = Never

        nonisolated init() {}
    }

    /// The content of the menu. It holds the views, because they are read in a hosting view of their own, which an
    /// alias does not reach.
    public struct Content: View {
        let content: AnyView

        public var body: some View {
            content
        }
    }

    let label = Label()
    let content: Content
    let primaryAction: (() -> Void)?

    init(content: AnyView, primaryAction: (() -> Void)?) {
        self.content = Content(content: content)
        self.primaryAction = primaryAction
    }
}

@available(*, unavailable)
extension MenuStyleConfiguration: Sendable {}

@available(OpenSwiftUI_v2_0, *)
@available(watchOS, unavailable)
extension View {
    /// Sets the style for menus within this view.
    nonisolated public func menuStyle<S>(_ style: S) -> some View where S: MenuStyle {
        transformEnvironment(\.menuStyles) { $0.append(style) }
    }
}

// MARK: - Styles

/// The default menu style, based on the menu's context.
@available(OpenSwiftUI_v2_0, *)
@available(watchOS, unavailable)
public struct DefaultMenuStyle: MenuStyle {
    nonisolated public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        MenuControl(
            label: configuration.label,
            content: AnyView(configuration.content),
            primaryAction: configuration.primaryAction
        )
    }
}

/// A menu style that displays a button that toggles the display of the menu's contents when pressed.
@available(OpenSwiftUI_v4_0, *)
@available(watchOS, unavailable)
public struct ButtonMenuStyle: MenuStyle {
    nonisolated public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        MenuControl(
            label: configuration.label,
            content: AnyView(configuration.content),
            primaryAction: configuration.primaryAction
        )
    }
}

/// A menu style that displays a borderless button that toggles the display of the menu's contents when pressed.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct BorderlessButtonMenuStyle: MenuStyle {
    nonisolated public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        MenuControl(
            label: configuration.label,
            content: AnyView(configuration.content),
            primaryAction: configuration.primaryAction
        )
        .buttonStyle(BorderlessButtonStyle())
    }
}

@available(OpenSwiftUI_v2_0, *)
@available(watchOS, unavailable)
extension MenuStyle where Self == DefaultMenuStyle {
    public static var automatic: DefaultMenuStyle { DefaultMenuStyle() }
}

@available(OpenSwiftUI_v4_0, *)
@available(watchOS, unavailable)
extension MenuStyle where Self == ButtonMenuStyle {
    public static var button: ButtonMenuStyle { ButtonMenuStyle() }
}

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension MenuStyle where Self == BorderlessButtonMenuStyle {
    public static var borderlessButton: BorderlessButtonMenuStyle { BorderlessButtonMenuStyle() }
}

// MARK: - Style in the environment

@available(OpenSwiftUI_v2_0, *)
private struct MenuStylesKey: EnvironmentKey {
    static var defaultValue: [any MenuStyle] { [] }
}

@available(OpenSwiftUI_v2_0, *)
extension EnvironmentValues {
    /// The styles for menus, the innermost last; see `buttonStyles`.
    var menuStyles: [any MenuStyle] {
        get { self[MenuStylesKey.self] }
        set { self[MenuStylesKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v2_0, *)
struct MenuStyleModifier<Style: MenuStyle>: StyleModifier {
    var style: Style

    init(style: Style) {
        self.style = style
    }

    func styleBody(configuration: MenuStyleConfiguration) -> Style.Body {
        style.makeBody(configuration: configuration)
    }
}

@available(OpenSwiftUI_v2_0, *)
struct ResolvedMenuStyle: StyleableView {
    var configuration: MenuStyleConfiguration

    static var defaultStyleModifier: MenuStyleModifier<DefaultMenuStyle> {
        MenuStyleModifier(style: DefaultMenuStyle())
    }
}

// MARK: - Indicator

@available(OpenSwiftUI_v3_0, *)
private struct MenuIndicatorVisibilityKey: EnvironmentKey {
    static var defaultValue: Visibility { .automatic }
}

@available(OpenSwiftUI_v3_0, *)
extension EnvironmentValues {
    /// The visibility to apply to the indicators of menus within a view.
    @available(tvOS, unavailable)
    @available(watchOS, unavailable)
    public var menuIndicatorVisibility: Visibility {
        get { self[MenuIndicatorVisibilityKey.self] }
        set { self[MenuIndicatorVisibilityKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Sets the menu indicator visibility for menus within this view.
    @available(tvOS, unavailable)
    @available(watchOS, unavailable)
    nonisolated public func menuIndicator(_ visibility: Visibility) -> some View {
        environment(\.menuIndicatorVisibility, visibility)
    }
}

extension EnvironmentValues {
    var showsMenuIndicator: Bool {
        if #available(OpenSwiftUI_v3_0, *) {
            menuIndicatorVisibility != .hidden
        } else {
            true
        }
    }
}

// MARK: - Order

/// The order in which a menu presents its content. On macOS a menu always has the fixed order, so there it only
/// reaches the environment.
@available(OpenSwiftUI_v4_0, *)
public struct MenuOrder: Equatable, Hashable, Sendable {
    private enum Value: Hashable, Sendable {
        case automatic
        case fixed
    }

    private let value: Value

    /// The ordering of the menu chosen by the system for the current context.
    public static let automatic = MenuOrder(value: .automatic)

    /// Order items from top to bottom.
    public static let fixed = MenuOrder(value: .fixed)
}

@available(OpenSwiftUI_v4_0, *)
private struct MenuOrderKey: EnvironmentKey {
    static var defaultValue: MenuOrder { .automatic }
}

@available(OpenSwiftUI_v4_0, *)
extension EnvironmentValues {
    /// The preferred order of items for menus presented from this view.
    public var menuOrder: MenuOrder {
        get { self[MenuOrderKey.self] }
        set { self[MenuOrderKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Sets the preferred order of items for menus presented from this view.
    nonisolated public func menuOrder(_ order: MenuOrder) -> some View {
        environment(\.menuOrder, order)
    }
}
#endif
