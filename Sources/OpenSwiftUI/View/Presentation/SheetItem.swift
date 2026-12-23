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
        let isPresented = Binding<Bool>(
            get: { item.wrappedValue != nil },
            set: { presented in
                if !presented {
                    item.wrappedValue = nil
                }
            }
        )
        return sheet(isPresented: isPresented, onDismiss: onDismiss) {
            if let value = item.wrappedValue {
                content(value).id(value.id)
            }
        }
    }
}
#endif
