// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import CoreGraphics
public import OpenSwiftUICore

private struct MinimumListHeaderHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

private struct MinimumListRowHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 17
}

extension EnvironmentValues {
    @available(OpenSwiftUI_v1_0, *)
    public var defaultMinListRowHeight: CGFloat {
        get { self[MinimumListRowHeightKey.self] }
        set { self[MinimumListRowHeightKey.self] = newValue }
    }

    /// The minimum height of a section header in a sidebar list.
    @available(OpenSwiftUI_v1_0, *)
    public var defaultMinListHeaderHeight: CGFloat? {
        get { self[MinimumListHeaderHeightKey.self] }
        set { self[MinimumListHeaderHeightKey.self] = newValue }
    }
}

/// Controls the use of alternating row backgrounds in collection views.
@available(OpenSwiftUI_v5_0, *)
public struct AlternatingRowBackgroundBehavior: Sendable {
    fileprivate let alternates: Bool?

    public static let automatic = Self(alternates: nil)
    public static let enabled = Self(alternates: true)
    public static let disabled = Self(alternates: false)
}

private struct AlternatingListRowsKey: EnvironmentKey {
    static let defaultValue: Bool? = nil
}

extension EnvironmentValues {
    var listAlternatesRows: Bool? {
        get { self[AlternatingListRowsKey.self] }
        set { self[AlternatingListRowsKey.self] = newValue }
    }
}

extension View {
    /// Overrides alternating row backgrounds for lists in this hierarchy.
    @available(OpenSwiftUI_v5_0, *)
    nonisolated public func alternatingRowBackgrounds(
        _ behavior: AlternatingRowBackgroundBehavior = .enabled
    ) -> some View {
        environment(\.listAlternatesRows, behavior.alternates)
    }
}
#endif
