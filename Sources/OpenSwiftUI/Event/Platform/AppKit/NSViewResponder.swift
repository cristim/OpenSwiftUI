//
//  NSViewResponder.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: Complete (Blocked by FocusResponder)

#if os(macOS)
import AppKit
import ObjectiveC
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

class NSViewResponder: PlatformViewResponderBase {
    weak var focusAccessibilityNode: AccessibilityNode?
    var keyPressHandlers: [KeyPress.Handler]
    weak var firstKeyViewInSubtree: NSView?
    weak var lastKeyViewInSubtree: NSView?
    var effectiveLayoutDirection: LayoutDirection?
    var evaluateDefaultFocus: EvaluateDefaultFocusAction?
    var delegatesFocusEffect: Bool
    var isEnabled: Bool?

    override init() {
        keyPressHandlers = []
        delegatesFocusEffect = false
        super.init()
    }

    override var platformViewIsEnabled: Bool {
        if ResponderBasedHitTesting.isEnabled {
            return isEnabled ?? super.platformViewIsEnabled
        } else if let hostView = hostView as? any RecursiveIgnoreHitTestCustomizing {
            return !hostView.recursiveIgnoreHitTest
        } else {
            return super.platformViewIsEnabled
        }
    }

    override func platformViewHitTest(globalPoint: CGPoint, cacheKey: UInt32?) -> NSView? {
        guard let hostView, hostView.window != nil else {
            return nil
        }
        var point = globalPoint
        if _SemanticFeature_v3.isEnabled {
            point.y = (hostView.window?.frame.height ?? 0) - point.y
        }
        if let superview = hostView.superview {
            point = superview.convert(point, from: nil)
        }
        if let hostView = hostView as? any HitTestingLeafPlatformView {
            return hostView.hitTest(point, cacheKey: cacheKey)
        } else {
            return hostView.hitTest(point)
        }
    }

    /// Whether the view under the point handles the mouse itself, so that a
    /// gesture around it must leave the click alone.
    func keepsMouseEvents(globalPoint: CGPoint) -> Bool {
        platformViewHitTest(globalPoint: globalPoint, cacheKey: nil)?.handlesMouse(upTo: hostView) ?? false
    }

    override func containsGlobalPoints(
        _ points: [CGPoint],
        cacheKey: UInt32?,
        options: ContainsPointsOptions
    ) -> ContainsPointsResult {
        guard !UnifiedHitTestingFeature.isEnabled else {
            return super.containsGlobalPoints(points, cacheKey: cacheKey, options: options)
        }
        var mask = BitVector64()
        var priority = 0.0
        if hostView != nil,
           options.contains(.allowDisabledViews) || (isEnabled ?? true),
           platformViewHitTest(globalPoint: points[0], cacheKey: cacheKey) != nil,
           !options.contains(.useZDistanceAsPriority) {
            mask = BitVector64(rawValue: .max)
            priority = Self.gestureContainmentPriority
        }
        let result = super.containsGlobalPoints(points, cacheKey: cacheKey, options: options)
        mask.formUnion(result.mask)
        priority = max(priority, result.priority)
        return ContainsPointsResult(mask: mask, priority: priority, children: children)
    }

    var focusItem: FocusItem? {
        _openSwiftUIUnimplementedFailure()
    }

    var isInVisibleRect: Bool {
        _openSwiftUIUnimplementedFailure()
    }

    var focusRingView: (NSView & FocusRingDelegate)? {
        _openSwiftUIUnimplementedFailure()
    }
}

extension NSView {
    /// Whether this view, or one above it and below `ancestor`, handles the mouse itself.
    func handlesMouse(upTo ancestor: NSView?) -> Bool {
        var view: NSView? = self
        while let current = view, current !== ancestor {
            if current is NSText {
                return true
            }
            // A nested hosting view has its own gestures. Without unified hit
            // testing, the ones around it get the press too.
            if current is HostingViewProtocol {
                return UnifiedHitTestingFeature.isEnabled
            }
            if current.gestureRecognizers.contains(where: \.isEnabled) {
                return true
            }
            // Plain images and labels are controls that do nothing with a click.
            if let control = current as? NSControl, !control.isEnabled {
                // A disabled control leaves the press to those around it.
            } else if let field = current as? NSTextField {
                if field.isEditable || field.isSelectable || field.overridesMouseDown(of: NSTextField.self) {
                    return true
                }
            } else if let image = current as? NSImageView {
                if image.isEditable || image.action != nil || image.overridesMouseDown(of: NSImageView.self) {
                    return true
                }
            } else if current is NSControl || current.overridesMouseDown(of: NSView.self) {
                return true
            }
            view = current.superview
        }
        return false
    }

    private func overridesMouseDown(of base: NSView.Type) -> Bool {
        let selector = #selector(NSResponder.mouseDown(with:))
        return class_getMethodImplementation(type(of: self), selector)
            != class_getMethodImplementation(base, selector)
    }
}

// TODO: FocusResponder
#endif
