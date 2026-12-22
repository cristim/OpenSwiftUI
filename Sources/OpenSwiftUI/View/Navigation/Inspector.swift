// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Shows a view in a column on the trailing side of this view while `isPresented` is true.
    nonisolated public func inspector<V>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: () -> V
    ) -> some View where V: View {
        AppKitInspector(content: self, inspector: content(), isPresented: isPresented)
    }
}
#endif
