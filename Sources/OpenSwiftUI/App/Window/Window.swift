//
//  Window.swift
//  OpenSwiftUI
//
//  Status: WIP

public import OpenSwiftUICore

// MARK: - Window

/// A scene that presents its content in a single, unique window.
///
///     @main
///     struct Mail: App {
///         var body: some Scene {
///             WindowGroup {
///                 MailViewer()
///             }
///             Window("Activity", id: "activity") {
///                 ActivityView()
///             }
///         }
///     }
///
/// Calling ``EnvironmentValues/openWindow`` with the identifier of a window
/// that is already open brings it to the front. An app whose primary scene is a
/// `Window` quits when its last window closes.
@available(OpenSwiftUI_v4_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct Window<Content>: Scene where Content: View {
    private let title: Text
    private let id: String
    private let content: Content

    /// Creates a window with a title and an identifier.
    ///
    /// - Parameters:
    ///   - title: The title of the window.
    ///   - id: A string that uniquely identifies the window.
    ///   - content: The view to show in the window.
    nonisolated public init(
        _ title: Text,
        id: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.id = id
        self.content = content()
    }

    /// Creates a window with a localized title and an identifier.
    ///
    /// - Parameters:
    ///   - titleKey: The localization key of the window's title.
    ///   - id: A string that uniquely identifies the window.
    ///   - content: The view to show in the window.
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        id: String,
        @ViewBuilder content: () -> Content
    ) {
        self.init(Text(titleKey), id: id, content: content)
    }

    /// Creates a window with a title string and an identifier.
    ///
    /// - Parameters:
    ///   - title: The title of the window.
    ///   - id: A string that uniquely identifies the window.
    ///   - content: The view to show in the window.
    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S,
        id: String,
        @ViewBuilder content: () -> Content
    ) where S: StringProtocol {
        self.init(Text(title), id: id, content: content)
    }

    public var body: some Scene {
        WindowSceneList(
            configuration: WindowSceneConfiguration(
                attributes: SingleWindowConfigurationAttributes(),
                mainContent: AnyView(content),
                title: title
            ),
            id: id,
            contentType: Content.self
        )
    }
}

@available(*, unavailable)
extension Window: Sendable {}

// MARK: - SingleWindowConfigurationAttributes

struct SingleWindowConfigurationAttributes: WindowSceneConfigurationAttributes {
    func sceneListValue(
        _ configuration: WindowSceneConfiguration<Self>
    ) -> SceneList.Item.Value {
        .singleWindow(configuration)
    }
}
