//
//  AppKitDisplayList.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: Complete
//  ID: 33EEAA67E0460DA84AE814EA027152BA (SwiftUI)

#if os(macOS)
@_spi(ForOpenSwiftUIOnly)
@_spi(DisplayList_ViewSystem)
import OpenSwiftUICore
import AppKit
#if OPENSWIFTUI_SWIFTUI_RENDERER
import OpenSwiftUISymbolDualTestsSupport
#endif
import COpenSwiftUI
import QuartzCore_Private
import OpenRenderBoxShims
import OpenSwiftUI_SPI

// MARK: - NSViewPlatformViewDefinition

final class NSViewPlatformViewDefinition: PlatformViewDefinition, @unchecked Sendable {
    override static var system: PlatformViewDefinition.System { .nsView }

    override static func makeView(kind: PlatformViewDefinition.ViewKind) -> AnyObject {
        let view: NSView
        switch kind {
        case .chameleonColor:
            return makeLayerView(type: CAChameleonLayer.self, kind: kind)
        case .projection:
            view = _NSProjectionView()
        case .mask:
            view = _NSInheritedView()
            let maskView = _NSInheritedView()
            initView(maskView, kind: .inherited)
            view.wantsLayer = true
            // Keeps the mask view, and makes its layer the mask of the layer.
            view.mask = maskView
        default:
            view = kind.isContainer ? _NSInheritedView() : _NSGraphicsView()
        }
        initView(view, kind: kind)
        return view
    }
    
    override static func makeLayerView(type: CALayer.Type, kind: PlatformViewDefinition.ViewKind) -> AnyObject {
        let cls: NSView.Type
        switch kind {
        case .shape:
            cls = _NSShapeHitTestingView.self
        case .platformLayer:
            cls = _NSPlatformLayerView.self
        default:
            cls = kind.isContainer ? _NSInheritedView.self : _NSGraphicsView.self
        }
        let view = cls.init(frame: .zero)
        let layer = type.init()
        _SetLayerViewDelegate(layer, view)
        view.layer = layer
        initView(view, kind: kind)
        return view
    }

    override static func makePlatformView(view: AnyObject, kind: PlatformViewDefinition.ViewKind) {
        Self.initView(view as! NSView, kind: kind)
    }

    override static func makeDrawingView(options: PlatformDrawableOptions) -> any PlatformDrawable {
        let view: NSView & PlatformDrawable
        if options.isAccelerated && ORBDevice.isSupported() {
            view = ORBDrawingView(options: options)
        } else {
            view = CGDrawingView(options: options)
        }
        view.layerContentsRedrawPolicy = .onSetNeedsDisplay
        view.layerContentsPlacement = .topLeft
        initView(view, kind: .drawing)
        return view
    }

    override static func setPath(_ path: Path, shapeView: AnyObject) {
        guard let view = shapeView as? _NSShapeHitTestingView else { return }
        view.path = path
    }

    override static func setProjectionTransform(_ transform: ProjectionTransform, projectionView: AnyObject) {
        guard let view = projectionView as? _NSProjectionView else {
            return
        }
        view.projectionTransform = transform
        view.layer?.transform = CATransform3D(transform)
    }

    override static func getRBLayer(drawingView: AnyObject) -> AnyObject? {
        guard let rbView = drawingView as? ORBDrawingView else { return nil }
        return rbView.layer
    }

    override static func setIgnoresEvents(_ state: Bool, of view: AnyObject) {
        guard !ResponderBasedHitTesting.isEnabled else { return }
        if UnifiedHitTestingFeature.isEnabled {
            if let customizing = view as? RecursiveIgnoreHitTestCustomizing {
                customizing.recursiveIgnoreHitTest = state
            }
        } else if view is HitTestingLeafPlatformView || view is _NSInheritedView || view is _NSShapeHitTestingView,
                  let target = view as? RecursiveIgnoreHitTestCustomizing {
            // `ignoreHitTest` would spare the views inside a host or a group, and a shape does not read it.
            target.recursiveIgnoreHitTest = state
        }
        // The views that only draw ignore hit testing from `initView` on, and this must not turn that off.
    }

    override static func setAllowsWindowActivationEvents(_ value: Bool?, for view: AnyObject) {
        guard !ResponderBasedHitTesting.isEnabled else { return }
        if let customizing = view as? AcceptsFirstMouseCustomizing {
            customizing.customAcceptsFirstMouse = value
        }
    }

    override static func setHitTestsAsOpaque(_ value: Bool, for view: AnyObject) {
        guard !ResponderBasedHitTesting.isEnabled else { return }
        if let customizing = view as? HitTestsAsOpaqueCustomizing {
            customizing.hitTestsAsOpaque = value
        }
    }

    private static func initView(_ view: NSView, kind: PlatformViewDefinition.ViewKind) {
        view.wantsLayer = true
        if kind != .platformView && kind != .platformGroup {
            view.setFlipped(true)
            view.autoresizesSubviews = false
            view.clipsToBounds = false
            if !UnifiedHitTestingFeature.isEnabled {
                view.ignoreHitTest = true
            }
        }
        switch kind {
        case .color, .image, .shape:
            let layer = view.layer!
            layer.edgeAntialiasingMask = [.layerTopEdge, .layerBottomEdge, .layerLeftEdge, .layerRightEdge]
            layer.allowsEdgeAntialiasing = true
        case .inherited, .geometry, .projection, .mask:
            let layer = view.layer!
            layer.allowsGroupOpacity = false
            layer.allowsGroupBlending = false
        default:
            break
        }
    }
}

// MARK: - _NSGraphicsView

typealias PlatformGraphicsView = _NSGraphicsView

class _NSGraphicsView: NSView, RecursiveIgnoreHitTestCustomizing, AcceptsFirstMouseCustomizing {
    var recursiveIgnoreHitTest: Bool = false

    var customAcceptsFirstMouse: Bool?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !ResponderBasedHitTesting.isEnabled else {
            return super.hitTest(point)
        }
        if UnifiedHitTestingFeature.isEnabled {
            guard !recursiveIgnoreHitTest,
                  let hit = super.hitTest(point),
                  opacityInHost > ViewResponder.maxOpacityYieldingHits else {
                return nil
            }
            return hit
        } else {
            guard !ignoreHitTest, frame.contains(point) else {
                return nil
            }
            return self
        }
    }

    /// The opacity this view is seen with, through its containers. A faint view that only draws can answer no hit
    /// test: the hosting view then gets the hit if nothing below does, and its responders find the faint view.
    private var opacityInHost: Double {
        sequence(first: self as NSView, next: \.superview)
            .prefix { !($0 is any HostingViewProtocol) }
            .reduce(1) { $0 * Double($1.alphaValue) }
    }

    override func _nextResponder(for event: NSEvent?) -> NSResponder? {
        nextResponder
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        if !ResponderBasedHitTesting.isEnabled, let value = effectiveAcceptsFirstMouse {
            return value
        }
        // This view only draws; the hosting view knows the responders.
        let host = sequence(first: self as NSView, next: \.superview).first { $0 is any HostingViewProtocol }
        return host?.acceptsFirstMouse(for: event) ?? super.acceptsFirstMouse(for: event)
    }
}

// MARK: - _NSInheritedView

typealias PlatformInheritedView = _NSInheritedView

class _NSInheritedView: _NSGraphicsView, HitTestsAsOpaqueCustomizing {
    var hitTestsAsOpaque: Bool = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !ResponderBasedHitTesting.isEnabled else {
            return super.hitTest(point)
        }
        guard !isHiddenOrHasHiddenAncestor, !recursiveIgnoreHitTest else {
            return nil
        }
        for subview in subviews.reversed() {
            let convertedPoint = convert(point, from: superview)
            if let result = subview.hitTest(convertedPoint) {
                return result
            }
        }
        let answersItself = UnifiedHitTestingFeature.isEnabled ? hitTestsAsOpaque : !ignoreHitTest
        guard answersItself, frame.contains(point) else {
            return nil
        }
        return self
    }
}

// MARK: - _NSProjectionView

private class _NSProjectionView: _NSInheritedView {
    var projectionTransform: ProjectionTransform

    override init(frame frameRect: NSRect) {
        projectionTransform = .init()
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        projectionTransform = .init()
        super.init(coder: coder)
    }

    override var wantsUpdateLayer: Bool { true }

    override func _updateLayerGeometryFromView() {
        super._updateLayerGeometryFromView()
        layer?.transform = CATransform3D(projectionTransform)
    }
}

// MARK: - _NSShapeHitTestingView

@objc
private class _NSShapeHitTestingView: _NSGraphicsView {
    var path: Path

    override init(frame frameRect: NSRect) {
        path = .init()
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        path = .init()
        super.init(coder: coder)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !ResponderBasedHitTesting.isEnabled else {
            return super.hitTest(point)
        }
        if UnifiedHitTestingFeature.isEnabled ? super.hitTest(point) == nil : recursiveIgnoreHitTest {
            return nil
        }
        let point = convert(point, from: superview)
        guard path.contains(point, eoFill: false) else {
            return nil
        }
        return self
    }
}

// MARK: - _NSPlatformLayerView

private class _NSPlatformLayerView: _NSGraphicsView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func _updateLayerShadowFromView() {
        _openSwiftUIEmptyStub()
    }

    override func _updateLayerShadowColorFromView() {
        _openSwiftUIEmptyStub()
    }
}

#endif
