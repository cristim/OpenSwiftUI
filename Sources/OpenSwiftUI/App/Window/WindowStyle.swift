//
//  WindowStyle.swift
//  OpenSwiftUI
//
//  Status: WIP

import OpenSwiftUICore

// MARK: - WindowStyle

/// A specification for the appearance and interaction of a window.
@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public protocol WindowStyle {
    associatedtype _Body: View
}

/// A window style which hides both the window's title and the backing of the
/// titlebar area, allowing more of the window's content to show.
@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct HiddenTitleBarWindowStyle: WindowStyle {
    public typealias _Body = Never

    public init() {}
}

@available(*, unavailable)
extension HiddenTitleBarWindowStyle: Sendable {}

@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension WindowStyle where Self == HiddenTitleBarWindowStyle {
    /// A window style which hides both the window's title and the backing of
    /// the titlebar area, allowing more of the window's content to show.
    @_alwaysEmitIntoClient
    public static var hiddenTitleBar: HiddenTitleBarWindowStyle {
        .init()
    }
}

// MARK: - Scene + windowStyle

@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension Scene {
    /// Sets the style for windows created by this scene.
    nonisolated public func windowStyle<S>(_ style: S) -> some Scene where S: WindowStyle {
        #if os(visionOS)
        let hidesTitleBar = false
        #else
        let hidesTitleBar = style is HiddenTitleBarWindowStyle
        #endif
        return modifier(WindowDefaultsPropertyModifier(property: .hidesTitleBar(hidesTitleBar)))
    }
}

// MARK: - WindowToolbarStyle

/// A specification for the appearance and behavior of a window's toolbar.
@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public protocol WindowToolbarStyle {
    associatedtype _Body: View
}

/// A window toolbar style in which the title and the toolbar share one row.
///
/// Darling's AppKit stores the style but does not lay the toolbar out by it, so
/// the only visible effect is that of `showsTitle`.
@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct UnifiedWindowToolbarStyle: WindowToolbarStyle {
    public typealias _Body = Never

    var showsTitle: Bool

    public init() {
        showsTitle = true
    }

    /// Creates a unified window toolbar style.
    ///
    /// - Parameter showsTitle: Whether the window shows its title.
    public init(showsTitle: Bool) {
        self.showsTitle = showsTitle
    }
}

@available(*, unavailable)
extension UnifiedWindowToolbarStyle: Sendable {}

@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension WindowToolbarStyle where Self == UnifiedWindowToolbarStyle {
    /// A window toolbar style in which the title and the toolbar share one row.
    @_alwaysEmitIntoClient
    public static var unified: UnifiedWindowToolbarStyle {
        .init()
    }

    /// A unified window toolbar style that shows or hides the window's title.
    @_alwaysEmitIntoClient
    public static func unified(showsTitle: Bool) -> UnifiedWindowToolbarStyle {
        .init(showsTitle: showsTitle)
    }
}

// MARK: - Scene + windowToolbarStyle

@available(OpenSwiftUI_v2_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Scene {
    /// Sets the style for the toolbar of windows created by this scene.
    nonisolated public func windowToolbarStyle<S>(_ style: S) -> some Scene where S: WindowToolbarStyle {
        modifier(WindowDefaultsPropertyModifier(
            property: .unifiedToolbarShowsTitle((style as? UnifiedWindowToolbarStyle)?.showsTitle)
        ))
    }
}
