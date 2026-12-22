// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

/// Describes the appearance and behavior of a list.
@available(OpenSwiftUI_v1_0, *)
public protocol ListStyle {}

/// A list style with inset rows and selection highlights.
@available(OpenSwiftUI_v2_0, *)
public struct InsetListStyle: ListStyle {
    let alternatesRows: Bool?

    public init() {
        alternatesRows = nil
    }

    @available(macOS, introduced: 12.0, deprecated: 27.3, message: "Use alternatingRowBackgrounds(_:).")
    public init(alternatesRowBackgrounds: Bool) {
        alternatesRows = alternatesRowBackgrounds
    }
}

/// A list style for sidebars.
@available(OpenSwiftUI_v1_0, *)
public struct SidebarListStyle: ListStyle {
    public init() {}
}

@available(OpenSwiftUI_v2_0, *)
extension ListStyle where Self == InsetListStyle {
    public static var inset: Self { .init() }
}

@available(OpenSwiftUI_v1_0, *)
extension ListStyle where Self == SidebarListStyle {
    public static var sidebar: Self { .init() }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Sets the style for lists within this view.
    nonisolated public func listStyle<S>(_ style: S) -> some View where S: ListStyle {
        environment(\.appKitListStyle, AppKitListStyle(style))
    }
}

struct AppKitListStyle: Sendable {
    enum Appearance: Sendable {
        case automatic
        case inset
        case sidebar
    }

    let appearance: Appearance
    let alternatesRows: Bool?

    static let automatic = Self(appearance: .automatic, alternatesRows: nil)

    private init(appearance: Appearance, alternatesRows: Bool?) {
        self.appearance = appearance
        self.alternatesRows = alternatesRows
    }

    @available(OpenSwiftUI_v1_0, *)
    init<S: ListStyle>(_ style: S) {
        if #available(OpenSwiftUI_v2_0, *), let inset = style as? InsetListStyle {
            self.init(appearance: .inset, alternatesRows: inset.alternatesRows)
        } else if style is SidebarListStyle {
            self.init(appearance: .sidebar, alternatesRows: nil)
        } else {
            self = .automatic
        }
    }
}

private struct AppKitListStyleKey: EnvironmentKey {
    static let defaultValue = AppKitListStyle.automatic
}

extension EnvironmentValues {
    var appKitListStyle: AppKitListStyle {
        get { self[AppKitListStyleKey.self] }
        set { self[AppKitListStyleKey.self] = newValue }
    }
}
#endif
