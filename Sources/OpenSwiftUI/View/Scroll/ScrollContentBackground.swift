// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v4_0, *)
private struct ScrollContentBackgroundKey: EnvironmentKey {
    static let defaultValue: Visibility = .automatic
}

@available(OpenSwiftUI_v4_0, *)
extension EnvironmentValues {
    var scrollContentBackgroundVisibility: Visibility {
        get { self[ScrollContentBackgroundKey.self] }
        set { self[ScrollContentBackgroundKey.self] = newValue }
    }
}

extension View {
    /// Sets the background visibility of scrollable views in this hierarchy.
    @available(OpenSwiftUI_v4_0, *)
    nonisolated public func scrollContentBackground(_ visibility: Visibility) -> some View {
        environment(\.scrollContentBackgroundVisibility, visibility)
    }
}
#endif
