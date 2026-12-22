// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Performs an action for the Delete command when the view has keyboard focus.
    nonisolated public func onDeleteCommand(perform action: (() -> Void)?) -> some View {
        environment(\.appKitDeleteAction, action)
    }
}

private struct AppKitDeleteActionKey: EnvironmentKey {
    static var defaultValue: (() -> Void)? { nil }
}

extension EnvironmentValues {
    var appKitDeleteAction: (() -> Void)? {
        get { self[AppKitDeleteActionKey.self] }
        set { self[AppKitDeleteActionKey.self] = newValue }
    }
}
#endif
