// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
@_spi(Private)
public import OpenSwiftUICore

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Supplies controls to the toolbar managed by the hosting window.
    nonisolated public func toolbar<Content>(
        @ToolbarContentBuilder content: () -> Content
    ) -> some View where Content: ToolbarContent {
        modifier(ToolbarPreferenceModifier(items: content()))
    }
}

@available(OpenSwiftUI_v2_0, *)
struct ToolbarPreferenceKey: HostPreferenceKey {
    struct Item {
        let element: ToolbarElement
        let environment: EnvironmentValues
    }

    static var defaultValue: [Item] { [] }

    static func reduce(value: inout [Item], nextValue: () -> [Item]) {
        value.append(contentsOf: nextValue())
    }
}

@available(OpenSwiftUI_v2_0, *)
private nonisolated struct ToolbarPreferenceModifier<Items: ToolbarContent>: ViewModifier {
    @Environment(\.self) private var environment
    let items: Items

    nonisolated init(items: Items) {
        self.items = items
    }

    @MainActor
    func body(content: Content) -> some View {
        let resolved = toolbarElements(items).map {
            ToolbarPreferenceKey.Item(element: $0, environment: environment)
        }
        // Appending keeps the items of the modifiers inside this one.
        return content.transformPreference(ToolbarPreferenceKey.self) {
            $0.append(contentsOf: resolved)
        }
    }
}
#endif
