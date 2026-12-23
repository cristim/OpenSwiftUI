// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import CoreTransferable
public import OpenSwiftUICore
import Foundation

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Makes the view the source of a drag of a transferable item, shown with a preview.
    nonisolated public func draggable<V: View, T: Transferable>(
        _ payload: @autoclosure @escaping () -> T,
        @ViewBuilder preview: () -> V
    ) -> some View {
        onDrag({
            let item = payload()
            let provider = NSItemProvider()
            provider.register(item)
            return provider
        }, preview: preview)
    }
}
#endif
