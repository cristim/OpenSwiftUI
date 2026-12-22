//
//  Settings.swift
//  OpenSwiftUI
//
//  Status: WIP

public import OpenSwiftUICore

// MARK: - Settings

/// A scene that presents an interface for viewing and changing the settings of
/// an app.
///
///     @main
///     struct Mail: App {
///         var body: some Scene {
///             WindowGroup {
///                 MailViewer()
///             }
///             Settings {
///                 SettingsView()
///             }
///         }
///     }
///
/// On macOS the app menu has a Settings item, with the keyboard shortcut
/// Command-Comma, that opens the scene's single window. The window isn't shown
/// when the app launches, and it takes its size limits from its content.
@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct Settings<Content>: Scene where Content: View {
    private let content: Content

    /// Creates a scene that shows the settings of an app.
    ///
    /// - Parameter content: The view to show in the settings window.
    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some Scene {
        WindowSceneList(
            configuration: WindowSceneConfiguration(
                attributes: SettingsConfigurationAttributes(),
                mainContent: AnyView(content)
            ),
            contentType: Content.self
        )
    }
}

@available(*, unavailable)
extension Settings: Sendable {}

// MARK: - SettingsConfigurationAttributes

struct SettingsConfigurationAttributes: WindowSceneConfigurationAttributes {
    func sceneListValue(
        _ configuration: WindowSceneConfiguration<Self>
    ) -> SceneList.Item.Value {
        .settings(configuration.mainContent)
    }
}
