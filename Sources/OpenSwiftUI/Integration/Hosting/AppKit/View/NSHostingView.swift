//
//  NSHostingView.swift
//  OpenSwiftUI
//
//  Audited for 6.0.87
//  Status: WIP
//  ID: 32B6F54841135BB466A5C1362EB89D05 (SwiftUI)

#if os(macOS)
public import Foundation
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
public import OpenSwiftUICore
public import AppKit
import OpenSwiftUI_SPI
import COpenSwiftUI

/// An AppKit view that hosts a OpenSwiftUI view hierarchy.
///
/// You use `NSHostingView` objects to integrate OpenSwiftUI views into your
/// AppKit view hierarchies. A hosting view is an
/// [NSView](https://developer.apple.com/documentation/AppKit/NSView) object that manages a single
/// OpenSwiftUI view, which may itself contain other OpenSwiftUI views. Because it is an
/// [NSView](https://developer.apple.com/documentation/AppKit/NSView) object, you can integrate it
/// into your existing AppKit view hierarchies to implement portions of your UI.
/// For example, you can use a hosting view to implement a custom control.
///
/// A hosting view acts as a bridge between your OpenSwiftUI views and your AppKit
/// interface. During layout, the hosting view reports the content size
/// preferences of your OpenSwiftUI views back to the AppKit layout system so that
/// it can size the view appropriately. The hosting view also coordinates event
/// delivery.
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
open class NSHostingView<Content>: NSView, NSUserInterfaceValidations, XcodeViewDebugDataProvider, AccessibilityFocusHost where Content: View {
    @MainActor var accessibilityTree: AccessibilityAttachment.Tree {
        preferenceValue(AccessibilityAttachment.Key.self)
    }

    open override func accessibilityChildren() -> [Any]? {
        let platformChildren = super.accessibilityChildren()
        guard let window else { return platformChildren }
        let tree = preferenceValue(AccessibilityAttachment.Key.self)
        let elements = makeAccessibilityElements(in: tree.merged(), window: window, parent: self)
        guard !elements.isEmpty else { return platformChildren }
        return (platformChildren ?? []) + elements
    }

    private func makeAccessibilityElements(
        in tree: AccessibilityAttachment.Tree,
        window: NSWindow,
        parent: AnyObject
    ) -> [NSAccessibilityElement] {
        switch tree {
        case .empty:
            return []
        case let .branch(children):
            return children.flatMap { makeAccessibilityElements(in: $0, window: window, parent: parent) }
        case let .attachment(attachment, child):
            guard !attachment.isHidden else { return [] }
            guard let frame = attachment.frame, attachment.needsElement else {
                return makeAccessibilityElements(in: child, window: window, parent: parent)
            }
            var attachment = attachment
            if attachment.behavior == .combine {
                attachment = attachment.combined(with: child.combinableAttachments)
                // Children that say nothing must not leave an empty group behind.
                guard attachment.hasContent else { return [] }
            }
            let element = AccessibilityViewElement(attachment)
            let customActions = attachment.actions.compactMap { action -> NSAccessibilityCustomAction? in
                guard case let .verbatim(name) = action.name else { return nil }
                #if OPENSWIFTUI_DARLING
                return NSAccessibilityCustomAction(name: name) { _ in
                    action.handler()
                    return true
                }
                #else
                return NSAccessibilityCustomAction(name: name) {
                    action.handler()
                    return true
                }
                #endif
            }
            if !customActions.isEmpty {
                element.setAccessibilityCustomActions(customActions)
            }
            #if OPENSWIFTUI_DARLING
            element.setAccessibilityRole(attachment.role?.rawValue ?? "AXGroup")
            #else
            element.setAccessibilityRole(attachment.role ?? .group)
            #endif
            element.setAccessibilityElement(true)
            if let identifier = attachment.identifier {
                element.setAccessibilityIdentifier(identifier)
            }
            if case let .verbatim(label) = attachment.label {
                element.setAccessibilityLabel(label)
            }
            if case let .verbatim(hint) = attachment.hint {
                element.setAccessibilityHelp(hint)
            }
            if case let .verbatim(value) = attachment.value {
                element.setAccessibilityValue(value)
            }
            element.setAccessibilityParent(parent)
            var windowFrame = frame
            if _SemanticFeature_v3.isEnabled {
                // The global space counts down from the top of the window, window coordinates up from its bottom.
                windowFrame.origin.y = window.frame.height - frame.maxY
            }
            element.setAccessibilityFrame(window.convertToScreen(windowFrame))
            if attachment.behavior != .ignore, attachment.behavior != .combine {
                let children = makeAccessibilityElements(in: child, window: window, parent: element)
                element.setAccessibilityChildren(children)
            }
            return [element]
        }
    }

    private var observedProposal: _ProposedSize?
    private var lastSizeChangeFrame = 0.0
    private var sizeChangeTimer: Timer?

    /// The options for how the hosting view creates and updates constraints
    /// based on the size of its OpenSwiftUI content.
    ///
    /// NSHostingView can create minimum, maximum, and ideal (content size)
    /// constraints that are derived from its OpenSwiftUI view content. These
    /// constraints are only created when Auto Layout constraints are otherwise
    /// being used in the containing window.
    ///
    /// If the NSHostingView is set as the `contentView` of an `NSWindow`, it
    /// will also update the window's `contentMinSize` and `contentMaxSize`
    /// based on the minimum and maximum size of its OpenSwiftUI content.
    ///
    /// `sizingOptions` defaults to `.standardBounds` (which includes
    /// `minSize`, `intrinsicContentSize`, and `maxSize`), but can be set to an
    /// explicit value to control this behavior. For instance, setting a value
    /// of `.minSize` will only create the constraints necessary to maintain the
    /// minimum size of the OpenSwiftUI content, or setting a value of `[]` will
    /// create no constraints at all.
    ///
    /// If a use case can make assumptions about the size of the `NSHostingView`
    /// relative to its displayed content, such as the always being displayed in
    /// a fixed frame, setting this to a value with fewer options can improve
    /// performance as it reduces the amount of layout measurements that need to
    /// be performed. If an `NSHostingView` has a `frame` that is smaller or
    /// larger than that required to display its OpenSwiftUI content, the content
    /// will be centered within that frame.
    public var sizingOptions: NSHostingSizingOptions = .standardBounds {
        didSet {
            guard sizingOptions != oldValue else { return }
            needsUpdateConstraints = true
            invalidateIntrinsicContentSize()
        }
    }

    /// The safe area regions that this view controller adds to its view.
    ///
    /// The default value is ``SafeAreaRegions.all``.
    public var safeAreaRegions: SafeAreaRegions = .all {
        didSet {
            guard safeAreaRegions != oldValue else { return }
            needsUpdateConstraints = true
            invalidateIntrinsicContentSize()
        }
    }

    /// The options for which aspects of the window will be managed by this
    /// hosting view.
    ///
    /// `NSHostingView` will populate certain aspects of its associated
    /// window, depending on which options are specified.
    ///
    /// For example, a hosting view can manage its window's toolbar by including
    /// the `.toolbars` option:
    ///
    ///     struct RootView: View {
    ///         var body: some View {
    ///             ContentView()
    ///                 .toolbar {
    ///                     MyToolbarContent()
    ///                 }
    ///         }
    ///     }
    ///
    ///     let view = NSHostingView(rootView: RootView())
    ///     view.sceneBridgingOptions = [.toolbars]
    ///
    /// When this hosting view is set as the `contentView` for a window, the
    /// default value for this property will be `.all`, which includes the
    /// options for `.toolbars` and `.title`. Otherwise, the default value is
    /// `[]`.
    public var sceneBridgingOptions: NSHostingSceneBridgingOptions {
        get { configuredSceneBridgingOptions ?? (window?.contentView === self ? .all : []) }
        set {
            configuredSceneBridgingOptions = newValue
            scheduleWindowRefresh()
        }
    }

    private var configuredSceneBridgingOptions: NSHostingSceneBridgingOptions?
    private var appKitToolbarBridge: AppKitToolbarBridge?
    private var observesToolbarPreference = false
    private var appKitTitleBridge: AppKitTitleBridge?
    private var observesTitlePreference = false
    private var windowRefreshPending = false

    private var _rootView: Content

    package final let viewGraph: ViewGraph

    package let eventBindingManager = EventBindingManager()

    private var interpretingKeyEvent = false

    private var handledKeyEvent = false

    private var currentResponderCommands = ResponderCommandsKey.defaultValue

    private lazy var _forwardingTarget = _TSHostingViewInvocationTarget { [weak self] selector in
        if let action = self?.responderAction(for: selector) {
            self?.handledKeyEvent = true
            action.perform()
        }
    }

    private var hitTestEventMonitor: Any?

    private var geometryChangeRegistrationPhase: HostingViewGeometryRegistrationPhase = .unregistered

    private var geometryChangeObserver: Any?

    private let contextMenu = PresentedContextMenu()

    private lazy var eventBindingSource = BindingSource(hostingView: self)

    private lazy var eventBridge = AppKitEventBindingBridge(
        hostingViewBindingSource: eventBindingSource,
        eventBindingManager: eventBindingManager
    )

    private final class BindingSource: EventBindingSource {
        weak var hostingView: NSHostingView?

        init(hostingView: NSHostingView) {
            self.hostingView = hostingView
        }

        func attach(to eventBridge: EventBindingBridge) {
            preconditionFailure("Event bridge is already attached.")
        }

        func didBind(to newBinding: EventBinding, id: EventID, in eventBridge: EventBindingBridge) {
            guard GestureRecognizerBasedEvents.isEnabled, eventBridge === self else {
                return
            }
            hostingView?.didBind(to: newBinding)
        }

        func didRequestHoverUpdate(in eventBridge: EventBindingBridge) {
            guard GestureRecognizerBasedEvents.isEnabled, eventBridge === self else {
                return
            }
            hostingView?.didRequestHoverUpdate()
        }
    }

    private func didBind(to newBinding: EventBinding) {
        // TODO: FocusBridge
        _openSwiftUIUnimplementedWarning()
    }

    private func didRequestHoverUpdate() {
        // TODO: hover
        _openSwiftUIUnimplementedWarning()
    }

    package final let renderer = DisplayList.ViewRenderer(platform: .init(definition: NSViewPlatformViewDefinition.self))

    package var currentTimestamp: Time = .zero

    package var propertiesNeedingUpdate: ViewRendererHostProperties = .all

    package var renderingPhase: ViewRenderingPhase = .none

    package var isHiddenForReuse: Bool = false {
        didSet {
            updateRemovedState()
        }
    }

    private var cachedIntrinsicContentSize = CGSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)

    private var displayLink: DisplayLink?

    package var externalUpdateCount: Int = .zero

    private var canAdvanceTimeAutomatically = true

    private var needsDeferredUpdate = false

    package var updateTimer: Timer?

    package var lastUpdateTime: Time = .zero

    package var nextTimerTime: Time?

    private var isFrameUpdatePending = false

    private var isPerformingLayout: Bool {
        if renderingPhase == .rendering {
            return true
        }
        return externalUpdateCount > 0
    }

    final override public var isFlipped: Bool { true }

    open override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        MainActor.assumeIsolated { DropRouter.update(in: self, sender) }
    }

    open override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        MainActor.assumeIsolated { DropRouter.update(in: self, sender) }
    }

    open override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        MainActor.assumeIsolated { DropRouter.exit(in: self, sender) }
    }

    open override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        MainActor.assumeIsolated { DropRouter.perform(in: self, sender) }
    }

    open override class var requiresConstraintBasedLayout: Bool { true }

    open override var layerContentsRedrawPolicy: NSView.LayerContentsRedrawPolicy {
        set { }
        get { .duringViewResize }
    }

    open override var intrinsicContentSize: NSSize {
        guard sizingOptions.contains(.intrinsicContentSize),
              !checkForReentrantLayout()
        else {
            return cachedIntrinsicContentSize
        }

        var size = idealSize()
        let pixelLength = convertFromBacking(CGSize(width: 1, height: 1))
        size.width = size.width.rounded(.up, toMultipleOf: pixelLength.width)
        size.height = size.height.rounded(.up, toMultipleOf: pixelLength.height)

        if size.width == 0 || size.height == 0 {
            let minSize = self.minSize()
            let maxSize = self.maxSize()
            if maxSize.width >= 2777777.0 && minSize.width == 0 && size.width == 0 {
                size.width = NSView.noIntrinsicMetric
            }
            if maxSize.height >= 2777777.0 && minSize.height == 0 && size.height == 0 {
                size.height = NSView.noIntrinsicMetric
            }
        }

        cachedIntrinsicContentSize = size
        return cachedIntrinsicContentSize
    }

    private func _layoutSizeThatFits(_ size: CGSize, fixedAxes: UInt) -> CGSize {
        guard sizingOptions.contains(.intrinsicContentSize),
              !checkForReentrantLayout()
        else {
            return cachedIntrinsicContentSize
        }

        let maxValue = 2777777.0
        let fittingSize = sizeThatFits(.init(
            width: size.width >= maxValue ? nil : size.width,
            height: size.height >= maxValue ? nil : size.height
        ))

        let pixelLength = convertFromBacking(CGSize(width: 1, height: 1))
        let result = fittingSize.rounded(.up, toMultipleOf: pixelLength.width)

        cachedIntrinsicContentSize = result
        return result
    }

    private var _axesForDerivingIntrinsicContentSizeFromLayoutSize: UInt {
        sizingOptions.contains(.intrinsicContentSize) ? 3 : 0
    }

    /// Creates a hosting view object that wraps the specified OpenSwiftUI view.
    ///
    /// - Parameter rootView: The root view of the OpenSwiftUI view hierarchy that
    ///   you want to manage using this hosting view.
    public required init(rootView: Content) {
        self._rootView = rootView
        // TODO
        Update.begin()
        self.viewGraph = ViewGraph(
            rootViewType: ModifiedContent<Content, HitTestBindingModifier>.self
        )
        // TODO
        super.init(frame: .zero)
        finishInitialization()
    }

    /// Creates a hosting view object from an archive, showing the specified OpenSwiftUI view.
    ///
    /// The archive supplies the state of the view itself; the view hierarchy is never archived.
    ///
    /// - Parameters:
    ///   - aDecoder: The decoder that holds the archived view.
    ///   - rootView: The root view of the OpenSwiftUI view hierarchy that
    ///     you want to manage using this hosting view.
    public init?(coder aDecoder: NSCoder, rootView: Content) {
        self._rootView = rootView
        self.viewGraph = Update.locked {
            ViewGraph(rootViewType: ModifiedContent<Content, HitTestBindingModifier>.self)
        }
        super.init(coder: aDecoder)
        // Begins only now: a decoding failure above must not leave an update open.
        Update.begin()
        finishInitialization()
    }

    // The part of initialization that follows the superclass's; the caller has begun an update, which ends here.
    private func finishInitialization() {
        initializeViewGraph()
        viewGraph.append(feature: FocusedValuesFeature(graph: viewGraph))
        viewGraph.append(feature: TextLabelAccessibilityFeature())
        // Connect before the first render: a later change rebuilds the graph.
        if let bridge = RepresentableContextValues.current?.preferenceBridge {
            viewGraph.preferenceBridge = bridge
        }
        // TODO
        clipsToBounds = false
        // TODO
        wantsLayer = true
        // TODO
        renderer.host = self
        viewGraph.addPreference(ResponderCommandsKey.self)
        eventBindingManager.host = self
        if GestureRecognizerBasedEvents.isEnabled {
            eventBindingManager.delegate = eventBridge
            addGestureRecognizer(eventBridge.recognizer)
        } else {
            eventBindingManager.delegate = self
        }
        HostingViewRegistry.shared.add(self)
        if _eventDebugTriggers.contains(.hitTest) {
            hitTestEventMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                guard let self, event.window === self.window else {
                    return event
                }
                guard sequence(first: self as NSView, next: { $0.superview })
                    .dropFirst().first(ofType: HostingViewProtocol.self) == nil else {
                    return event
                }
                let point = self.convert(event.locationInWindow, from: nil)
                self.printHitTest(point)
                return event
            }
        }
        Update.end()
        // TODO
        setNeedsUpdate()
    }

    /// Creates a hosting view object from the contents of the specified
    /// archive.
    ///
    /// The default implementation of this method throws an exception. Use the
    /// ``NSHostingView/init(rootView:)`` method to create your hosting view
    /// instead.
    ///
    /// - Parameter coder: The decoder to use during initialization.
    @available(*, unavailable)
    public dynamic required init?(coder aDecoder: NSCoder) {
        preconditionFailure("init(coder:) has not been implemented")
    }

    deinit {
        updateRemovedState()
        // TODO
        HostingViewRegistry.shared.remove(self)
        if let hitTestEventMonitor {
            NSEvent.removeMonitor(hitTestEventMonitor)
        }
    }

    /// The renderer configuration of the hosting view.
    public final var _rendererConfiguration: _RendererConfiguration {
        get {
            Update.locked { renderer.configuration }
        }
        set {
            Update.locked { renderer.configuration = newValue }
        }
    }

    /// An optional object representing the current renderer.
    public final var _rendererObject: AnyObject? {
        Update.locked {
            renderer.exportedObject(rootView: self)
        }
    }

    private var isUpdating = false

    private var isUpdatingConstraints = false

    private var isSettingFrameSize = false

    private var isCreatingEnvironment = false

    private static var _presentationTime: Double {
        if let value = CATransaction.value(forKey: "NSHostingViewPresentationTime") as? Double {
            return value
        }
        let time = CACurrentMediaTime()
        CATransaction.setValue(NSNumber(value: time), forKey: "NSHostingViewPresentationTime")
        return time
    }

    @objc
    func _willUpdateConstraintsForSubtree() {
        isUpdatingConstraints = true
        defer { isUpdatingConstraints = false }

        guard needsUpdateConstraints,
              !checkForReentrantLayout() else {
            return
        }

        Update.locked {
            cancelAsyncRendering()
        }

        if canAdvanceTimeAutomatically {
            let time = Time(seconds: Self._presentationTime)
            advanceTime(with: time)
        }

        if translatesAutoresizingMaskIntoConstraints {
            sizeConstraints?.deactivate()
            sizeConstraints = nil
        } else {
            if sizeConstraints == nil {
                sizeConstraints = SizeConstraints()
            }
            sizeConstraints?.update(from: self)
        }
    }

    open override func updateConstraints() {
        _willUpdateConstraintsForSubtree()
        updateWindowContentSizeExtremaIfNecessary()
        viewController?.hostingViewDidUpdateConstraints()
        super.updateConstraints()
    }

    open override func setFrameSize(_ newSize: NSSize) {
        let oldSize = frame.size
        super.setFrameSize(newSize)
        if oldSize != newSize {
            isSettingFrameSize = true
            defer { isSettingFrameSize = false }
            invalidateProperties([.size, .containerSize], mayDeferUpdate: false)
        }
    }

    open override func viewWillMove(toWindow newWindow: NSWindow?) {
        let oldWindow = self.window
        if oldWindow !== newWindow {
            MainActor.assumeIsolated {
                appKitToolbarBridge?.detach()
                appKitTitleBridge?.detach()
            }
        }
        let center = NotificationCenter.default
        
        if let oldWindow {
            center.removeObserver(self, name: NSWindow.didBecomeMainNotification, object: oldWindow)
            center.removeObserver(self, name: NSWindow.didResignMainNotification, object: oldWindow)
            center.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: oldWindow)
            center.removeObserver(self, name: NSWindow.didResignKeyNotification, object: oldWindow)
            // TODO: NSWindowDidOrderOnScreenNotification / NSWindowDidOrderOffScreenNotification (private API)
            center.removeObserver(self, name: NSWindow.willBeginSheetNotification, object: oldWindow)
            center.removeObserver(self, name: NSWindow.didEndSheetNotification, object: oldWindow)
            center.removeObserver(self, name: NSWindow.didChangeScreenNotification, object: oldWindow)
            // TODO: removeObserver for KVO on "showsWindowSharingTitlebarButton"
            removeWindowContentSizeExtremaIfNecessary()
        }
        
        if let newWindow {
            center.addObserver(self, selector: #selector(windowDidChangeMain), name: NSWindow.didBecomeMainNotification, object: newWindow)
            center.addObserver(self, selector: #selector(windowDidChangeMain), name: NSWindow.didResignMainNotification, object: newWindow)
            center.addObserver(self, selector: #selector(windowDidChangeKey), name: NSWindow.didBecomeKeyNotification, object: newWindow)
            center.addObserver(self, selector: #selector(windowDidChangeKey), name: NSWindow.didResignKeyNotification, object: newWindow)
            // TODO: NSWindowDidOrderOnScreenNotification / NSWindowDidOrderOffScreenNotification → windowDidChangeVisibility
            center.addObserver(self, selector: #selector(windowWillBeginSheet), name: NSWindow.willBeginSheetNotification, object: newWindow)
            center.addObserver(self, selector: #selector(windowDidEndSheet), name: NSWindow.didEndSheetNotification, object: newWindow)
            center.addObserver(self, selector: #selector(windowDidChangeScreen), name: NSWindow.didChangeScreenNotification, object: newWindow)
            // TODO: FirstResponderObserver KVO setup
            // TODO: KVO on "showsWindowSharingTitlebarButton"
        }
        invalidateProperties(.environment)
        super.viewWillMove(toWindow: newWindow)
    }

    open override func viewDidChangeBackingProperties() {
        // TODO
        invalidateProperties(.environment)
        needsUpdateConstraints = true
        invalidateIntrinsicContentSize()
    }

    open override func viewDidChangeEffectiveAppearance() {
        if !isCreatingEnvironment {
            invalidateProperties(.environment)
        }
    }

    // With the focus outside the columns the responder chain passes no split view controller.
    // Only the content view looks, so that a nested host does not answer for the window.
    open override func supplementalTarget(forAction action: Selector, sender: Any?) -> Any? {
        if window?.contentView === self, let target = sidebarTarget(forAction: action, in: self) {
            return target
        }
        return super.supplementalTarget(forAction: action, sender: sender)
    }

    open override func viewDidMoveToWindow() {
        Update.begin()
        // TODO: delegate handling
        if window != nil {
            invalidateProperties(.transform)
        } else {
            Update.locked {
                cancelAsyncRendering()
            }
            if GestureRecognizerBasedEvents.isEnabled {
                eventBridge.reset(eventSource: eventBindingSource, resetForwardedEventDispatchers: true)
            } else {
                eventBindingManager.reset(resetForwardedEventDispatchers: true)
            }
        }
        updateRemovedState()
        // TODO: initialInheritedEnvironment / inferredGraphTraits
        super.viewDidMoveToWindow()
        Update.end()
        if window != nil {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                MainActor.assumeIsolated {
                    AppWindowsController.shared?.giveFocusedValues(to: self)
                }
            }
        }
        scheduleWindowRefresh()
    }

    private func scheduleWindowRefresh() {
        guard !windowRefreshPending else { return }
        windowRefreshPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.windowRefreshPending = false
            if #available(OpenSwiftUI_v2_0, *) {
                self.refreshToolbar()
                self.refreshTitle()
            }
        }
    }

    @available(OpenSwiftUI_v2_0, *)
    @MainActor
    private func refreshTitle() {
        let options = sceneBridgingOptions
        let enabled = options.contains(.all) || options.contains(.title)
        let shouldObserve = enabled && window != nil
        if shouldObserve != observesTitlePreference {
            observesTitlePreference = shouldObserve
            Update.ensure {
                if shouldObserve {
                    viewGraph.addPreference(NavigationTitleKey.self)
                    viewGraph.addPreference(NavigationSubtitleKey.self)
                } else {
                    viewGraph.removePreference(NavigationTitleKey.self)
                    viewGraph.removePreference(NavigationSubtitleKey.self)
                }
            }
        }
        guard let window, shouldObserve else {
            appKitTitleBridge?.detach()
            return
        }
        let (storage, subtitle, environment) = Update.ensure {
            updateGraph()
            let values = viewGraph.preferenceValues()
            return (
                values[NavigationTitleKey.self].value,
                values[NavigationSubtitleKey.self].value,
                viewGraph.environment
            )
        }
        if appKitTitleBridge == nil, storage != nil || subtitle != nil {
            appKitTitleBridge = AppKitTitleBridge()
        }
        appKitTitleBridge?.update(
            title: storage?.title?.resolveString(in: environment),
            subtitle: subtitle?.resolveString(in: environment),
            hidesTitle: storage?.titleVisibility == .hidden,
            in: window
        )
    }

    @available(OpenSwiftUI_v2_0, *)
    @MainActor
    private func refreshToolbar() {
        let options = sceneBridgingOptions
        let enabled = options.contains(.all) || options.contains(.toolbars)
        let shouldObserve = enabled && window != nil
        if shouldObserve != observesToolbarPreference {
            observesToolbarPreference = shouldObserve
            Update.ensure {
                if shouldObserve {
                    viewGraph.addPreference(ToolbarPreferenceKey.self)
                } else {
                    viewGraph.removePreference(ToolbarPreferenceKey.self)
                }
            }
        }
        guard let window, shouldObserve else {
            appKitToolbarBridge?.detach()
            return
        }
        let preference = Update.ensure {
            updateGraph()
            return viewGraph.preferenceValues()[ToolbarPreferenceKey.self]
        }
        if appKitToolbarBridge == nil, !preference.value.isEmpty {
            appKitToolbarBridge = AppKitToolbarBridge()
        }
        appKitToolbarBridge?.update(preference.value, seed: preference.seed, in: window)
    }

    open override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        defaultAcceptsFirstMouse(for: event, inherited: viewGraph.environment.allowsWindowActivationEvents) {
            super.acceptsFirstMouse(for: event)
        }
    }

    open override func prepareForReuse() {
        // TODO: Clear the hover-active flag when hover tracking is implemented.
        if GestureRecognizerBasedEvents.isEnabled {
            eventBridge.reset(eventSource: eventBindingSource, resetForwardedEventDispatchers: true)
        } else {
            eventBindingManager.reset(resetForwardedEventDispatchers: true)
        }
    }

    // MARK: - Responder Commands

    open override func keyDown(with event: NSEvent) {
        handledKeyEvent = false
        if !currentResponderCommands.isEmpty {
            interpretingKeyEvent = true
            interpretKeyEvents([event])
            interpretingKeyEvent = false
        }
        if !handledKeyEvent {
            super.keyDown(with: event)
        }
    }

    /// Performs the action of the first control, depth first, whose keyboard shortcut the event is.
    open override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if super.performKeyEquivalent(with: event) {
            return true
        }
        let bindings = preferenceValue(KeyboardShortcutBindingsKey.self)
        guard !bindings.isEmpty else {
            return false
        }
        // A menu that is never shown, so that an event matches a control as it matches a command.
        let target = KeyboardShortcutTarget(bindings: bindings)
        let menu = NSMenu()
        for (index, binding) in bindings.enumerated() {
            menu.addItem(makeMenuItem(
                .item(title: "", shortcut: binding.shortcut, isEnabled: true, action: .perform(binding.action)),
                tag: index, target: target, action: #selector(KeyboardShortcutTarget.performShortcut(_:))
            ))
        }
        return withExtendedLifetime(target) { menu.performKeyEquivalent(with: event) }
    }

    private func responderAction(for selector: Selector?) -> (any CommandAction)? {
        guard let selector else { return nil }
        return currentResponderCommands[selector]
    }

    public func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        // Darling declares the action as a method, not a property.
        #if OPENSWIFTUI_DARLING
        let selector: Selector? = item.action()
        #else
        let selector = item.action
        #endif
        guard let selector else { return false }
        // Other actions NSView implements, as print: does, stay enabled.
        return responderAction(for: selector)?.isValid ?? super.responds(to: selector)
    }

    // NSResponder and NSView in Darling's AppKit do not implement insertText:, so there is
    // nothing to override.
    #if !OPENSWIFTUI_DARLING
    open override func insertText(_ insertString: Any) {
        if !interpretingKeyEvent {
            super.insertText(insertString)
        }
    }
    #endif

    open override func doCommand(by selector: Selector) {
        if interpretingKeyEvent {
            if let action = responderAction(for: selector) {
                handledKeyEvent = true
                action.perform()
            }
        } else {
            super.doCommand(by: selector)
        }
    }

    open override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || responderAction(for: selector) != nil
    }

    open override func forwardingTarget(for selector: Selector!) -> Any? {
        if responderAction(for: selector) != nil, !super.responds(to: selector) {
            return _forwardingTarget
        }
        return super.forwardingTarget(for: selector)
    }

    open override func didChangeValue(forKey key: String) {
        super.didChangeValue(forKey: key)
        if key == "safeAreaInsets" {
            invalidateSafeAreaInsets()
        }
    }

    private func geometryInWindowDidChange() {
        switch geometryChangeRegistrationPhase {
        case .unregistered:
            Log.internalError("Received geometry change with no registration for \(self).")
        case .registering:
            break
        case .registered:
            invalidateProperties(.transform, mayDeferUpdate: false)
        }
    }

    open override func layout() {
        guard canAdvanceTimeAutomatically else {
            return
        }
        guard !checkForReentrantLayout() else {
            needsDeferredUpdate = true
            return
        }
        super.layout()
        // TODO
        Update.locked {
            cancelAsyncRendering()
            // render(targetTimestamp:) does not move the clock itself, and
            // animations only progress as it does. AppKit lays out again until no
            // size changes: with a new time in each pass, an animated size never settles.
            advanceTime(with: Time(seconds: Self._presentationTime))
        }
        // TODO
        var didRunDeferredRender = false
        NSAnimationContext.runAnimationGroup { context in
            context.allowsImplicitAnimation = false
            var iteration = 0
            repeat {
                if iteration > 0 {
                    didRunDeferredRender = true
                }
                needsDeferredUpdate = false
                isUpdating = true
                render(targetTimestamp: nil)
                isUpdating = false
                if needsDeferredUpdate,
                   !viewGraph.updateRequiredMainThread,
                   isLinkedOnOrAfter(.v3),
                   !viewGraph.mayDeferUpdate {
                    if startAsyncRendering() {
                        needsDeferredUpdate = false
                    }
                }
                iteration += 1
            } while needsDeferredUpdate && iteration < 8
        }
        if didRunDeferredRender && !isSettingFrameSize && sizingOptions.contains(.intrinsicContentSize) {
            invalidateIntrinsicContentSize()
        }
    }

    /// Tells the representable that this view is part of when the answer to `proposal`, the last one asked for, changes.
    ///
    /// With the `intrinsicContentSize` option every update invalidates the intrinsic size, so nothing is observed then.
    func observeSizeThatFits(_ proposal: _ProposedSize) {
        guard !sizingOptions.contains(.intrinsicContentSize), proposal != observedProposal else { return }
        observedProposal = proposal
        updateViewGraph { graph in
            graph.sizeThatFitsObservers.addObserver(for: proposal) { [weak self] _, _ in
                self?.sizeThatFitsDidChange()
            }
            // Takes the answer just given as the size to compare with, not the one of the next update.
            _ = graph.sizeThatFitsObservers.needsUpdate(graph: graph)
        }
    }

    // Once for each 1/60 s. When the representable's own view is animated too, each of the two gives the other one a layout,
    // which moves its clock and so changes its size again. A second change waits for the next frame of the content, which
    // tells the size it has then, or for the middle of that frame when there is none.
    private func sizeThatFitsDidChange() {
        let time = CACurrentMediaTime() * 60.0
        guard time.rounded(.down) == lastSizeChangeFrame else {
            tellRepresentableOfSizeChange()
            return
        }
        guard sizeChangeTimer == nil else { return }
        sizeChangeTimer = withDelay((lastSizeChangeFrame + 1.5 - time) / 60.0) { [weak self] in
            self?.tellRepresentableOfSizeChange()
        }
    }

    // The representable may have put this view into views of its own.
    private func tellRepresentableOfSizeChange() {
        sizeChangeTimer?.invalidate()
        sizeChangeTimer = nil
        lastSizeChangeFrame = (CACurrentMediaTime() * 60.0).rounded(.down)
        var view = superview
        while let next = view {
            if let host = next as? _NSConstraintBasedLayoutHostingView {
                host._intrinsicContentSizeInvalidated(forChildView: self)
                return
            }
            view = next.superview
        }
    }

    func setRootView(_ view: Content, transaction: Transaction) {
        _rootView = view
        viewGraph.asyncTransaction(transaction) { [weak self] in
            guard let self else { return }
            updateRootView()
        }
    }

    /// The root view of the OpenSwiftUI view hierarchy managed by this view
    /// controller.
    public var rootView: Content {
        get { _rootView }
        set {
            _rootView = newValue
            invalidateProperties(.rootView)
        }
    }

    var initialInheritedEnvironment: EnvironmentValues? = nil

    private static func environmentsIdentical(_ lhs: EnvironmentValues?, _ rhs: EnvironmentValues?) -> Bool {
        switch (lhs, rhs) {
        case (.none, .none):
            true
        case let (.some(lhs), .some(rhs)):
            lhs.plist.isIdentical(to: rhs.plist)
        default:
            false
        }
    }

    var inheritedEnvironment: EnvironmentValues? = nil {
        didSet {
            guard !Self.environmentsIdentical(oldValue, inheritedEnvironment) else { return }
            invalidateProperties(.environment)
        }
    }

    package var environmentOverride: EnvironmentValues? = nil {
        didSet {
            // The hosted graph takes the property list, so whoever passed it must follow every key.
            environmentOverride?.dependOnAllValues()
            guard !Self.environmentsIdentical(oldValue, environmentOverride) else { return }
            invalidateProperties(.environment)
        }
    }

    private lazy var foreignSubviews: NSHashTable<NSView> = NSHashTable.weakObjects()

    private var isInsertingRenderedSubview: Bool = false

    // Audited for 6.5.4
    override dynamic open func didAddSubview(_ subview: NSView) {
        super.didAddSubview(subview)
        guard !isInsertingRenderedSubview else { return }
        foreignSubviews.add(subview)
        if isLinkedOnOrAfter(.v7) {
            let hostName = if viewController == nil {
                "NSHostingView"
            } else {
                "NSHostingController.view"
            }
            Log.runtimeIssues(
                "Adding '%s' as a subview of %s is not supported and may result in a broken view hierarchy. Add your view above %s in a common superview or insert it into your OpenSwiftUI content in a NSViewRepresentable instead.",
                [
                    "\(type(of: subview))",
                    hostName,
                    hostName,
                ]
            )
        }
    }

    // Audited for 6.5.4
    override dynamic open func willRemoveSubview(_ subview: NSView) {
        super.willRemoveSubview(subview)
        foreignSubviews.remove(subview)
    }

    // A click that no view inside takes comes up to here.
    @preconcurrency
    @MainActor
    override dynamic open func menu(for event: NSEvent) -> NSMenu? {
        contextMenu.menu(for: event, in: self) ?? super.menu(for: event)
    }

    // The gesture recognizer sees a press before this does. A press that SwiftUI content took must
    // not go on up: the window's frame view would start a window drag with it.
    override dynamic open func mouseDown(with nsEvent: NSEvent) {
        // A platform view that owned the press and passed it on leaves it to the gestures, also to those of the
        // hosting views around this one, which super may not reach. The last to take it, this one, gets the release.
        // Not when the gestures here have it already: one around must not then take the release from them.
        if eventBridge.recognizer.takenMouseDown !== nsEvent {
            let recognizers = sequence(first: self as NSView, next: \.superview).flatMap(\.gestureRecognizers)
            for recognizer in recognizers.reversed() {
                (recognizer as? AppKitGestureRecognizer)?.takeHeldPress(nsEvent)
            }
        }
        #if OPENSWIFTUI_DARLING
        // Cocotron does not ask for the context menu on a Control click; this and the superviews do.
        if nsEvent.modifierFlags.contains(.control) {
            if let menu = menu(for: nsEvent) {
                NSMenu.popUpContextMenu(menu, with: nsEvent, for: self)
            } else {
                super.mouseDown(with: nsEvent)
            }
            return
        }
        #endif
        guard eventBridge.recognizer.takenMouseDown !== nsEvent else {
            return
        }
        super.mouseDown(with: nsEvent)
    }

    private var sizeConstraints: SizeConstraints?

    private struct SizeConstraints {
        var minSizeConstraints: (width: NSLayoutConstraint, height: NSLayoutConstraint)?
        var maxSizeConstraints: (width: NSLayoutConstraint, height: NSLayoutConstraint)?
        var idealHeightConstraint: NSLayoutConstraint?
        var huggingIdealHeightConstraint: NSLayoutConstraint?

        mutating func deactivate() {
            if let min = minSizeConstraints {
                min.width.isActive = false
                min.height.isActive = false
            }
            if let max = maxSizeConstraints {
                max.width.isActive = false
                max.height.isActive = false
            }
            idealHeightConstraint?.isActive = false
            huggingIdealHeightConstraint?.isActive = false
        }

        mutating func update(from hostingView: NSHostingView) {
            let options = hostingView.sizingOptions

            if options.contains(.minSize) {
                let size = hostingView.minSize()
                if let existing = minSizeConstraints {
                    existing.width.constant = size.width
                    existing.width.isActive = true
                    existing.height.constant = size.height
                    existing.height.isActive = true
                } else {
                    let w = hostingView.widthAnchor.constraint(greaterThanOrEqualToConstant: size.width)
                    w.identifier = "NSHostingView.minWidth"
                    w.priority = .init(999)
                    w.isActive = true
                    let h = hostingView.heightAnchor.constraint(greaterThanOrEqualToConstant: size.height)
                    h.identifier = "NSHostingView.minHeight"
                    h.priority = .init(999)
                    h.isActive = true
                    minSizeConstraints = (w, h)
                }
            } else if let existing = minSizeConstraints {
                existing.width.isActive = false
                existing.height.isActive = false
                minSizeConstraints = nil
            }

            if options.contains(.maxSize) {
                let size = hostingView.maxSize()
                let widthFinite = size.width < 2777777.0 && !size.width.isInfinite
                let heightFinite = size.height < 2777777.0 && !size.height.isInfinite
                if let existing = maxSizeConstraints {
                    if widthFinite {
                        existing.width.constant = size.width
                    }
                    existing.width.isActive = widthFinite
                    if heightFinite {
                        existing.height.constant = size.height
                    }
                    existing.height.isActive = heightFinite
                } else {
                    let w = hostingView.widthAnchor.constraint(lessThanOrEqualToConstant: widthFinite ? size.width : 0)
                    w.identifier = "NSHostingView.maxWidth"
                    w.priority = .init(999)
                    w.isActive = widthFinite
                    let h = hostingView.heightAnchor.constraint(lessThanOrEqualToConstant: heightFinite ? size.height : 0)
                    h.identifier = "NSHostingView.maxHeight"
                    h.priority = .init(999)
                    h.isActive = heightFinite
                    maxSizeConstraints = (w, h)
                }
            } else if let existing = maxSizeConstraints {
                existing.width.isActive = false
                existing.height.isActive = false
                maxSizeConstraints = nil
            }
            // TODO
        }
    }

    /// The container of the content, if this view is larger than what is visible of it.
    var visibleContainerSize: CGSize? {
        didSet {
            guard visibleContainerSize != oldValue else { return }
            invalidateProperties(.containerSize, mayDeferUpdate: false)
        }
    }

    weak var viewController: NSHostingController<Content>?

    var colorScheme: ColorScheme? = nil {
        didSet {}
    }

    public final func _viewDebugData() -> [_ViewDebug.Data] { [] }

    private func checkForReentrantLayout() -> Bool {
        if isPerformingLayout {
            Log.externalWarning("NSHostingView is being laid out reentrantly")
            return true
        }
        return false
    }

    private func updateWindowContentSizeExtremaIfNecessary() {
        guard let window, window.contentView === self else { return }

        var contentMinWidth: CGFloat = 0
        var contentMinHeight: CGFloat = 0
        if sizingOptions.contains(.minSize) {
            let size = minSize()
            let pixelLength = convertFromBacking(CGSize(width: 1, height: 1))
            contentMinWidth = size.width.rounded(.up, toMultipleOf: pixelLength.width)
            contentMinHeight = size.height.rounded(.up, toMultipleOf: pixelLength.height)
        }

        var contentMaxWidth: CGFloat = .greatestFiniteMagnitude
        var contentMaxHeight: CGFloat = .greatestFiniteMagnitude
        if sizingOptions.contains(.maxSize) {
            let size = maxSize()
            let pixelLength = convertFromBacking(CGSize(width: 1, height: 1))
            contentMaxWidth = size.width.rounded(.up, toMultipleOf: pixelLength.width)
            contentMaxHeight = size.height.rounded(.up, toMultipleOf: pixelLength.height)
        }

        contentMaxWidth.formMax(contentMinWidth)
        contentMaxHeight.formMax(contentMinHeight)

        let currentMin = window.contentMinSize
        let currentMax = window.contentMaxSize

        var changed = false
        if contentMinWidth != currentMin.width || contentMinHeight != currentMin.height {
            window.contentMinSize = CGSize(width: contentMinWidth, height: contentMinHeight)
            changed = true
        }
        if contentMaxWidth != currentMax.width || contentMaxHeight != currentMax.height {
            window.contentMaxSize = CGSize(width: contentMaxWidth, height: contentMaxHeight)
            changed = true
        }

        let contentRect = window.contentRect(forFrameRect: window.frame)
        // QUIRK: a window without a size, as setting the content view controller leaves it, gets the ideal size of the
        // content; a window that has a size keeps it. Not documented. Evidence (tier 2, public reports): the hosting
        // view sizes its window in updateConstraintsIfNeeded(), https://developer.apple.com/forums/thread/767637, to the
        // ideal size, https://github.com/BlitterStudio/amiberry/pull/2535.
        // Test: swiftui_gui_hosting_controller_window in darling-swift.
        let isUnsized = contentRect.size == .zero && sizingOptions.contains(.intrinsicContentSize)
        if changed || isUnsized {
            let size = isUnsized ? sizeForProposal(.unspecified) : contentRect.size
            var width = size.width
            var height = size.height

            width.formMin(window.contentMaxSize.width)
            width.formMax(window.contentMinSize.width)
            height.formMin(window.contentMaxSize.height)
            height.formMax(window.contentMinSize.height)

            if width != contentRect.width || height != contentRect.height {
                window.setContentSize(CGSize(width: width, height: height))
            }
        }
    }

    private func removeWindowContentSizeExtremaIfNecessary() {
        guard let window, window.contentView === self else { return }
        window.contentMinSize = .zero
        window.contentMaxSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
    }

    private func invalidateSafeAreaInsets() {
        invalidateProperties(.safeArea)
    }

    private func minSize() -> CGSize {
        sizeForProposal(.zero)
    }

    private func maxSize() -> CGSize {
        sizeForProposal(.infinity)
    }

    private func sizeForProposal(_ proposal: _ProposedSize) -> CGSize {
        var size = sizeThatFits(proposal)
        let pixelLength = convertFromBacking(CGSize(width: 1, height: 1))
        size.width = size.width.rounded(.up, toMultipleOf: pixelLength.width)
        size.height = size.height.rounded(.up, toMultipleOf: pixelLength.height)
        return size
    }

    func clearUpdateTimer() {
        guard Thread.isMainThread else {
            return
        }
        updateTimer?.invalidate()
        updateTimer = nil
        nextTimerTime = nil
    }

    private func startAsyncRendering() -> Bool {
        #if OPENSWIFTUI_DARLING
        // A frame from another thread hands its values to presentation modifiers of the layers. Darling's QuartzCore
        // stores those but does not draw them, so the frame would not be shown: layout() draws it on the main thread.
        // Before this path can come back, QuartzCore has to draw presentation modifiers, also those set on another
        // thread, and to have +[CATransaction activateBackground:], which the frame is committed with.
        return false
        #else
        if let displayLink {
            DisplayLinkSetNextTime(displayLink, .zero)
            return true
        }
        
        // TODO: screen.displayID
        let displayID = CGMainDisplayID()
         
        let link = DisplayLinkCreate(displayID) { [weak self] link, seconds in
            guard let self else { return }
            Update.locked {
                guard let displayLink = self.displayLink, displayLink == link else {
                    return
                }
                let targetTimestamp = Time(seconds: seconds)
                self.advanceTime(with: targetTimestamp)
                let nextRenderTime = self.renderAsync(targetTimestamp: nil)
                if let nextRenderTime {
                    if nextRenderTime.seconds.isFinite && !self.viewGraph.updateRequiredMainThread {
                        let interval = max(nextRenderTime - self.currentTimestamp, 1e-6)
                        DisplayLinkSetNextTime(link, interval + seconds)
                    } else {
                        DisplayLinkDestroy(link)
                        self.displayLink = nil

                        let targetTime: Time
                        if nextRenderTime.seconds.isFinite {
                            targetTime = Time(seconds: max(nextRenderTime - self.currentTimestamp, 1e-6))
                        } else {
                            targetTime = .zero
                        }
                        onNextMainRunLoop { [weak self] in
                            guard let self else { return }
                            requestUpdate(after: targetTime.seconds)
                        }
                    }
                    CATransaction.flush()
                } else {
                    DisplayLinkDestroy(link)
                    self.displayLink = nil
                    onNextMainRunLoop { [weak self] in
                        guard let self else { return }
                        requestUpdate(after: .zero)
                    }
                }
            }
        }
        displayLink = link
        if let displayLink {
            DisplayLinkSetNextTime(displayLink, .zero)
        }
        return displayLink != nil
        #endif
    }

    func cancelAsyncRendering() {
        if let displayLink {
            DisplayLinkDestroy(displayLink)
            self.displayLink = nil
            setNeedsUpdate()
        }
    }

    package func advanceTime(with time: Time) {
        if lastUpdateTime.seconds == 0.0 || time < lastUpdateTime {
            lastUpdateTime = time
            return
        }

        let timeDelta = time.seconds - lastUpdateTime.seconds

        var timeScaleFactor = 1.0

        if NSEvent.modifierFlags.contains(.shift) {
            if UserDefaults.standard.bool(forKey: "NSAnimationSlowMotionOnShift") {
                timeScaleFactor = 10.0
            }
        }

        let scaledDelta = timeDelta / timeScaleFactor

        currentTimestamp = Time(seconds: currentTimestamp.seconds + scaledDelta)

        lastUpdateTime = time
    }

    package func makeViewDebugData() -> Data? {
        Update.ensure {
            _ViewDebug.serializedData(viewGraph.viewDebugData())
        }
    }

    func setUpdateTimer(delay: Double) {
        let delay = max(delay, 0.1)
        cancelAsyncRendering()
        let updateTime = currentTimestamp + delay
        guard updateTime < (nextTimerTime ?? .infinity) else {
            return
        }
        updateTimer?.invalidate()
        nextTimerTime = updateTime
        updateTimer = withDelay(delay) { [weak self] in
            guard let self else { return }
            updateTimer = nil
            nextTimerTime = nil
            setNeedsUpdate()
        }
    }

    static func defaultViewGraphOutputs() -> ViewGraph.Outputs { .defaults }

    func setNeedsUpdate() {
        if isUpdating {
            needsDeferredUpdate = true
        } else {
            needsUpdateConstraints = true
            needsLayout = true
            if !isSettingFrameSize && sizingOptions.contains(.intrinsicContentSize) {
                invalidateIntrinsicContentSize()
            }
        }
    }

    // MARK: - Window Notification Handlers

    @objc
    func windowDidChangeMain() {
        // TODO: update main window state
    }

    @objc
    func windowDidChangeKey() {
        // TODO: update key window state
        invalidateProperties(.environment)
    }

    @objc
    func windowDidChangeVisibility() {
        // TODO: update window visibility state
    }

    @objc
    func windowWillBeginSheet() {
        // TODO: handle sheet presentation
    }

    @objc
    func windowDidEndSheet() {
        // TODO: handle sheet dismissal
    }

    @objc
    func windowDidChangeScreen() {
        // TODO: handle screen change
    }

    @_implementationOnly
    #if OPENSWIFTUI_SWIFTUI_RENDERER
    @objc(swiftui_addRenderedSubview:positioned:relativeTo:)
    #endif
    override public func openswiftui_addRenderedSubview(
        _ subview: Any,
        positioned place: Int,
        relativeTo otherView: Any?
    ) {
        let view = subview as! NSView
        let place = NSWindow.OrderingMode(rawValue: place)!
        let otherView = otherView as! NSView?
        isInsertingRenderedSubview = true
        addSubview(view, positioned: place, relativeTo: otherView)
        isInsertingRenderedSubview = false
    }
}

@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension NSHostingView {
    public func _renderForTest(interval: Double) {
        // FIXME: Copy from iOS version
        _openSwiftUIUnimplementedWarning()

        func shouldContinue() -> Bool {
            if propertiesNeedingUpdate == [], !CoreTesting.needsRender {
                false
            } else {
                times >= 0
            }
        }
        advanceTimeForTest(interval: interval)
        canAdvanceTimeAutomatically = false
        var times = 16
        repeat {
            times -= 1
            CoreTesting.needsRender = false
            updateGraph { host in
                host.flushTransactions()
            }
            RunLoop.flushObservers()
            render(targetTimestamp: nil)
            CATransaction.flush()
        } while shouldContinue()
        CoreTesting.needsRender = false
        canAdvanceTimeAutomatically = true
    }

    public func _renderAsyncForTest(interval: Double) -> Bool {
        advanceTimeForTest(interval: interval)
        canAdvanceTimeAutomatically = false
        var result = true
        repeat {
            RunLoop.flushObservers()
            let didRender = Update.locked {
                renderAsync(targetTimestamp: nil) != nil
            }
            if didRender {
                CATransaction.flush()
                if result {
                    result = !viewGraph.updateRequiredMainThread
                }
            } else {
                result = false
            }
        } while !propertiesNeedingUpdate.isEmpty
        canAdvanceTimeAutomatically = true
        return result
    }
}

@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension NSHostingView {
    func makeRootView() -> ModifiedContent<Content, HitTestBindingModifier> {
        NSHostingView.makeRootView(rootView)
    }

    func updateRemovedState() {
        var removedState: GraphHost.RemovedState = []
        if window == nil {
            removedState.insert(.unattached)
        }
        if isHiddenForReuse {
            removedState.insert(.hiddenForReuse)
            Update.locked {
                cancelAsyncRendering()
            }
        }
        Update.ensure {
            viewGraph.removedState = removedState
        }
    }
}

// MARK: - NSHostingView + HitTestingLeafPlatformView [6.5.4]

extension NSHostingView: DropDestinationContainer {}

extension NSHostingView: HitTestingLeafPlatformView {
    var usesResponderForHitTesting: Bool {
        ResponderBasedHitTesting.isEnabled || !UnifiedHitTestingFeature.isEnabled
    }

    var foreignSubviewsForHitTesting: [PlatformView] {
        foreignSubviews.allObjects
    }

    var isTransparentForHitTesting: Bool {
        !UnifiedHitTestingFeature.isEnabled
    }

    func hitTest(_ point: PlatformPoint, cacheKey: UInt32?) -> PlatformView? {
        let result = defaultHitTest(point, radius: 1, cacheKey: cacheKey) {
            super.hitTest(point)
        }
        if !UnifiedHitTestingFeature.isEnabled, result === self, ignoreHitTest {
            return nil
        }
        return result
    }
}

@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension NSHostingView: ViewRendererHost {
    @_spi(ForOpenSwiftUIOnly)
    @available(OpenSwiftUI_v6_0, *)
    nonisolated public func preferencesDidChange() {
        // Called on the main thread, inside Update.syncMain.
        MainActor.assumeIsolated {
            currentResponderCommands = viewGraph.preferenceValues()[ResponderCommandsKey.self].value
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            MainActor.assumeIsolated {
                AppWindowsController.shared?.refreshFocusedValues(from: self)
            }
            guard self.observesToolbarPreference || self.observesTitlePreference else { return }
            self.scheduleWindowRefresh()
        }
    }

    // FIXME
    package func updateEnvironment() {
        var environment: EnvironmentValues
        if let inheritedEnvironment {
            environment = inheritedEnvironment
        } else if let initialInheritedEnvironment {
            environment = initialInheritedEnvironment
        } else {
            environment = EnvironmentValues()
            environment.configureForRoot()
        }
        // A host outside a window keeps the one it inherits.
        if let window {
            #if OPENSWIFTUI_DARLING
            environment.undoManager = window.undoManager()
            #else
            environment.undoManager = window.undoManager
            #endif
        }
        // Images choose their pixels by it. A view without a window keeps the scale it was given.
        if let window {
            environment.displayScale = window.backingScaleFactor
        }
        if let environmentOverride {
            environment.plist.override(with: environmentOverride.plist)
        }
        viewGraph.setEnvironment(environment)
    }

    package func updateTransform() {
        if !viewGraph.invalidateTransform(), geometryChangeRegistrationPhase != .unregistered {
            geometryChangeObserver = nil
            geometryChangeRegistrationPhase = .unregistered
        }
    }

    package func updateSize() {
        viewGraph.setProposedSize(bounds.size)
    }

    package func updateSafeArea() {
        // TODO
    }

    package func updateContainerSize() {
        viewGraph.setContainerSize(ViewSize.fixed(visibleContainerSize ?? bounds.size))
    }

    package func updateRootView() {
        let rootView = makeRootView()
        viewGraph.setRootView(rootView)
    }

    package func `as`<T>(_ type: T.Type) -> T? {
        if ViewGraphRenderDelegate.self == T.self {
            return unsafeBitCast(self as any ViewGraphRenderDelegate, to: T.self)
        } else if DisplayList.ViewRenderer.self == T.self {
            return unsafeBitCast(renderer, to: T.self)
        } else if EventGraphHost.self == T.self {
            return unsafeBitCast(self as any EventGraphHost, to: T.self)
        } else if RootTransformProvider.self == T.self {
            return unsafeBitCast(self as any RootTransformProvider, to: T.self)
        } else {
            return nil
        }
    }

    package func requestUpdate(after delay: Double) {
        if Thread.isMainThread {
            Update.locked {
                cancelAsyncRendering()
            }

            var adjustedDelay = delay

            if NSEvent.modifierFlags.contains(.shift),
               UserDefaults.standard.bool(forKey: "NSAnimationSlowMotionOnShift") {
                adjustedDelay *= 10.0
            }

            if adjustedDelay >= 0.25 {
                setUpdateTimer(delay: adjustedDelay)
            } else if adjustedDelay == 0 || !isUpdating {
                setNeedsUpdate()
            } else if !isFrameUpdatePending {
                // Asked for while rendering, as an animation does for its next
                // frame: wait for that frame instead of rendering again on the
                // very next turn of the run loop. Frames are at multiples of
                // 1/60 s, so that the time a frame takes does not delay the next.
                isFrameUpdatePending = true
                let frame = CACurrentMediaTime() * 60.0
                let untilNextFrame = (frame.rounded(.down) + 1.0 - frame) / 60.0
                _ = withDelay(max(adjustedDelay, untilNextFrame)) { [weak self] in
                    guard let self else { return }
                    isFrameUpdatePending = false
                    setNeedsUpdate()
                }
            }

            // TODO: Notify delegate
        } else {
            onNextMainRunLoop { [weak self] in
                guard let self else { return }
                requestUpdate(after: delay)
            }
        }
    }
}

// MARK: - NSHostingView + RootTransformProvider [6.5.4]

extension NSHostingView: RootTransformProvider {
    package func rootTransform() -> ViewTransform {
        if geometryChangeRegistrationPhase == .unregistered {
            geometryChangeRegistrationPhase = .registering
            geometryChangeObserver = _observerForChangesInGeometry { view in
                (view as! Self).geometryInWindowDidChange()
            }
            geometryChangeRegistrationPhase = .registered
        }
        guard window != nil else {
            return ViewTransform()
        }

        var buffer = ViewTransform.UnsafeBuffer()
        let usesRootGeometry = _SemanticFeature_v6.isEnabled
        if !usesRootGeometry {
            buffer.appendCoordinateSpace(id: hostingViewCoordinateSpace)
        }
        var origin = convert(CGPoint.zero, to: nil)
        if _SemanticFeature_v3.isEnabled {
            if _SemanticFeature_v3.isEnabled {
                origin.y = (window?.frame.height ?? 0) - origin.y
            }
            buffer.appendTranslation(CGSize(width: -origin.x, height: -origin.y))
        } else {
            buffer.appendAffineTransform(
                CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -origin.x, ty: origin.y),
                inverse: false
            )
        }
        if usesRootGeometry {
            buffer.appendScrollGeometry(
                .rootViewTransform(contentOffset: .zero, containerSize: convert(bounds, to: nil).size),
                isClipped: true
            )
            buffer.appendScrollGeometry(
                .rootViewTransform(contentOffset: .zero, containerSize: bounds.size),
                isClipped: clipsToBounds
            )
            buffer.appendCoordinateSpace(id: hostingViewCoordinateSpace)
        } else {
            _ = clipsToBounds
        }
        var transform = ViewTransform()
        transform.append(movingContentsOf: &buffer)
        return transform
    }
}

private enum HostingViewGeometryRegistrationPhase: Hashable {
    case unregistered
    case registering
    case registered
}

@_spi(Private)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension NSHostingView: HostingViewProtocol {
    public func convertAnchor<Value>(_ anchor: Anchor<Value>) -> Value {
        anchor.convert(to: viewGraph.transform)
    }
}

extension NSHostingView/*: TestHost*/ {
    final package func forEachIdentifiedView(body: (_IdentifiedViewProxy) -> Void) {
        let tree = preferenceValue(_IdentifiedViewsKey.self)
        let adjustment = { [weak self](rect: inout CGRect) in
            guard let self else { return }
            rect = convert(rect, from: nil)
        }
        tree.forEach { proxy in
            var proxy = proxy
            proxy.adjustment = adjustment
            body(proxy)
        }
    }
}

// MARK: - NSHostingView + EventGraphHost [TBA]

extension NSHostingView: EventGraphHost {
    package var focusedResponder: ResponderNode? {
        // TODO: Return focusBridge.focusedItem?.responder when FocusBridge is available.
        _openSwiftUIUnimplementedWarning()
        return nil
    }
}

// MARK: - NSHostingView + EventBindingManagerDelegate [TBA]

extension NSHostingView: EventBindingManagerDelegate {
    package func didBind(to newBinding: EventBinding, id: EventID) {
        guard !GestureRecognizerBasedEvents.isEnabled else { return }
        didBind(to: newBinding)
    }

    package func didUpdate(phase: GesturePhase<Void>, in eventBindingManager: EventBindingManager) {
        guard !GestureRecognizerBasedEvents.isEnabled else { return }
        switch phase {
        case .ended, .failed:
            // TODO: Reset the legacy mouse and hover event state.
            _openSwiftUIUnimplementedWarning()
        default:
            break
        }
    }

    package func requestHoverUpdate(in eventBindingManager: EventBindingManager) {
        guard !GestureRecognizerBasedEvents.isEnabled else { return }
        didRequestHoverUpdate()
    }
}

// FIXME
extension NSHostingView: ViewGraphRenderDelegate {
    package var renderingRootView: AnyObject {
        self
    }
    
    package func updateRenderContext(_ context: inout ViewGraphRenderContext) {
        context.contentsScale = window?.backingScaleFactor ?? 1.0
    }
    
    package func withMainThreadRender(wasAsync: Bool, _ body: () -> Time) -> Time {
        // TODO
        return body()
    }
}

private final class KeyboardShortcutTarget: NSObject {
    let bindings: [KeyboardShortcutBinding]

    init(bindings: [KeyboardShortcutBinding]) {
        self.bindings = bindings
    }

    @objc func performShortcut(_ item: NSMenuItem) {
        bindings[Int(item.tag)].action()
    }
}

#endif
