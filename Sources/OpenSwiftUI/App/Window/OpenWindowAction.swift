//
//  OpenWindowAction.swift
//  OpenSwiftUI
//
//  Status: WIP

public import OpenSwiftUICore

// MARK: - OpenWindowAction

/// An action that presents a window.
///
/// Read ``EnvironmentValues/openWindow`` from the environment and call the
/// instance with the identifier of a scene:
///
///     struct NewViewerButton: View {
///         @Environment(\.openWindow) private var openWindow
///
///         var body: some View {
///             Button("New viewer") {
///                 openWindow(id: "viewer")
///             }
///         }
///     }
///
/// Opening windows is only implemented for AppKit apps.
@available(OpenSwiftUI_v4_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@preconcurrency
@MainActor
public struct OpenWindowAction {
    nonisolated init() {}

    /// Opens a window of the scene with the given identifier.
    @MainActor
    @preconcurrency
    public func callAsFunction(id: String) {
        #if os(macOS)
        AppWindowsController.open(id: id)
        #else
        Log.runtimeIssues("openWindow is not supported on this platform")
        #endif
    }

    /// Opens a window of the scene with the given identifier that presents a
    /// value, or brings the window that already presents it to the front.
    @MainActor
    @preconcurrency
    public func callAsFunction<D>(id: String, value: D) where D: Decodable & Encodable & Hashable {
        #if os(macOS)
        AppWindowsController.open(id: id, value: value)
        #else
        Log.runtimeIssues("openWindow is not supported on this platform")
        #endif
    }
}

// MARK: - EnvironmentValues + openWindow

@available(OpenSwiftUI_v4_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension EnvironmentValues {
    /// An action that presents a window.
    public var openWindow: OpenWindowAction {
        OpenWindowAction()
    }
}
