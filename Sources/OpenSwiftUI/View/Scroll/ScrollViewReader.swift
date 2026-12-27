//
//  ScrollViewReader.swift
//  OpenSwiftUI

#if os(macOS)
public import Foundation
public import OpenSwiftUICore

/// A view whose content can scroll the scroll views it contains, through a
/// ``ScrollViewProxy``.
///
/// The proxy must not be used while the content builder runs.
@available(OpenSwiftUI_v2_0, *)
@frozen
public struct ScrollViewReader<Content>: View where Content: View {
    public var content: (ScrollViewProxy) -> Content

    @inlinable
    public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) {
        self.content = content
    }

    @MainActor
    @preconcurrency
    public var body: some View {
        ScrollViewReaderContent(content: content)
    }
}

@available(*, unavailable)
extension ScrollViewReader: Sendable {}

@available(OpenSwiftUI_v2_0, *)
private struct ScrollViewReaderContent<Content: View>: View {
    @State private var registry = ScrollAnchorRegistry()
    @Environment(\.scrollAnchorRegistry) private var enclosingRegistry
    @Environment(\.enclosingScrollViewport) private var enclosingViewport
    private var graph = ContainingViewGraph()
    let content: (ScrollViewProxy) -> Content

    init(content: @escaping (ScrollViewProxy) -> Content) {
        self.content = content
    }

    var body: some View {
        registry.parent = enclosingRegistry
        registry.readerGraph = graph.value
        // A reader inside a scroll view can scroll that scroll view.
        if let viewport = enclosingViewport.value {
            registry.addEnclosing(viewport)
        }
        return content(ScrollViewProxy(registry: registry))
            .environment(\.scrollAnchorRegistry, registry)
    }
}

/// Scrolls the scroll views inside a ``ScrollViewReader``.
///
/// Requests take effect after the next layout, so they can target views which
/// the same action adds.
@available(OpenSwiftUI_v2_0, *)
public struct ScrollViewProxy {
    private weak var registry: ScrollAnchorRegistry?

    fileprivate init(registry: ScrollAnchorRegistry) {
        self.registry = registry
    }

    /// Scrolls to the view identified by `id` in the first scroll view which
    /// contains one.
    ///
    /// The anchor aligns the same point of the view and of the visible area. A
    /// `nil` anchor scrolls the minimum distance which reveals the view. An
    /// unknown `id` does nothing. Animations are not applied.
    ///
    /// A view is found by `id(_:)`, or by the ID a `ForEach` takes from its data.
    /// Rows of a `ForEach` over a constant range are not found without `id(_:)`.
    public func scrollTo<ID>(_ id: ID, anchor: UnitPoint? = nil) where ID: Hashable {
        registry?.scroll(toID: id, anchor: anchor)
    }

    /// Scrolls the first scroll view to a rectangle in its content's coordinates.
    @_spi(Private)
    public func scrollTo(rect: CGRect, anchor: UnitPoint? = nil) {
        registry?.scroll(toRect: rect, anchor: anchor)
    }

    /// Moves the content offset of the first scroll view, within its content.
    @_spi(Private)
    public func setContentOffset(_ offset: CGPoint) {
        registry?.scroll(toContentOffset: offset)
    }
}

@available(*, unavailable)
extension ScrollViewProxy: Sendable {}
#endif
