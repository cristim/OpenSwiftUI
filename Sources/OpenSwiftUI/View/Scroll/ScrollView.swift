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
        var hosted = environment
        hosted.enclosingScrollViewport = ScrollAnchorViewportReference(viewport)
        // A scroll view inside must not show this one's menu.
        hosted.viewportMenu = nil
        viewport.host.environmentOverride = hosted
        environment.scrollAnchorRegistry?.add(viewport)
        viewport.menuProvider = environment.viewportMenu.map { menu in
            { event, view in menu(event, view, hosted) }
        }
        viewport.flashesIndicatorsOnAppear = environment.flashScrollIndicatorsOnAppear
        viewport.axes = axes
        viewport.hasHorizontalScroller = showsIndicators && axes.contains(.horizontal)
        viewport.hasVerticalScroller = showsIndicators && axes.contains(.vertical)
        viewport.allowsScrolling = environment.scrollInputEnabled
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
        super.layout()
        viewport?.contentDidLayout()
    }
}

@available(OpenSwiftUI_v1_0, *)
private final class ScrollViewport<Content: View>: NSScrollView, ScrollAnchorViewport {
    let host: ScrollDocumentHost<Content>
    var axes: Axis.Set = .vertical
    private let clip = ScrollClipView(frame: .zero)
    private let document = ScrollDocumentView(frame: .zero)
    private var didFlashIndicators = false
    private var isLayingOutDocument = false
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
    }

    required init?(coder: NSCoder) { return nil }

    private func measure(width: CGFloat?, height: CGFloat?) -> CGSize {
        host.sizeThatFits(_ProposedSize(
            width: axes.contains(.horizontal) ? nil : width,
            height: axes.contains(.vertical) ? nil : height
        ))
    }

    func viewportSize(width: CGFloat?, height: CGFloat?) -> CGSize {
        let measured = measure(
            width: width.flatMap { $0.isFinite ? $0 : nil },
            height: height.flatMap { $0.isFinite ? $0 : nil }
        )
        // An infinite proposal asks for the maximum size, which is unbounded.
        return CGSize(width: width ?? measured.width, height: height ?? measured.height)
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

    func contentNeedsLayout() {
        guard !isLayingOutDocument else { return }
        needsLayout = true
    }

    func contentDidLayout() {
        guard !isLayingOutDocument, !clip.bounds.isEmpty else { return }
        if host.frame.size != contentSize(in: clip.bounds.size) {
            needsLayout = true
        }
    }

    private func contentSize(in visible: CGSize) -> CGSize {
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
        if host.frame.size != contentSize {
            host.setFrameSize(contentSize)
        }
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
