// Copyright (C) 2026 Lubos Dolezel

public import OpenCoreGraphicsShims
public import OpenSwiftUICore

/// The vertical stack to use inside a scroll view: as large across as it is offered (width), with its content
/// aligned in that space.
///
/// See <https://developer.apple.com/documentation/swiftui/lazyvstack>.
///
/// In a scroll view it creates its child views as they become visible, and keeps them.
/// A child that scrolls away gets `onDisappear`, and `onAppear` when it comes back; its state stays.
@available(OpenSwiftUI_v2_0, *)
public struct LazyVStack<Content: View>: View {
    private let alignment: HorizontalAlignment
    private let spacing: CGFloat?
    private let content: Content

    /// A vertical stack of the views that `content` builds.
    ///
    /// - Parameters:
    ///   - alignment: Where a child narrower or shorter than the stack sits across it.
    ///   - spacing: The gap between neighbours; `nil` leaves it to the layout.
    ///   - pinnedViews: Accepted and ignored: section headers and footers scroll with the content.
    ///   - content: Builds the children.
    public init(
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = .init(),
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    @MainActor
    public var body: some View {
        LazyLinesView<VerticalStack, Content>(
            isVertical: true,
            tracks: nil,
            alignment: Alignment(horizontal: alignment, vertical: .center),
            spacing: spacing,
            content: content
        )
    }
}

@available(*, unavailable)
extension LazyVStack: Sendable {}

/// The horizontal stack to use inside a scroll view: as large across as it is offered (height), with its content
/// aligned in that space.
///
/// See <https://developer.apple.com/documentation/swiftui/lazyhstack>.
///
/// In a scroll view it creates its child views as they become visible, and keeps them.
/// A child that scrolls away gets `onDisappear`, and `onAppear` when it comes back; its state stays.
@available(OpenSwiftUI_v2_0, *)
public struct LazyHStack<Content: View>: View {
    private let alignment: VerticalAlignment
    private let spacing: CGFloat?
    private let content: Content

    /// A horizontal stack of the views that `content` builds.
    ///
    /// - Parameters:
    ///   - alignment: Where a child narrower or shorter than the stack sits across it.
    ///   - spacing: The gap between neighbours; `nil` leaves it to the layout.
    ///   - pinnedViews: Accepted and ignored: section headers and footers scroll with the content.
    ///   - content: Builds the children.
    public init(
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = .init(),
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    @MainActor
    public var body: some View {
        LazyLinesView<HorizontalStack, Content>(
            isVertical: false,
            tracks: nil,
            alignment: Alignment(horizontal: .center, vertical: alignment),
            spacing: spacing,
            content: content
        )
    }
}

@available(*, unavailable)
extension LazyHStack: Sendable {}
