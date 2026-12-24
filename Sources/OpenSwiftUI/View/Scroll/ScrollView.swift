// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
@_spi(ForOpenSwiftUIOnly) public import OpenSwiftUICore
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

/// Makes the context menu for a click that nothing inside a scroll view took.
typealias ViewportMenuProvider = @MainActor (NSEvent, NSView, EnvironmentValues) -> NSMenu?

private struct ViewportMenuKey: EnvironmentKey {
    static var defaultValue: ViewportMenuProvider? { nil }
}

extension EnvironmentValues {
    var viewportMenu: ViewportMenuProvider? {
        get { self[ViewportMenuKey.self] }
        set { self[ViewportMenuKey.self] = newValue }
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
        if #available(OpenSwiftUI_v4_0, *) {
            ScrollBackgroundContainer(content: content, axes: axes, showsIndicators: showsIndicators)
        } else {
            AppKitScrollView(content: content, axes: axes, showsIndicators: showsIndicators)
        }
    }
}

@available(OpenSwiftUI_v4_0, *)
private struct ScrollBackgroundContainer<Content: View>: View {
    @Environment(\.scrollContentBackgroundVisibility) private var visibility
    @Environment(\.scrollContentBackgroundStyle) private var backgroundStyle
    var content: Content
    var axes: Axis.Set
    var showsIndicators: Bool

    var body: some View {
        AppKitScrollView(content: content, axes: axes, showsIndicators: showsIndicators)
            .background(alignment: .center) {
                if visibility != .hidden, let backgroundStyle {
                    Rectangle().fill(backgroundStyle)
                }
            }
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
        viewport.ignoringScrolls { apply(to: viewport, environment: environment) }
    }

    private func apply(to viewport: ScrollViewport<Content>, environment: EnvironmentValues) {
        var hosted = environment
        hosted.enclosingScrollViewport = ScrollAnchorViewportReference(viewport)
        // A scroll view inside must not show this one's menu.
        hosted.viewportMenu = nil
        // The content has scroll views of its own.
        hosted.defaultScrollAnchor = nil
        // GUESS: scroll views inside this one do not add the same margins again.
        hosted.contentMargins = ContentMargins()
        // Scroll views inside this one inherit the behavior only for the axes this one does not scroll.
        if axes.contains(.horizontal) { hosted.scrollBounceBehavior.horizontal = .init() }
        if axes.contains(.vertical) { hosted.scrollBounceBehavior.vertical = .init() }
        environment.scrollAnchorRegistry?.add(viewport)
        viewport.registry = environment.scrollAnchorRegistry
        viewport.defaultAnchor = environment.defaultScrollAnchor
        viewport.host.environmentOverride = hosted
        viewport.menuProvider = environment.viewportMenu.map { menu in
            { event, view in menu(event, view, hosted) }
        }
        viewport.flashesIndicatorsOnAppear = environment.flashScrollIndicatorsOnAppear
        viewport.bounceBehavior = environment.scrollBounceBehavior
        viewport.axes = axes
        viewport.hasHorizontalScroller = showsIndicators && axes.contains(.horizontal)
        viewport.hasVerticalScroller = showsIndicators && axes.contains(.vertical)
        viewport.allowsScrolling = environment.scrollInputEnabled
        let margins = environment.contentMargins
        viewport.documentMargins = margins.contentInsets(layoutDirection: environment.layoutDirection)
        viewport.scrollerInsets = margins.indicatorInsets(layoutDirection: environment.layoutDirection)
        if #available(OpenSwiftUI_v4_0, *) {
            let current = viewport.drawsBackground
            let visible = environment.scrollContentBackgroundVisibility == .visible
                && environment.scrollContentBackgroundStyle == nil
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
    weak var viewport: ScrollViewport<Content>?
    var didLayout: (() -> Void)?

    override func layout() {
        super.layout()
        // `layout()` is not isolated in the Darling SDK.
        MainActor.assumeIsolated { didLayout?() }
    }

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        viewport?.contentNeedsLayout()
    }
}

@available(OpenSwiftUI_v1_0, *)
private final class ScrollViewport<Content: View>: NSScrollView, ScrollAnchorViewport {
    let host: ScrollDocumentHost<Content>
    var axes: Axis.Set = .vertical
    /// The space between the edges of the document and the content.
    var documentMargins = NSEdgeInsets()
    var bounceBehavior = ScrollBounceBehaviors()
    private let clip = ScrollClipView(frame: .zero)
    private let document = ScrollDocumentView(frame: .zero)
    private var didFlashIndicators = false
    private var isLayingOutDocument = false
    var menuProvider: (@MainActor (NSEvent, NSView) -> NSMenu?)?
    weak var registry: ScrollAnchorRegistry?
    var defaultAnchor: UnitPoint?
    // Until something scrolls away from it.
    private var isAtDefaultAnchor = true
    // AppKit also scrolls when sizes change.
    private var isLayingOut = false
    // What was last asked for, and the sizes it was asked for with.
    private var lastScroll: (offset: CGPoint, content: CGSize, visible: CGSize)?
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
        host.didLayout = { [weak self] in self?.registry?.viewportDidLayout() }
        clip.observeScrolling()
        clip.didScroll = { [unowned self] in
            // AppKit also scrolls when an update configures the view.
            guard !isLayingOut, !GraphHost.isUpdating else { return }
            isAtDefaultAnchor = clip.bounds.origin == defaultOffset
            lastScroll = nil
            registry?.viewportDidScroll(self)
        }
    }

    /// The offset that shows the content at the default anchor.
    private var defaultOffset: CGPoint {
        let anchor = defaultAnchor ?? .topLeading
        return CGPoint(
            x: (anchor.x * (document.frame.width - clip.bounds.width)).rounded(),
            y: (anchor.y * (document.frame.height - clip.bounds.height)).rounded()
        )
    }

    override func setFrameSize(_ newSize: NSSize) {
        let wasLayingOut = isLayingOut
        isLayingOut = true
        defer { isLayingOut = wasLayingOut }
        super.setFrameSize(newSize)
    }

    required init?(coder: NSCoder) { return nil }

    /// Runs `body`, whose moves of the content are not the user's.
    func ignoringScrolls(_ body: () -> Void) {
        clip.ignoringScrolls(body)
    }

    override func tile() {
        ignoringScrolls { super.tile() }
    }

    /// The size of the content with its margins.
    private func measure(width: CGFloat?, height: CGFloat?) -> CGSize {
        let horizontal = documentMargins.left + documentMargins.right
        let vertical = documentMargins.top + documentMargins.bottom
        let content = host.sizeThatFits(_ProposedSize(
            width: axes.contains(.horizontal) ? nil : width.map { max(0, $0 - horizontal) },
            height: axes.contains(.vertical) ? nil : height.map { max(0, $0 - vertical) }
        ))
        return CGSize(width: content.width + horizontal, height: content.height + vertical)
    }

    func viewportSize(width: CGFloat?, height: CGFloat?) -> CGSize {
        let proposedWidth = width.flatMap { $0.isFinite ? $0 : nil }
        let proposedHeight = height.flatMap { $0.isFinite ? $0 : nil }
        // The parent asks before the first layout, and before layout() after a resize.
        let known = host.visibleContainerSize
        host.visibleContainerSize = CGSize(
            width: proposedWidth ?? known?.width ?? 0,
            height: proposedHeight ?? known?.height ?? 0
        )
        defer {
            // Measuring does not change what is on screen.
            if let known { host.visibleContainerSize = known }
        }
        let measured = measure(
            width: proposedWidth,
            height: proposedHeight
        )
        // An infinite proposal asks for the maximum size, which is unbounded.
        return CGSize(width: width ?? measured.width, height: height ?? measured.height)
    }

    override func layout() {
        isLayingOut = true
        defer { isLayingOut = false }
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
        if defaultAnchor != nil, isAtDefaultAnchor, clip.bounds.origin != defaultOffset {
            clip.scrollProgrammatically(to: defaultOffset)
            reflectScrolledClipView(clip)
            lastScroll = nil
        }
        flashIndicatorsAfterLayout()
        registry?.viewportDidLayout()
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

    func contentNeedsLayout() {
        guard !isLayingOutDocument else { return }
        needsLayout = true
    }

    private func layoutDocument(in visible: CGSize) -> Bool {
        isLayingOutDocument = true
        defer { isLayingOutDocument = false }
        host.visibleContainerSize = visible
        let measured = measure(width: visible.width, height: visible.height)
        let contentSize = CGSize(
            width: axes.contains(.horizontal) && measured.width.isFinite ? max(0, measured.width) : visible.width,
            height: axes.contains(.vertical) && measured.height.isFinite ? max(0, measured.height) : visible.height
        )
        let hostFrame = CGRect(
            x: documentMargins.left,
            y: documentMargins.top,
            width: max(0, contentSize.width - documentMargins.left - documentMargins.right),
            height: max(0, contentSize.height - documentMargins.top - documentMargins.bottom)
        )
        if host.frame != hostFrame {
            host.frame = hostFrame
        }
        horizontalScrollElasticity = !axes.contains(.horizontal) ? .automatic : bounceBehavior.horizontal
            .elasticity(contentLength: contentSize.width, visibleLength: visible.width)
        verticalScrollElasticity = !axes.contains(.vertical) ? .automatic : bounceBehavior.vertical
            .elasticity(contentLength: contentSize.height, visibleLength: visible.height)
        let documentSize = CGSize(
            width: max(visible.width, contentSize.width),
            height: max(visible.height, contentSize.height)
        )
        let alignment = defaultAnchor ?? .topLeading
        let hostOrigin = CGPoint(
            x: documentMargins.left + (alignment.x * (documentSize.width - contentSize.width)).rounded(),
            y: documentMargins.top + (alignment.y * (documentSize.height - contentSize.height)).rounded()
        )
        if host.frame.origin != hostOrigin {
            host.setFrameOrigin(hostOrigin)
        }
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
        let clamped = ScrollAnchorRegistry.clampedContentOffset(
            offset, visibleSize: clip.bounds.size, contentSize: document.frame.size
        )
        // Rounded as `defaultOffset` is, because AppKit may not stop at a fraction of a point.
        let target = CGPoint(x: clamped.x.rounded(), y: clamped.y.rounded())
        let request = (offset: target, content: document.frame.size, visible: clip.bounds.size)
        // A held position comes back after each layout. Asking again with unchanged sizes, also when AppKit
        // stopped elsewhere, or moving nowhere would ask for another layout without end.
        if target != clip.bounds.origin, lastScroll.map({ $0 != request }) ?? true {
            clip.scrollProgrammatically(to: target)
            reflectScrolledClipView(clip)
        }
        lastScroll = request
        isAtDefaultAnchor = clip.bounds.origin == defaultOffset
    }

    var visibleContentRect: CGRect { clip.bounds }

    override func reflectScrolledClipView(_ clipView: NSClipView) {
        super.reflectScrolledClipView(clipView)
        if !allowsScrolling {
            horizontalScroller?.isEnabled = false
            verticalScroller?.isEnabled = false
        }
    }

    // A click that no view inside takes comes up to here, from rows and from
    // empty space.
    @preconcurrency
    @MainActor
    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?(event, self) ?? super.menu(for: event)
    }

    // macOS asks for the menu on a Control click by itself; cocotron does not.
    #if OPENSWIFTUI_DARLING
    @preconcurrency
    @MainActor
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control), let menu = menu(for: event) {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        } else {
            super.mouseDown(with: event)
        }
    }
    #endif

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
    var didScroll: (() -> Void)?

    private var lastOrigin = CGPoint.zero
    private var isScrollingProgrammatically = false

    // Not every user scroll goes through `scroll(to:)`, but all of them move the bounds.
    func observeScrolling() {
        postsBoundsChangedNotifications = true
        // By name, as the Darling SDK may not import the constant.
        NotificationCenter.default.addObserver(
            self, selector: #selector(boundsDidMove(_:)),
            name: Notification.Name("NSViewBoundsDidChangeNotification"), object: self
        )
    }

    @objc private func boundsDidMove(_ notification: Notification) {
        guard bounds.origin != lastOrigin else { return }
        lastOrigin = bounds.origin
        if !isScrollingProgrammatically {
            didScroll?()
        }
    }

    override func scroll(to point: NSPoint) {
        super.scroll(to: allowsScrolling ? point : bounds.origin)
    }

    // Darling's NSClipView has no insets.
    #if !OPENSWIFTUI_DARLING
    override var contentInsets: NSEdgeInsets {
        get { super.contentInsets }
        set { ignoringScrolls { super.contentInsets = newValue } }
    }
    #endif

    func ignoringScrolls(_ body: () -> Void) {
        let wasScrolling = isScrollingProgrammatically
        isScrollingProgrammatically = true
        defer { isScrollingProgrammatically = wasScrolling }
        body()
    }

    // `scrollDisabled` only limits the user.
    func scrollProgrammatically(to point: NSPoint) {
        ignoringScrolls { super.scroll(to: point) }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
#endif
