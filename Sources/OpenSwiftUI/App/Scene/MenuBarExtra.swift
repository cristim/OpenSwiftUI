// Copyright (C) 2026 Darling contributors

public import OpenSwiftUICore

/// A scene that shows an item in the system's menu bar.
///
/// A click on the item pulls down a menu of the content, which is there also
/// while the app isn't active. The scene opens no window, so an app can consist
/// of nothing else.
///
/// The menu is read the way the content of a ``Menu`` is. A label that keeps its
/// own state is read again only when the app's scenes change.
///
/// See https://developer.apple.com/documentation/swiftui/menubarextra
@available(OpenSwiftUI_v4_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct MenuBarExtra<Label, Content>: Scene where Label: View, Content: View {
    private let label: Label
    private let content: Content
    private let isInserted: Binding<Bool>?

    /// Creates an item that is always in the menu bar.
    ///
    /// - Parameters:
    ///   - content: The items of the menu.
    ///   - label: What the menu bar shows.
    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        isInserted = nil
    }

    /// Creates an item that is in the menu bar while `isInserted` is `true`.
    ///
    /// - Parameters:
    ///   - isInserted: Whether the menu bar has the item. It becomes `false` when
    ///     the user removes the item.
    ///   - content: The items of the menu.
    ///   - label: What the menu bar shows.
    nonisolated public init(
        isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.label = label()
        self.content = content()
        self.isInserted = isInserted
    }

    public var body: some Scene {
        WindowSceneList(
            configuration: WindowSceneConfiguration(
                attributes: MenuBarExtraConfiguration(
                    label: AnyView(label),
                    content: AnyView(content),
                    isInserted: isInserted?.wrappedValue ?? true,
                    insertion: isInserted
                ),
                mainContent: AnyView(content)
            ),
            contentType: Content.self
        )
    }
}

@available(OpenSwiftUI_v4_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension MenuBarExtra where Label == Text {
    /// Creates an item titled by a localized text.
    nonisolated public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(titleKey) }
    }

    /// Creates an item titled by a string.
    @_disfavoredOverload
    nonisolated public init<S>(_ title: S, @ViewBuilder content: () -> Content) where S: StringProtocol {
        self.init(content: content) { Text(title) }
    }

    /// Creates an item titled by a localized text that is in the menu bar while
    /// `isInserted` is `true`.
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(isInserted: isInserted, content: content) { Text(titleKey) }
    }

    /// Creates an item titled by a string that is in the menu bar while
    /// `isInserted` is `true`.
    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S,
        isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where S: StringProtocol {
        self.init(isInserted: isInserted, content: content) { Text(title) }
    }
}

@available(*, unavailable)
extension MenuBarExtra: Sendable {}
