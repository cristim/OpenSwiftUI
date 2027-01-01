// Copyright (C) 2026 Lubos Dolezel

public import Foundation

@available(OpenSwiftUI_v7_0, *)
extension View {
    /// Shows the given content as a bar at the vertical edge of this view, and adjusts the safe area of the result
    /// to match, so that the view's content is not covered by the bar.
    ///
    /// The bar is placed like the content of `safeAreaInset(edge:alignment:spacing:content:)`; the edge effect that
    /// separates the bar from scrolling content is not drawn.
    nonisolated public func safeAreaBar(
        edge: VerticalEdge,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> some View
    ) -> some View {
        safeAreaInset(edge: edge, alignment: alignment, spacing: spacing, content: content)
    }

    /// Shows the given content as a bar at the horizontal edge of this view, and adjusts the safe area of the result
    /// to match, so that the view's content is not covered by the bar.
    ///
    /// The bar is placed like the content of `safeAreaInset(edge:alignment:spacing:content:)`; the edge effect that
    /// separates the bar from scrolling content is not drawn.
    nonisolated public func safeAreaBar(
        edge: HorizontalEdge,
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> some View
    ) -> some View {
        safeAreaInset(edge: edge, alignment: alignment, spacing: spacing, content: content)
    }
}

// Apple does not document this, so it stays out of the public interface: an app's own `bottomBar` keeps winning.
@_spi(Private)
@available(OpenSwiftUI_v7_0, *)
extension View {
    // GUESS, also the availability: `bottomBar` is not documented. Only its name and type are known, from an app that imports it.
    // We take it to be `safeAreaBar` at the bottom edge.
    nonisolated public func bottomBar(@ViewBuilder content: () -> some View) -> some View {
        safeAreaBar(edge: .bottom, content: content)
    }
}
