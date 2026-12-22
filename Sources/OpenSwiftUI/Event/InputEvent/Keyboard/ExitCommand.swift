// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Performs an action when this view or a view it contains receives the exit command while focused.
    nonisolated public func onExitCommand(perform action: (() -> Void)?) -> some View {
        environment(\.appKitExitAction, action)
    }
}

private struct AppKitExitActionKey: EnvironmentKey {
    static var defaultValue: (() -> Void)? { nil }
}

extension EnvironmentValues {
    var appKitExitAction: (() -> Void)? {
        get { self[AppKitExitActionKey.self] }
        set { self[AppKitExitActionKey.self] = newValue }
    }
}
#endif
