//
//  WindowBehaviors.swift
//  OpenSwiftUI
//
//  Status: WIP

// MARK: - WindowLevel

enum WindowLevelRole {
    case desktop
    case floating
    case normal
}

/// Where a window sits in front-to-back order.
@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct WindowLevel: Sendable, Hashable {
    /// `nil` leaves the window's level alone.
    var role: WindowLevelRole?

    /// Whatever the window would get without asking.
    public static var automatic: WindowLevel {
        WindowLevel(role: nil)
    }

    /// Behind ordinary windows, with the desktop.
    public static var desktop: WindowLevel {
        WindowLevel(role: .desktop)
    }

    /// Stays above ordinary windows.
    public static var floating: WindowLevel {
        WindowLevel(role: .floating)
    }

    /// Among the ordinary windows.
    public static var normal: WindowLevel {
        WindowLevel(role: .normal)
    }
}

@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Scene {
    /// Places this scene's windows at `level`.
    nonisolated public func windowLevel(_ level: WindowLevel) -> some Scene {
        modifier(WindowDefaultsPropertyModifier(property: .level(level.role)))
    }
}

// MARK: - WindowInteractionBehavior

/// A switch for one thing a user can do with a window.
@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct WindowInteractionBehavior: Sendable {
    /// `nil` leaves the window as it is.
    var isEnabled: Bool?

    /// Whatever the window would do without asking.
    public static let automatic = WindowInteractionBehavior(isEnabled: nil)

    /// The user can do it.
    public static let enabled = WindowInteractionBehavior(isEnabled: true)

    /// The user cannot do it.
    public static let disabled = WindowInteractionBehavior(isEnabled: false)
}

@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Scene {
    /// Lets the user move these windows by dragging empty space in them, or not.
    nonisolated public func windowBackgroundDragBehavior(_ behavior: WindowInteractionBehavior) -> some Scene {
        modifier(WindowDefaultsPropertyModifier(property: .movableByBackground(behavior.isEnabled)))
    }
}

// MARK: - Scene + windowShouldClose

@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Scene {
    /// Asks `shouldClose` when a window of this scene is about to be closed by its
    /// close button or `performClose(_:)`. `false` keeps the window open.
    // SwiftUI exports this name without declaring it in its interface. The meaning is
    // inferred from the name and from NSWindowDelegate.windowShouldClose(_:).
    @_spi(Private)
    nonisolated public func windowShouldClose(_ shouldClose: @escaping () -> Bool) -> some Scene {
        modifier(WindowDefaultsPropertyModifier(property: .shouldClose(shouldClose)))
    }
}
