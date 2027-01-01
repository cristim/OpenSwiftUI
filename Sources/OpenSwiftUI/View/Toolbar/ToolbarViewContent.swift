// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
@_spi(Private)
public import OpenSwiftUICore

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Populates the toolbar with the specified views.
    ///
    /// The views are side by side in one group with the automatic placement.
    ///
    /// - Parameter content: The views to place in the toolbar.
    nonisolated public func toolbar<Content>(
        @ViewBuilder content: () -> Content
    ) -> some View where Content: View {
        toolbar { ToolbarItemGroup(placement: .automatic) { content() } }
    }
}
#endif
