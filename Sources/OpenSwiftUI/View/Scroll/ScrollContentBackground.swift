// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v4_0, *)
private struct ScrollContentBackgroundKey: EnvironmentKey {
    static let defaultValue: Visibility = .automatic
}

@available(OpenSwiftUI_v4_0, *)
private struct ScrollContentBackgroundStyleKey: EnvironmentKey {
    static let defaultValue: AnyShapeStyle? = nil
}

@available(OpenSwiftUI_v4_0, *)
extension EnvironmentValues {
    var scrollContentBackgroundVisibility: Visibility {
        get { self[ScrollContentBackgroundKey.self] }
        set { self[ScrollContentBackgroundKey.self] = newValue }
    }

    var scrollContentBackgroundStyle: AnyShapeStyle? {
        get { self[ScrollContentBackgroundStyleKey.self] }
        set { self[ScrollContentBackgroundStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the background visibility of scrollable views in this hierarchy.
    @available(OpenSwiftUI_v4_0, *)
    nonisolated public func scrollContentBackground(_ visibility: Visibility) -> some View {
        environment(\.scrollContentBackgroundVisibility, visibility)
    }

    /// Sets the background shape style of scrollable views in this hierarchy.
    @available(OpenSwiftUI_v4_0, *)
    nonisolated public func scrollContentBackground<S>(_ style: S?) -> some View where S: ShapeStyle {
        environment(\.scrollContentBackgroundStyle, style.map(AnyShapeStyle.init))
    }
}
#endif
