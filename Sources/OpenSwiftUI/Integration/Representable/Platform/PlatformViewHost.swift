//
//  PlatformViewHost.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: BAC0C59DB8B5BCCA55C0A700794CB41E (SwiftUI)

#if canImport(Darwin)
import Foundation
import COpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

#if os(iOS) || os(visionOS)
import UIKit
typealias PlatformConstraintBasedLayoutHostingView = _UIConstraintBasedLayoutHostingView
#elseif os(macOS)
import AppKit
typealias PlatformConstraintBasedLayoutHostingView = _NSConstraintBasedLayoutHostingView
#endif

// MARK: - PlatformViewHost [WIP]

final class PlatformViewHost<Content>:
    PlatformConstraintBasedLayoutHostingView,
    AnyPlatformViewHost,
    AnyPlatformViewProviderHost
where Content: PlatformViewRepresentable {
    var importer: EmptyPreferenceImporter

    var environment: EnvironmentValues

    var viewPhase: _GraphInputs.Phase

    let representedViewProvider: Content.PlatformViewProvider

    weak var host: ViewRendererHost? = nil

    enum ViewControllerParentingMode {
        case willMoveToSuperview
        case didMoveToWindow
    }

    var viewHierarchyMode: ViewControllerParentingMode?

    var focusedValues: FocusedValues

    weak var responder: PlatformViewResponder?

    /// Where the view stands among the responders when it has no `responder`.
    weak var placeResponder: ViewResponder?

    let safeAreaHelper: PlatformView.SafeAreaHelper = .init()

    #if os(iOS) || os(visionOS)
    var _safeAreaInsets: PlatformEdgeInsets = .init(
        top: .greatestFiniteMagnitude,
        left: .greatestFiniteMagnitude,
        bottom: .greatestFiniteMagnitude,
        right: .greatestFiniteMagnitude
    )
    #endif

    #if os(macOS)
    var recursiveIgnoreHitTest: Bool = false

    var customAcceptsFirstMouse: Bool?
    #endif

    var inLayoutSizeThatFits: Bool = false

    var cachedImplementsFittingSize: Bool?

    var layoutInvalidator: PlatformViewLayoutInvalidator?

    var invalidationPending: Bool = false

    var cachedLayoutTraits: _LayoutTraits?

    // FIXME: macOS
    init(
        _ provider: Content.PlatformViewProvider,
        host: ViewRendererHost?,
        environment: EnvironmentValues,
        viewPhase: _GraphInputs.Phase,
        importer: EmptyPreferenceImporter
    ) {
        self.environment = environment
        self.viewPhase = viewPhase
        self.representedViewProvider = provider
        self.host = host
        self.focusedValues = .init()
        self.importer = importer
        super.init(hostedView: nil)
        if Content.isViewController {
            viewHierarchyMode = isLinkedOnOrAfter(.v6) ? .willMoveToSuperview : .didMoveToWindow
        }
        #if os(iOS) || os(visionOS)
        if isLinkedOnOrAfter(.v6) {
            layer.allowsGroupOpacity = false
            layer.allowsGroupBlending = false
        }
        #endif
        if !Content.isViewController {
            hostedView = Content.platformView(for: representedViewProvider)
        }
        updateEnvironment(environment, viewPhase: viewPhase)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func intrinsicLayoutTraits() -> _LayoutTraits {
        #if os(iOS) || os(visionOS)
        func dimension(value: CGFloat, axis: NSLayoutConstraint.Axis) -> _LayoutTraits.Dimension {
            if value == PlatformView.noIntrinsicMetric {
                return .init(min: .zero, ideal: .zero, max: .infinity)
            } else {
                let idealValue = max(value, .zero)
                let compression = contentCompressionResistancePriority(for: axis)
                let hugging = contentHuggingPriority(for: axis)
                let minValue = compression >= .defaultHigh ? idealValue : .zero
                let maxValue = hugging >= .defaultHigh ? idealValue : .infinity
                return .init(min: minValue, ideal: idealValue, max: maxValue)
            }
        }
        let width = dimension(value: intrinsicContentSize.width, axis: .horizontal)
        let height = dimension(value: intrinsicContentSize.height, axis: .vertical)
        return .init(width: width, height: height)
        #elseif os(macOS)
        func validateDimension(
            min: CGFloat,
            ideal: CGFloat,
            max: CGFloat
        ) -> _LayoutTraits.Dimension {
            let infinity = CGFloat.infinity
            var min = min == .greatestFiniteMagnitude ? infinity : min
            var ideal = ideal == .greatestFiniteMagnitude ? infinity : ideal
            var max = max == .greatestFiniteMagnitude ? infinity : max
            if !(0 <= min && min < infinity) {
                Log.externalWarning(
                    String(
                        format: "%@ has a minimum length (%lf) that doesn't satisfy 0 <= min < .infinity.",
                        self,
                        min
                    )
                )
                min = .zero
            }
            if !(min <= max) {
                Log.externalWarning(
                    String(
                        format: "%@ has an maximum length (%lf) that doesn't satisfy min (%lf) <= max (%lf).",
                        self,
                        max,
                        min,
                        max
                    )
                )
                max = min
            }
            if !(ideal.isFinite && min <= ideal && ideal <= max) {
                Log.externalWarning(
                    String(
                        format: "%@ has an ideal length (%lf) that doesn't satisfy min (%lf) <= ideal <= max (%lf) < .infinity.",
                        self,
                        ideal,
                        min,
                        max
                    )
                )
                ideal = min
            }
            return .init(min: min, ideal: ideal, max: max)
        }

        var min = CGSize.zero
        var max = CGSize.zero
        var ideal = CGSize.zero
        let options = Content.layoutOptions(representedViewProvider)
        let prioritySelector = #selector(
            NSView.measureMin(_:max:ideal:stretchingPriority:)
        )
        if options.contains(._1), responds(to: prioritySelector) {
            measureMin(
                &min,
                max: &max,
                ideal: &ideal,
                stretchingPriority: 500
            )
        } else {
            measureMin(&min, max: &max, ideal: &ideal)
        }
        let width = validateDimension(
            min: min.width,
            ideal: ideal.width,
            max: max.width
        )
        let height = validateDimension(
            min: min.height,
            ideal: ideal.height,
            max: max.height
        )
        return .init(width: width, height: height)
        #endif
    }

    func layoutTraits() -> _LayoutTraits {
        guard let cachedLayoutTraits else {
            let traits = intrinsicLayoutTraits()
            cachedLayoutTraits = traits
            return traits
        }
        return cachedLayoutTraits
    }

    func updateEnvironment(_ environment: EnvironmentValues, viewPhase: _GraphInputs.Phase) {
        self.environment = environment
        _openSwiftUIUnimplementedWarning()
    }

    func updateSafeAreaInsets(_ insets: PlatformEdgeInsets?) {
        safeAreaHelper.updateSafeAreaInsets(insets, delegate: self)
    }

    override var hostedView: PlatformView? {
        get { super.hostedView }
        set { super.hostedView = newValue }
    }

    #if os(iOS) || os(visionOS)
    override func didAddSubview(_ subview: PlatformView) {
        super.didAddSubview(subview)
        guard let viewController = representedViewProvider as? PlatformViewController else {
            return
        }
        let view = viewController.view
        if hostedView == nil, view != nil {
            hostedView = view
        }
    }

    override func didMoveToWindow() {
        defer { super.didMoveToWindow() }
        guard window != nil else { return }
        guard let viewController = representedViewProvider as? PlatformViewController else {
            return
        }
        let view = viewController.view
        guard let host, let controllerProvider = host.as(UIViewControllerProvider.self) else {
            return
        }
        let parentController = if isLinkedOnOrAfter(.v6_4) {
            controllerProvider.containingViewController
        } else {
            controllerProvider.uiViewController
        }
        guard let parentController, let viewHierarchyMode else { return }
        switch viewHierarchyMode {
        case .willMoveToSuperview:
            if viewController.parent !== parentController {
                parentController.addChild(viewController)
            }
            let notCurrentContext = viewController.presentedViewController?.modalPresentationStyle != .currentContext
            let isBeingDismissed = viewController.presentedViewController?.isBeingDismissed ?? false
            guard hostedView == nil, notCurrentContext || isBeingDismissed else {
                return
            }
        case .didMoveToWindow:
            parentController.addChild(viewController)
        }
        hostedView = view
        viewController.didMove(toParent: parentController)
    }

    override func _setHostsLayoutEngine(_ hostsLayoutEngine: Bool) {
        guard enableUnifiedLayout() else {
            return
        }
        super._setHostsLayoutEngine(hostsLayoutEngine)
    }
    #else
    override func viewWillMove(toSuperview newSuperview: NSView?) {
        defer { super.viewWillMove(toSuperview: newSuperview) }
        guard let newSuperview else {
            return
        }
        guard let viewController = representedViewProvider as? PlatformViewController else {
            return
        }
        // Nullable in Darling's headers only.
        let controllerView: NSView? = viewController.view
        guard let view = controllerView else {
            return
        }
        guard view.superview != newSuperview else {
            return
        }
        hostedView = view
        needsUpdateConstraints = true
    }

    override func viewDidMoveToSuperview() {
        defer { super.viewDidMoveToSuperview() }
        // TODO
        // updateConstraintsForSubtreeIfNeeded()
    }
    #endif

    #if os(iOS) || os(visionOS)
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard UnifiedHitTestingFeature.isEnabled else {
            return super.hitTest(point, with: event)
        }
        let result = super.hitTest(point, with: event)
        return result === self ? nil : result
    }
    #elseif os(macOS)
    override func hitTest(_ point: CGPoint) -> NSView? {
        hitTest(point, cacheKey: nil)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        if ResponderBasedHitTesting.isEnabled {
            return defaultAcceptsFirstMouse(for: event) {
                super.acceptsFirstMouse(for: event)
            }
        }
        return effectiveAcceptsFirstMouse ?? super.acceptsFirstMouse(for: event)
    }

    override func shouldDelayWindowOrdering(for event: NSEvent) -> Bool {
        defaultShouldDelayWindowOrdering(for: event) {
            super.shouldDelayWindowOrdering(for: event)
        }
    }
    #endif

    #if os(iOS) || os(visionOS)
    private func layoutHostedView() {
        let enableUnifiedLayout =  enableUnifiedLayout()
        guard let hostedView else {
            return
        }
        let wantsConstraintBasedLayout = hostedView._wantsConstraintBasedLayout
        guard !enableUnifiedLayout || !wantsConstraintBasedLayout else {
            return
        }
        guard bounds.width != .zero, bounds.height != .zero else {
            return
        }
        hostedView.frame = hostedView.frame(forAlignmentRect: bounds)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutHostedView()
    }
    #elseif os(macOS)
    func updateHostedViewBounds() {
        let platformView = Content.platformView(for: representedViewProvider)
        let frame = platformView.frame(forAlignmentRect: bounds)
        // A view may invalidate its intrinsic size whenever its frame is set. For a frame that it already has, that would
        // measure and lay out without end.
        guard platformView.frame != frame else { return }
        platformView.frame = frame
    }

    override func layout() {
        updateHostedViewBounds()
    }
    #endif

    #if os(iOS) || os(visionOS)
    override func contentCompressionResistancePriority(for axis: NSLayoutConstraint.Axis) -> UILayoutPriority {
        if Content.isViewController {
            return super.contentCompressionResistancePriority(for: axis)
        } else {
            let platformView = Content.platformView(for: representedViewProvider)
            return platformView.contentCompressionResistancePriority(for: axis)
        }
    }

    override func contentHuggingPriority(for axis: NSLayoutConstraint.Axis) -> UILayoutPriority {
        if Content.isViewController {
            return super.contentHuggingPriority(for: axis)
        } else {
            let platformView = Content.platformView(for: representedViewProvider)
            return platformView.contentHuggingPriority(for: axis)
        }
    }
    #elseif os(macOS)

    override func contentCompressionResistancePriority(for orientation: NSLayoutConstraint.Orientation) -> NSLayoutConstraint.Priority {
        if Content.isViewController {
            return super.contentCompressionResistancePriority(for: orientation)
        } else {
            let platformView = Content.platformView(for: representedViewProvider)
            return platformView.contentCompressionResistancePriority(for: orientation)
        }
    }

    override func contentHuggingPriority(for orientation: NSLayoutConstraint.Orientation) -> NSLayoutConstraint.Priority {
        if Content.isViewController {
            return super.contentHuggingPriority(for: orientation)
        } else {
            let platformView = Content.platformView(for: representedViewProvider)
            return platformView.contentHuggingPriority(for: orientation)
        }
    }
    #endif

    #if os(macOS)
    override var computedSafeAreaInsets: PlatformEdgeInsets {
        safeAreaHelper.resolvedSafeAreaInsets(delegate: self)
    }
    #endif

    #if os(macOS)
    // What the hosted view invalidates while it is measured is part of the answer already, and measuring it again for
    // that would never end.
    override func _intrinsicContentSizeInvalidated(forChildView view: Any) {
        super._intrinsicContentSizeInvalidated(forChildView: view)
        invalidateLayoutTraits()
    }

    // The view of a view controller comes in only when this view gets a superview, and by then it may have been measured
    // without it.
    override func _layoutMetricsInvalidatedForHostedView() {
        super._layoutMetricsInvalidatedForHostedView()
        invalidateLayoutTraits()
    }

    private func invalidateLayoutTraits() {
        cachedLayoutTraits = nil
        guard let layoutInvalidator, !inLayoutSizeThatFits, !invalidationPending else { return }
        invalidationPending = true
        layoutInvalidator.invalidate { [weak self] in
            self?.invalidationPending = false
        }
    }
    #endif

    override var intrinsicContentSize: CGSize {
        if Content.isViewController {
            return super.intrinsicContentSize
        } else {
            let platformView = Content.platformView(for: representedViewProvider)
            return platformView.intrinsicContentSize
        }
    }
}

extension PlatformViewHost: SafeAreaHelperDelegate {
    #if os(macOS)
    var _safeAreaInsets: PlatformEdgeInsets {
        get {
            _openSwiftUIUnimplementedWarning()
            return .zero
        }
        set {
            _openSwiftUIUnimplementedWarning()
        }
    }
    #endif

    var defaultSafeAreaInsets: PlatformEdgeInsets {
        #if os(iOS) || os(visionOS)
        super.safeAreaInsets
        #elseif os(macOS)
        super.computedSafeAreaInsets
        #endif
    }
    
    var containerView: PlatformView {
        self
    }
    
    var shouldEagerlyUpdatesSafeArea: Bool {
        Content.shouldEagerlyUpdateSafeArea(representedViewProvider)
    }
}

// MARK: - PlatformViewHost + HitTest

extension PlatformViewHost: HitTestingLeafPlatformView {
    var usesResponderForHitTesting: Bool {
        #if os(macOS)
        ResponderBasedHitTesting.isEnabled
        #else
        _openSwiftUIUnreachableCode()
        #endif
    }

    var foreignSubviewsForHitTesting: [PlatformView] {
        #if os(macOS)
        []
        #else
        _openSwiftUIUnreachableCode()
        #endif
    }

    var isTransparentForHitTesting: Bool {
        #if os(macOS)
        true
        #else
        _openSwiftUIUnreachableCode()
        #endif
    }

    #if os(macOS)
    func hitTest(_ point: PlatformPoint, cacheKey: UInt32?) -> PlatformView? {
        if !UnifiedHitTestingFeature.isEnabled, recursiveIgnoreHitTest {
            return nil
        }
        if ResponderBasedHitTesting.isEnabled {
            return defaultHitTest(point, radius: 1, cacheKey: cacheKey) {
                super.hitTest(point)
            }
        } else if UnifiedHitTestingFeature.isEnabled {
            guard !recursiveIgnoreHitTest,
                  alphaValue >= ViewResponder.minOpacityForHitTest else {
                return nil
            }
            let result = super.hitTest(point)
            return result === self ? nil : result
        } else {
            // A view that declines the hit stays declined: the host is not a target itself.
            let result = super.hitTest(point)
            return result === self ? nil : result
        }
    }
    #endif
}

extension PlatformViewHost: AcceptsFirstMouseCustomizing {}

extension PlatformViewHost: RecursiveIgnoreHitTestCustomizing {}

#endif

func enableUnifiedLayout() -> Bool {
    isLinkedOnOrAfter(.maximal) || EnableUnifiedLayoutFeature.isEnabled
}

// MARK: - EnableUnifiedLayoutFeature

private struct EnableUnifiedLayoutFeature: UserDefaultKeyedFeature {
    static var key: String {
        "org.OpenSwiftUIProject.OpenSwiftUI.EnableUnifiedLayout"
    }

    static var cachedValue: Bool?
}
