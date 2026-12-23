// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// The presentation that `popover(isPresented:attachmentAnchor:arrowEdge:content:)` and the popovers of the
    /// other APIs are made from.
    ///
    /// The first edge of `arrowEdges` in the order top, leading, bottom, trailing is the edge of the popover that
    /// points at its anchor, and the system's choice is used when there is none. `isDetachable` is accepted;
    /// a popover is not detached into a window.
    @usableFromInline
    nonisolated internal func popoverCore<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor,
        arrowEdges: Edge.Set?,
        isDetachable: Bool,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        let edge: Edge? = arrowEdges.flatMap { edges in
            [Edge.top, .leading, .bottom, .trailing].first { edges.contains(Edge.Set($0)) }
        }
        return popover(isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: edge, content: content)
    }

    @usableFromInline
    nonisolated internal func popoverCore<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        attachmentAnchor: PopoverAttachmentAnchor,
        arrowEdges: Edge.Set?,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        popoverCore(
            isPresented: item.isPresent(),
            attachmentAnchor: attachmentAnchor,
            arrowEdges: arrowEdges,
            isDetachable: false
        ) {
            if let value = item.wrappedValue {
                content(value).id(value.id)
            }
        }
    }
}
#endif
