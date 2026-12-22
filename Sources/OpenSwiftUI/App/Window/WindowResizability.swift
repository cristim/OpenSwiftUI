//
//  WindowResizability.swift
//  OpenSwiftUI
//
//  Status: WIP

public import OpenSwiftUICore

// MARK: - WindowResizability

/// The resizability of a window.
@available(OpenSwiftUI_v4_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct WindowResizability: Sendable {
    var role: WindowResizabilityRole

    /// The default: ``contentSize`` for a settings window and
    /// ``contentMinSize`` for any other.
    public static var automatic = WindowResizability(role: .automatic)

    /// The window's minimum and maximum sizes are those of its content.
    public static var contentSize = WindowResizability(role: .contentSize)

    /// The window's minimum size is that of its content, and it has no
    /// maximum.
    public static var contentMinSize = WindowResizability(role: .contentMinSize)
}

// MARK: - WindowResizabilityRole

enum WindowResizabilityRole {
    case automatic
    case contentSize
    case contentMinSize
}

// MARK: - Scene + windowResizability

@available(OpenSwiftUI_v4_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension Scene {
    /// Sets how the content of a scene limits the size of its windows.
    ///
    ///     WindowGroup {
    ///         ContentView()
    ///             .frame(minWidth: 100, maxWidth: 400)
    ///     }
    ///     .windowResizability(.contentSize)
    ///
    /// - Parameter resizability: The resizability of the scene's windows.
    ///
    /// - Returns: A scene whose windows have that resizability.
    nonisolated public func windowResizability(_ resizability: WindowResizability) -> some Scene {
        modifier(WindowDefaultsPropertyModifier(property: .resizability(resizability.role)))
    }
}
