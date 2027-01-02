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

private struct DefaultScrollAnchorKey: EnvironmentKey {
    static let defaultValue: UnitPoint? = nil
}

extension EnvironmentValues {
    fileprivate var defaultScrollAnchor: UnitPoint? {
        get { self[DefaultScrollAnchorKey.self] }
        set { self[DefaultScrollAnchorKey.self] = newValue }
    }
}

extension View {
    /// Flashes visible scroll indicators when a scrollable descendant appears.
    @available(OpenSwiftUI_v5_0, *)
    nonisolated public func scrollIndicatorsFlash(onAppear: Bool) -> some View {
        environment(\.flashScrollIndicatorsOnAppear, onAppear)
    }

    /// Sets where the content of a scroll view is first scrolled to.
    @available(OpenSwiftUI_v5_0, *)
    nonisolated public func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View {
        environment(\.defaultScrollAnchor, anchor)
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
    @Environment(\.isHostedByCALayer) private var isHostedByCALayer
    var content: Content
    var axes: Axis.Set
    var showsIndicators: Bool

    var body: some View {
        viewport
            .background(alignment: .center) {
                if visibility != .hidden, let backgroundStyle {
                    Rectangle().fill(backgroundStyle)
                }
            }
    }

    @ViewBuilder
    private var viewport: some View {
        if isHostedByCALayer {
            LayerScrollViewport(axes: axes, content: content)
        } else {
            AppKitScrollView(content: content, axes: axes, showsIndicators: showsIndicators)
        }
    }
}

private final class LayerScrollController {
    weak var registry: LayerScrollRegistry?
    var axes: Axis.Set = .vertical
    var allowsScrolling: Bool = true
    var viewportFrame: CGRect = .zero
    var viewportSize: CGSize = .zero
    var contentSize: CGSize = .zero
    var offset: CGSize = .zero
    var applyOffset: ((CGSize) -> Void)?

    func clamped(_ candidate: CGSize) -> CGSize {
        let maxX = axes.contains(.horizontal) ? max(0, contentSize.width - viewportSize.width) : 0
        let maxY = axes.contains(.vertical) ? max(0, contentSize.height - viewportSize.height) : 0
        return CGSize(
            width: min(max(0, candidate.width), maxX),
            height: min(max(0, candidate.height), maxY)
        )
    }

    func reclampIfNeeded() {
        let next = clamped(offset)
        guard next != offset else { return }
        offset = next
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.applyOffset?(self.offset)
        }
    }

    func syncRegistration(in registry: LayerScrollRegistry?) {
        if let old = self.registry, old !== registry {
            old.remove(id: ObjectIdentifier(self))
        }
        self.registry = registry
        guard let registry else { return }
        registry.update(id: ObjectIdentifier(self), frame: viewportFrame) { [weak self] delta in
            guard let self, self.allowsScrolling else { return false }
            let next = self.clamped(CGSize(
                width: self.offset.width - delta.width,
                height: self.offset.height - delta.height
            ))
            guard next != self.offset else { return false }
            self.offset = next
            self.applyOffset?(next)
            return true
        }
    }

    func unregister() {
        registry?.remove(id: ObjectIdentifier(self))
        registry = nil
        applyOffset = nil
    }

    deinit {
        registry?.remove(id: ObjectIdentifier(self))
    }
}

@available(OpenSwiftUI_v4_0, *)
private struct LayerScrollViewport<Content: View>: View {
    @Environment(\.layerScrollRegistry) private var registry
    @Environment(\.scrollInputEnabled) private var scrollInputEnabled
    @State private var offset: CGSize = .zero
    @State private var controller = LayerScrollController()
    var axes: Axis.Set
    var content: Content

    private var start: Alignment {
        Alignment(
            horizontal: axes.contains(.horizontal) ? .leading : .center,
            vertical: axes.contains(.vertical) ? .top : .center
        )
    }

    var body: some View {
        let activeOffset = controller.clamped(offset)
        let offsetBinding = $offset
        VStack { content }
            .fixedSize(horizontal: axes.contains(.horizontal), vertical: axes.contains(.vertical))
            .background(
                GeometryReader { proxy -> Color in
                    controller.contentSize = proxy.size
                    controller.reclampIfNeeded()
                    return Color.clear
                }
            )
            .offset(x: -activeOffset.width, y: -activeOffset.height)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: start)
            .background(
                GeometryReader { proxy -> Color in
                    controller.axes = axes
                    controller.allowsScrolling = scrollInputEnabled
                    controller.viewportSize = proxy.size
                    controller.viewportFrame = proxy.frame(in: .global)
                    controller.offset = activeOffset
                    controller.applyOffset = { newOffset in
                        offsetBinding.wrappedValue = newOffset
                    }
                    controller.syncRegistration(in: registry)
                    controller.reclampIfNeeded()
                    return Color.clear
                }
            )
            .clipped()
            // Clipping alone leaves the content beyond the edges open to taps.
            .contentShape(Rectangle())
            .onDisappear {
                controller.unregister()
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
        var contentEnvironment = environment
        contentEnvironment.enclosingScrollViewport = ScrollAnchorViewportReference(viewport)
        // GUESS: scroll views inside this one do not add the same margins again.
        contentEnvironment.contentMargins = ContentMargins()
        // A scroll view inside must not show this one's menu or inherit its default anchor.
        contentEnvironment.viewportMenu = nil
        contentEnvironment.defaultScrollAnchor = nil
        // Scroll views inside this one inherit the behavior only for the axes this one does not scroll.
        if axes.contains(.horizontal) { contentEnvironment.scrollBounceBehavior.horizontal = .init() }
        if axes.contains(.vertical) { contentEnvironment.scrollBounceBehavior.vertical = .init() }
        if axes.contains(.horizontal) { contentEnvironment.scrollIndicatorRoles.horizontal = .automatic }
        if axes.contains(.vertical) { contentEnvironment.scrollIndicatorRoles.vertical = .automatic }
        viewport.host.environmentOverride = contentEnvironment
        viewport.registry = environment.scrollAnchorRegistry
        viewport.registry?.add(viewport)
        viewport.menuProvider = environment.viewportMenu.map { menu in
            { event, view in menu(event, view, contentEnvironment) }
        }
        viewport.flashesIndicatorsOnAppear = environment.flashScrollIndicatorsOnAppear
        viewport.defaultScrollAnchor = environment.defaultScrollAnchor
        viewport.isRightToLeft = environment.layoutDirection == .rightToLeft
        viewport.bounceBehavior = environment.scrollBounceBehavior
        viewport.axes = axes
        let indicators = environment.scrollIndicatorRoles
        viewport.hasHorizontalScroller = axes.contains(.horizontal)
            && indicators.horizontal.hasScroller(automatic: showsIndicators)
        viewport.hasVerticalScroller = axes.contains(.vertical)
            && indicators.vertical.hasScroller(automatic: showsIndicators)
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

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        viewport?.contentNeedsLayout()
    }

    override func layout() {
        // New lines can turn out smaller than expected, and then more of them are visible.
        for _ in 0 ..< 8 {
            super.layout()
            // Darling's NSView does not say that layout runs on the main thread.
            let again = MainActor.assumeIsolated { viewport?.settleLazyContainers() == true }
            guard again else { return }
        }
        DispatchQueue.main.async { [weak self] in
            self?.needsLayout = true
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
private final class ScrollViewport<Content: View>: NSScrollView, ScrollAnchorViewport {
    let host: ScrollDocumentHost<Content>
    var axes: Axis.Set = .vertical
    /// The space between the edges of the document and the content.
    var documentMargins = NSEdgeInsets()
    var bounceBehavior = ScrollBounceBehaviors()
    /// Follows the geometry and the scrolling of the user.
    weak var registry: ScrollAnchorRegistry?
    private var isLayingOut = false
    private let clip = ScrollClipView(frame: .zero)
    private let document = ScrollDocumentView(frame: .zero)
    private var didFlashIndicators = false
    private var isLayingOutDocument = false
    private var isSettlingLazyContainers = false
    private var didApplyDefaultScrollAnchor = false
    var defaultScrollAnchor: UnitPoint?
    var isRightToLeft = false
    var menuProvider: (@MainActor (NSEvent, NSView) -> NSMenu?)?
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
        // Darling's header declares the name as a string. Swift 6.3.3 aborts there on Notification.Name in a variable.
        #if OPENSWIFTUI_DARLING
        let didLiveScroll = NSNotification.Name(rawValue: NSScrollView.didLiveScrollNotification)
        #else
        let didLiveScroll = NSScrollView.didLiveScrollNotification
        #endif
        NotificationCenter.default.addObserver(
            self, selector: #selector(userDidScroll(_:)), name: didLiveScroll, object: self
        )
    }

    required init?(coder: NSCoder) { return nil }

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

    /// What containerRelativeFrame measures against.
    // GUESS: the content margins are not part of the container, so that a child as wide as it fits between them.
    private func containerSize(width: CGFloat, height: CGFloat) -> CGSize {
        CGSize(
            width: max(0, width - documentMargins.left - documentMargins.right),
            height: max(0, height - documentMargins.top - documentMargins.bottom)
        )
    }

    func viewportSize(width: CGFloat?, height: CGFloat?) -> CGSize {
        let proposedWidth = width.flatMap { $0.isFinite ? $0 : nil }
        let proposedHeight = height.flatMap { $0.isFinite ? $0 : nil }
        // The parent asks before the first layout, and before layout() after a resize.
        let known = host.visibleContainerSize
        let proposed = containerSize(width: proposedWidth ?? 0, height: proposedHeight ?? 0)
        host.visibleContainerSize = CGSize(
            width: proposedWidth == nil ? known?.width ?? 0 : proposed.width,
            height: proposedHeight == nil ? known?.height ?? 0 : proposed.height
        )
        defer {
            // Measuring does not change what is on screen.
            host.visibleContainerSize = known
        }
        let measured = measure(width: proposedWidth, height: proposedHeight)
        // An infinite proposal asks for the maximum size, which is unbounded.
        return CGSize(width: width ?? measured.width, height: height ?? measured.height)
    }

    override func layout() {
        isLayingOut = true
        defer {
            isLayingOut = false
            reportGeometry()
        }
        super.layout()
        layoutDocumentAndScrollers()
        makeVisibleChildren()
        applyDefaultScrollAnchorIfNeeded()
        flashIndicatorsAfterLayout()
    }

    private func applyDefaultScrollAnchorIfNeeded() {
        guard !didApplyDefaultScrollAnchor, let anchor = defaultScrollAnchor,
              !clip.bounds.isEmpty else { return }
        let maxX = max(0, document.frame.width - clip.bounds.width)
        let maxY = max(0, document.frame.height - clip.bounds.height)
        let hasScrollableRange = (axes.contains(.horizontal) && maxX > 0)
            || (axes.contains(.vertical) && maxY > 0)
        // Wait until content has scrollable extent so empty or async-loaded views still anchor once populated.
        guard hasScrollableRange else { return }
        let effectiveX = isRightToLeft ? (1 - anchor.x) : anchor.x
        let x = axes.contains(.horizontal) ? maxX * effectiveX : clip.bounds.origin.x
        let y = axes.contains(.vertical) ? maxY * anchor.y : clip.bounds.origin.y
        didApplyDefaultScrollAnchor = true
        scroll(toContentOffset: CGPoint(x: x, y: y))
    }

    private func layoutDocumentAndScrollers() {
        let visible = clip.bounds.size
        if layoutDocument(in: visible), hasVerticalScroller || hasHorizontalScroller {
            // A newly visible legacy scroller takes space from the clip view.
            // Without scrollers, tile() is unneeded and resets clip origin on Darling.
            tile()
            let tiled = clip.bounds.size
            if tiled != visible {
                _ = layoutDocument(in: tiled)
            }
        }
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

    /// The margins are not part of the content or the container, so they are no insets either.
    private func reportGeometry() {
        registry?.geometryDidChange(ScrollGeometry(
            contentOffset: clip.bounds.origin,
            contentSize: host.frame.size,
            contentInsets: EdgeInsets(),
            containerSize: containerSize(width: clip.bounds.width, height: clip.bounds.height)
        ), of: self)
    }

    @objc private func userDidScroll(_ notification: Notification) {
        didApplyDefaultScrollAnchor = true
        registry?.userDidScroll(self)
    }

    func contentNeedsLayout() {
        guard !isLayingOutDocument else { return }
        needsLayout = true
    }

    private func contentSize(in visible: CGSize) -> CGSize {
        host.visibleContainerSize = containerSize(width: visible.width, height: visible.height)
        let measured = measure(width: visible.width, height: visible.height)
        return CGSize(
            width: axes.contains(.horizontal) && measured.width.isFinite ? max(0, measured.width) : visible.width,
            height: axes.contains(.vertical) && measured.height.isFinite ? max(0, measured.height) : visible.height
        )
    }

    private func layoutDocument(in visible: CGSize) -> Bool {
        isLayingOutDocument = true
        defer { isLayingOutDocument = false }
        let contentSize = contentSize(in: visible)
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

    /// Makes the lazy containers have what is visible after a layout of the content. Returns whether that takes another one.
    func settleLazyContainers() -> Bool {
        guard host.viewGraph.hasLazyContainers else { return false }
        isSettlingLazyContainers = true
        defer { isSettlingLazyContainers = false }
        // The content is centered in its host, so its lines are only in place once the host has their new size.
        let frame = host.frame
        layoutDocumentAndScrollers()
        host.updateGraph()
        return updateLazyContainers() || host.frame != frame
    }

    private func updateLazyContainers() -> Bool {
        host.viewGraph.updateLazyContainers(visible: clip.bounds.offsetBy(dx: -host.frame.minX, dy: -host.frame.minY))
    }

    /// The same between layouts. A layout of the content that is still to come does it itself.
    private func makeVisibleChildren() {
        if !isLayingOutDocument, !isSettlingLazyContainers, !host.needsLayout, updateLazyContainers() {
            host.needsLayout = true
        }
    }

    override func reflectScrolledClipView(_ clipView: NSClipView) {
        super.reflectScrolledClipView(clipView)
        makeVisibleChildren()
        if !allowsScrolling {
            horizontalScroller?.isEnabled = false
            verticalScroller?.isEnabled = false
        }
        // The sizes are only right after the layout, which reports itself.
        if !isLayingOut, !needsLayout {
            reportGeometry()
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
