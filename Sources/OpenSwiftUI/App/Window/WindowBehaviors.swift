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

/// The level of a window, which orders it relative to other windows.
@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct WindowLevel: Sendable, Hashable {
    /// `nil` leaves the window's level alone.
    var role: WindowLevelRole?

    /// The level a window has by default.
    public static var automatic: WindowLevel {
        WindowLevel(role: nil)
    }

    /// The level of the desktop, behind other windows.
    public static var desktop: WindowLevel {
        WindowLevel(role: .desktop)
    }

    /// A level in front of normal windows.
    public static var floating: WindowLevel {
        WindowLevel(role: .floating)
    }

    /// The level of normal windows.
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
    /// Sets the level of windows created by this scene.
    nonisolated public func windowLevel(_ level: WindowLevel) -> some Scene {
        modifier(WindowDefaultsPropertyModifier(property: .level(level.role)))
    }
}

// MARK: - WindowInteractionBehavior

/// Whether a window allows an interaction.
@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct WindowInteractionBehavior: Sendable {
    /// `nil` leaves the window as it is.
    var isEnabled: Bool?

    /// The behavior a window has by default.
    public static let automatic = WindowInteractionBehavior(isEnabled: nil)

    /// The window allows the interaction.
    public static let enabled = WindowInteractionBehavior(isEnabled: true)

    /// The window does not allow the interaction.
    public static let disabled = WindowInteractionBehavior(isEnabled: false)
}

@available(OpenSwiftUI_v6_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Scene {
    /// Sets whether dragging the background of a window moves it.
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
