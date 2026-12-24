// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore
import AppKit

private struct ScrollIndicatorsFlashOnAppearKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    fileprivate var flashScrollIndicatorsOnAppear: Bool {
        get { self[ScrollIndicatorsFlashOnAppearKey.self] }
        set { self[ScrollIndicatorsFlashOnAppearKey.self] = newValue }
    }
}

extension View {
    /// Flashes visible scroll indicators when a scrollable descendant appears.
    @available(OpenSwiftUI_v5_0, *)
    nonisolated public func scrollIndicatorsFlash(onAppear: Bool) -> some View {
        environment(\.flashScrollIndicatorsOnAppear, onAppear)
    }
}

/// Displays content in a viewport that can scroll along the specified axes.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct ScrollView<Content: View>: View {
    public var content: Content
    public var axes: Axis.Set
    public var showsIndicators: Bool

    public init(
        _ axes: Axis.Set = .vertical,
        showsIndicators: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.axes = axes
        self.showsIndicators = showsIndicators
    }

    @MainActor
    public var body: some View {
        AppKitScrollView(content: content, axes: axes, showsIndicators: showsIndicators)
    }
}

private func scrollBackgroundFlag(_ visible: Bool, matching _: Bool) -> Bool { visible }

#if OPENSWIFTUI_DARLING
private func scrollBackgroundFlag(_ visible: Bool, matching _: Int8) -> Int8 { visible ? 1 : 0 }
#endif

@available(*, unavailable)
extension ScrollView: Sendable {}

@available(OpenSwiftUI_v1_0, *)
private struct AppKitScrollView<Content: View>: NSViewRepresentable {
    var content: Content
    var axes: Axis.Set
    var showsIndicators: Bool

    func makeNSView(context: Context) -> ScrollViewport<Content> {
        let viewport = ScrollViewport(content: content)
        configure(viewport, environment: context.environment)
        return viewport
    }

    func updateNSView(_ viewport: ScrollViewport<Content>, context: Context) {
        viewport.host.rootView = content
        configure(viewport, environment: context.environment)
    }

    private func configure(_ viewport: ScrollViewport<Content>, environment: EnvironmentValues) {
        var contentEnvironment = environment
        contentEnvironment.enclosingScrollViewport = ScrollAnchorViewportReference(viewport)
        // Scroll views inside this one inherit the behavior only for the axes this one does not scroll.
        if axes.contains(.horizontal) { contentEnvironment.scrollBounceBehavior.horizontal = .init() }
        if axes.contains(.vertical) { contentEnvironment.scrollBounceBehavior.vertical = .init() }
        viewport.host.environmentOverride = contentEnvironment
        environment.scrollAnchorRegistry?.add(viewport)
        viewport.flashesIndicatorsOnAppear = environment.flashScrollIndicatorsOnAppear
        viewport.bounceBehavior = environment.scrollBounceBehavior
        viewport.axes = axes
        viewport.hasHorizontalScroller = showsIndicators && axes.contains(.horizontal)
        viewport.hasVerticalScroller = showsIndicators && axes.contains(.vertical)
        viewport.allowsScrolling = environment.scrollInputEnabled
        if #available(OpenSwiftUI_v4_0, *) {
            let current = viewport.drawsBackground
            let visible = environment.scrollContentBackgroundVisibility == .visible
            let configured = scrollBackgroundFlag(visible, matching: current)
            if current != configured {
                viewport.drawsBackground = configured
            }
        }
        viewport.needsLayout = true
    }

    @available(OpenSwiftUI_v4_0, *)
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        nsView: ScrollViewport<Content>,
        context: Context
    ) -> CGSize? {
        nsView.viewportSize(width: proposal.width, height: proposal.height)
    }

    func _overrideSizeThatFits(_ size: inout CGSize, in proposal: _ProposedSize, nsView: ScrollViewport<Content>) {
        size = nsView.viewportSize(width: proposal.width, height: proposal.height)
    }
}

extension NSHostingView: ScrollAnchorHost {
    package func layoutForScrolling() {
        // Marking the ancestors makes outer hosting views apply pending updates first.
        var root: NSView = self
        for view in sequence(first: self as NSView, next: { $0.superview }) {
            view.needsLayout = true
            root = view
        }
        root.layoutSubtreeIfNeeded()
    }
}

@available(OpenSwiftUI_v1_0, *)
private final class ScrollDocumentHost<Content: View>: NSHostingView<Content> {
    weak var viewport: NSScrollView?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        viewport?.needsLayout = true
    }
}

@available(OpenSwiftUI_v1_0, *)
private final class ScrollViewport<Content: View>: NSScrollView, ScrollAnchorViewport {
    let host: ScrollDocumentHost<Content>
    var axes: Axis.Set = .vertical
    var bounceBehavior = ScrollBounceBehaviors()
    private let clip = ScrollClipView(frame: .zero)
    private let document = ScrollDocumentView(frame: .zero)
    private var didFlashIndicators = false
    var flashesIndicatorsOnAppear = false {
        didSet {
            #if OPENSWIFTUI_DARLING
            if flashesIndicatorsOnAppear && !oldValue {
                scrollerStyle = NSScroller.preferredScrollerStyle()
            }
            #endif
        }
    }

    var allowsScrolling: Bool {
        get { clip.allowsScrolling }
        set {
            clip.allowsScrolling = newValue
            reflectScrolledClipView(clip)
        }
    }

    init(content: Content) {
        host = ScrollDocumentHost(rootView: content)
        super.init(frame: .zero)
        borderType = .noBorder
        autohidesScrollers = true
        contentView = clip
        drawsBackground = false
        document.addSubview(host)
        #if OPENSWIFTUI_DARLING
        // Cocotron's document getter and setter import as separate methods.
        setDocument(document)
        #else
        documentView = document
        #endif
        host.viewport = self
    }

    required init?(coder: NSCoder) { return nil }

    private func measure(width: CGFloat?, height: CGFloat?) -> CGSize {
        host.sizeThatFits(_ProposedSize(
            width: axes.contains(.horizontal) ? nil : width,
            height: axes.contains(.vertical) ? nil : height
        ))
    }

    func viewportSize(width: CGFloat?, height: CGFloat?) -> CGSize {
        let proposedWidth = width.flatMap { $0.isFinite ? $0 : nil }
        let proposedHeight = height.flatMap { $0.isFinite ? $0 : nil }
        let measured = measure(width: proposedWidth, height: proposedHeight)
        return CGSize(
            width: proposedWidth ?? measured.width,
            height: proposedHeight ?? measured.height
        )
    }

    override func layout() {
        super.layout()
        let visible = clip.bounds.size
        if layoutDocument(in: visible) {
            // A newly visible legacy scroller takes space from the clip view.
            tile()
            let tiled = clip.bounds.size
            if tiled != visible {
                _ = layoutDocument(in: tiled)
            }
        }
        flashIndicatorsAfterLayout()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        didFlashIndicators = false
        needsLayout = true
    }

    private func flashIndicatorsAfterLayout() {
        guard flashesIndicatorsOnAppear, !didFlashIndicators, window != nil,
              !clip.bounds.isEmpty, hasVerticalScroller || hasHorizontalScroller else { return }
        didFlashIndicators = true
        flashScrollers()
    }

    private func layoutDocument(in visible: CGSize) -> Bool {
        let measured = measure(width: visible.width, height: visible.height)
        let contentSize = CGSize(
            width: axes.contains(.horizontal) && measured.width.isFinite ? max(0, measured.width) : visible.width,
            height: axes.contains(.vertical) && measured.height.isFinite ? max(0, measured.height) : visible.height
        )
        if host.frame.size != contentSize {
            host.setFrameSize(contentSize)
        }
        horizontalScrollElasticity = !axes.contains(.horizontal) ? .automatic : bounceBehavior.horizontal
            .elasticity(contentLength: contentSize.width, visibleLength: visible.width)
        verticalScrollElasticity = !axes.contains(.vertical) ? .automatic : bounceBehavior.vertical
            .elasticity(contentLength: contentSize.height, visibleLength: visible.height)
        let documentSize = CGSize(
            width: max(visible.width, contentSize.width),
            height: max(visible.height, contentSize.height)
        )
        guard document.frame.size != documentSize else { return false }
        document.setFrameSize(documentSize)
        reflectScrolledClipView(clip)
        return true
    }

    var anchorGraph: ViewGraph { host.viewGraph }

    func layoutForScrolling() {
        host.layoutForScrolling()
    }

    func updateAnchorGraph() {
        host.updateGraph()
    }

    func scroll(to rect: CGRect, anchor: UnitPoint?) {
        scroll(toContentOffset: ScrollAnchorRegistry.contentOffset(
            showing: rect, anchor: anchor, visible: clip.bounds, axes: axes
        ))
    }

    func scroll(toContentOffset offset: CGPoint) {
        clip.scrollProgrammatically(to: ScrollAnchorRegistry.clampedContentOffset(
            offset, visibleSize: clip.bounds.size, contentSize: document.frame.size
        ))
        reflectScrolledClipView(clip)
    }

    override func reflectScrolledClipView(_ clipView: NSClipView) {
        super.reflectScrolledClipView(clipView)
        if !allowsScrolling {
            horizontalScroller?.isEnabled = false
            verticalScroller?.isEnabled = false
        }
    }

    override func scrollWheel(with event: NSEvent) {
        if allowsScrolling {
            super.scrollWheel(with: event)
        } else {
            nextResponder?.scrollWheel(with: event)
        }
    }
}

private final class ScrollDocumentView: NSView {
    override var isFlipped: Bool { true }
}

private final class ScrollClipView: NSClipView {
    var allowsScrolling = true

    override func scroll(to point: NSPoint) {
        let target = allowsScrolling ? point : bounds.origin
        super.scroll(to: target)
    }

    // `scrollDisabled` only limits the user.
    func scrollProgrammatically(to point: NSPoint) {
        super.scroll(to: point)
    }
}
#endif
