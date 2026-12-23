// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Presents a sheet for as long as `item` has a value. A value with another identity gets new content.
    nonisolated public func sheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        sheet(isPresented: item.isPresent(), onDismiss: onDismiss) {
            if let value = item.wrappedValue {
                content(value).id(value.id)
            }
        }
    }
}

extension Binding {
    /// Whether there is an item. Setting it to false removes the item.
    func isPresent<Item>() -> Binding<Bool> where Value == Item? {
        Binding<Bool>(
            get: { wrappedValue != nil },
            set: { present in
                if !present {
                    wrappedValue = nil
                }
            }
        )
    }
}
#endif
